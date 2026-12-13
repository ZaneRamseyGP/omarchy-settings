#include "backend.h"
#include "motion.h"
#include "inline.h"
#include "toolsession.h"

#include <QDir>
#include <QFutureWatcher>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QtConcurrentRun>

namespace {
// Keep only the translated labels and navigation keys. Device values and
// executable actions belong to the currently open page, never to search.
QVariantList controlLabels(const Page &page) {
    QVariantList entries;
    for (const auto &value : page.groups) {
        const auto group = value.toMap();
        const auto rows = group["rows"].toList();
        for (const auto &value : rows) {
            const auto row = value.toMap();
            if (row["id"].toString().isEmpty()) continue;
            entries.append(QVariantMap{{"target",row["id"]},{"title",row["title"]},{"group",group["title"]}});
        }
    }
    return entries;
}

template<typename T, typename Task, typename Done>
void background(QObject *owner, Task task, Done done) {
    auto *watcher = new QFutureWatcher<T>(owner);
    auto lock = std::make_shared<QEventLoopLocker>();
    QObject::connect(watcher, &QFutureWatcher<T>::finished, owner, [watcher, lock, done] {
        watcher->deleteLater();
        done(watcher->result());
    });
    watcher->setFuture(QtConcurrent::run(task));
}
}

Backend::Backend(Loader loader) : m_loader(std::move(loader)) {
    connect(&m_store,&Store::message,this,&Backend::message);
    m_refresh.setSingleShot(true);
    m_refresh.setInterval(220);
    connect(&m_refresh, &QTimer::timeout, this, &Backend::refresh);
    connect(&m_files, &QFileSystemWatcher::fileChanged, this, [this] { m_refresh.start(); });
    connect(&m_files, &QFileSystemWatcher::directoryChanged, this, [this] { m_refresh.start(); });
    watch();
}

void Backend::watch() {
    auto base = currentDir() + "/../";
    QStringList paths{currentDir(),currentDir()+"/theme.name",shellPath(),QFileInfo(shellPath()).path(),
                      QFileInfo(shellPath()).path()+"/shell.toml",base+"indicators",base+"toggles",base+"toggles/hypr"};
    paths << Glass::path() << QFileInfo(Glass::path()).absolutePath();
    if (!m_motionPath.isEmpty())
        paths << m_motionPath << QFileInfo(m_motionPath).absolutePath();
    if (m_current == "appearance") {
        const auto config = QDir::homePath()+"/.config/omarchy/";
        paths << config+"themes" << config+"backgrounds" << currentDir()+"/theme/backgrounds";
        const QString id = m_page.appearance.value("id").toString();
        if (!id.isEmpty() && !id.contains('/') && !id.startsWith('.'))
            paths << config+"backgrounds/"+id;
    }
    for (const auto &path : m_files.directories())
        if (!paths.contains(path)) m_files.removePath(path);
    for (const auto &path : paths)
        if (QFileInfo::exists(path) && !m_files.files().contains(path) && !m_files.directories().contains(path))
            m_files.addPath(path);
}

QString Backend::logo() const {
    return readFile(qEnvironmentVariable("OMARCHY_PATH","/usr/share/omarchy")+"/logo.svg");
}

// Index labels and parent menus only. Omarchy decides visibility, handles
// hardware conditions and runs the action after a separate user selection.
void Backend::translateMenus(QString language) {
    auto root = qEnvironmentVariable("OMARCHY_PATH","/usr/share/omarchy")+"/default/";
    auto catalog = QJsonDocument::fromJson(readFile(root+"i18n/"+language+"/menu.json").toUtf8()).object();
    QJsonObject entries;
    static const QRegularExpression valid("^[a-zA-Z0-9][a-zA-Z0-9._-]*$");
    for (auto line : readFile(root+"omarchy/omarchy-menu.jsonc").split('\n')) {
        line = line.trimmed();
        if (!line.startsWith('"'))
            continue;
        if (line.endsWith(','))
            line.chop(1);
        auto item = QJsonDocument::fromJson(("{"+line+"}").toUtf8()).object();
        if (item.size() == 1 && valid.match(item.keys().first()).hasMatch())
            entries.insert(item.keys().first(),item.begin().value());
    }
    auto label = [&](QString key) {
        return catalog[key].toObject()["label"].toString(entries[key].toObject()["label"].toString());
    };
    m_menus.clear();
    for (auto id : entries.keys()) {
        QString route = id;
        while (!route.isEmpty()) {
            const auto item = entries.value(route).toObject();
            if (!item.isEmpty() && !item.contains("action") && !item.contains("target") && !item.contains("when"))
                break;
            route = route.contains('.') ? route.left(route.lastIndexOf('.')) : QString();
        }
        if (route.isEmpty() || label(id).isEmpty())
            continue;
        QStringList path;
        QString part;
        for (auto piece : route.split('.')) {
            part += (part.isEmpty() ? "" : ".")+piece;
            path << label(part);
        }
        QStringList aliases;
        for (const auto &alias : entries[id].toObject()["aliases"].toArray())
            aliases << alias.toString();
        m_menus.append(QVariantMap{{"title",label(id)},{"path",path.join("  /  ")},{"route",route},
                                   {"keywords",id+" "+entries[id].toObject()["label"].toString()+" "+aliases.join(' ')}});
    }
    emit menusChanged();
    indexSettings(m_searching, true);
    refresh();
}

// Warm one page at a time after first paint. Reuse the same snapshots for
// the directory so conditional settings and per-monitor IDs stay accurate.
void Backend::indexSettings(bool active, bool reset) {
    m_searching = active;
    if (reset) {
        ++m_indexGeneration;
        m_controls.clear();
        m_cache.clear();
        emit controlsChanged();
        if (m_indexing) {
            m_indexing = false;
            emit indexingChanged();
        }
    }
    if (m_searching && !m_indexing) scanNext();
}

void Backend::scanNext() {
    QStringList pending = pageIds();
    pending.removeAll("overview"); // Shortcuts to controls on other pages.
    pending.removeAll("store");
    for (auto it=m_controls.cbegin(); it!=m_controls.cend(); ++it)
        pending.removeAll(it.key());
    if (!m_searching || pending.isEmpty()) {
        if (m_indexing) {
            m_indexing = false;
            emit controlsChanged();
            emit indexingChanged();
        }
        return;
    }
    const auto id = pending.first();
    if (!m_indexing) {
        m_indexing = true;
        emit indexingChanged();
    }
    background<Page>(this, [loader=m_loader,id] { return loader(id); },
        [this,id,generation=m_indexGeneration](Page page) {
            if (generation != m_indexGeneration) return;
            if (!m_controls.contains(id)) {
                m_controls.insert(id,controlLabels(page));
                page.actions.clear();
                m_cache.insert(id,page);
            }
            scanNext();
        });
}

void Backend::select(QString id) {
    if (m_busy || !pageIds().contains(id) || id == m_current)
        return;
    m_current = id;
    m_page = m_cache.value(id);
    emit currentChanged();
    emit pageChanged();
    refresh();
}

void Backend::refresh() {
    if (m_busy || m_current.isEmpty())
        return;
    m_refresh.stop();
    const int generation = ++m_generation;
    m_loading = true;
    emit loadingChanged();
    struct Snapshot { Page page; int size; QString wallpaper; Motion motion; QVariantMap glass; bool linked; };
    background<Snapshot>(this, [id=m_current,loader=m_loader] {
        auto page = loader(id);
        auto wallpaper = page.appearance.value("image").toString();
        return Snapshot{page,baseSize(),wallpaper.isEmpty() ? wallpaperUrl() : wallpaper,Motion::read(),Glass::read(),Glass::linked()};
    }, [this,generation](Snapshot loaded) {
        if (generation != m_generation)
            return;
        const bool changed = loaded.page.data() != m_page.data() || loaded.size != m_size ||
                             loaded.wallpaper != m_wallpaper || loaded.motion.profile != m_profile;
        if (m_glass!=loaded.glass || m_linked!=loaded.linked) {
            m_glass = loaded.glass;
            m_linked = loaded.linked;
            emit glassChanged();
        }
        if (m_current!="overview" && m_current!="store") {
            const auto labels = controlLabels(loaded.page);
            if (m_controls.value(m_current)!=labels) {
                m_controls.insert(m_current,labels);
                emit controlsChanged();
            }
        }
        m_page = loaded.page;
        m_cache.insert(m_current,m_page);
        m_cache[m_current].actions.clear();
        m_size = loaded.size;
        m_wallpaper = loaded.wallpaper;
        m_profile = loaded.motion.profile;
        m_motionPath = loaded.motion.path;
        m_loading = false;
        watch();
        if (changed)
            emit pageChanged();
        if (!m_pending.isEmpty()) {
            m_pending.clear();
            emit pendingChanged();
        }
        emit loadingChanged();
    });
}

void Backend::submit(std::function<Result()> task) {
    if (m_busy)
        return;
    m_busy = true;
    ++m_generation;
    emit busyChanged();
    background<Result>(this, task, [this](Result result) {
        m_busy = false;
        emit busyChanged();
        if (!result.ok()) {
            m_pending.clear();
            emit pendingChanged();
            emit message(result.error,true);
        }
        refresh();
    });
}

void Backend::apply(QString id, QString value, bool confirmed) {
    if (m_busy || (m_loading && m_page.groups.isEmpty())) return;
    // No free-form commands from QML. Only the named action on its own
    // page can start a tool, with the same confirmation as the source row.
    static const QHash<QString,Args> tools{
        {"network/connections",{"nmtui","connect"}},{"network/profiles",{"nmtui","edit"}},
        {"security/password",{"passwd"}},{"storage/snapshot",{"omarchy","snapshot","create"}},
        {"system/resources",{"btop"}},{"sound/mixer",{"alsamixer"}},
        {"appearance/installTheme",{"omarchy-theme-install"}},{"appearance/updateThemes",{"omarchy-theme-update"}}
    };
    const auto command=tools.value(m_current+"/"+id);
    if (value.isEmpty() && !command.isEmpty()) {
        auto launch=[this,id,confirmed,command](const Page &page) {
            const auto action=page.actions.value(id);
            if (!action.run || !action.external || !action.allowed.contains("") ||
                (!confirmed && !action.confirmation.isEmpty())) return;
            emit tool(command);
        };
        if (m_loading && m_page.actions.isEmpty()) {
            connect(this,&Backend::loadingChanged,this,[this,launch,section=m_current] {
                if (section==m_current && !m_loading && !m_busy) launch(m_page);
            },Qt::SingleShotConnection);
        } else launch(m_page);
        return;
    }
    if (!value.isEmpty()) {
        m_pending = {{"page",m_current},{"id",id},{"value",value}};
        emit pendingChanged();
    }
    submit([page=m_page,loader=m_loader,section=m_current,stale=m_loading,id,value,confirmed] {
        if (!stale) return page.apply(id,value,confirmed,true);
        const auto live = loader(section);
        return live.apply(id,value,confirmed,true);
    });
}

QObject *Backend::attachTool(QObject *parent) {
    auto item=qobject_cast<QQuickItem*>(parent);
    if (!item) return nullptr;
    auto session=new ToolSession(item);
    session->bind(this);
    auto size=[item,session] { session->setSize(item->size()); };
    connect(item,&QQuickItem::widthChanged,session,size);
    connect(item,&QQuickItem::heightChanged,session,size);
    size();
    return session;
}

void Backend::inspect(QString id) {
    const auto path=Inline::configPath(m_current,id);
    background<QVariantMap>(this,[path,id] {
        return path.isEmpty() ? Inline::inspect(id) : Inline::readConfig(path);
    },[this,id](QVariantMap data) { emit inspected(id,data); });
}

void Backend::saveDetails(QString id, QString original, QString text, int minutes) {
    if (m_busy) return;
    const auto path=Inline::configPath(m_current,id);
    const auto section=m_current;
    m_busy=true;
    emit busyChanged();
    background<Result>(this,[=] {
        if (!path.isEmpty()) return Inline::saveConfig(path,original,text);
        if (section=="notifications" && id=="reminders" && minutes>0 && minutes<=10080 && text.size()<=250)
            return run({"omarchy","reminder",QString::number(minutes),text});
        if (section=="system" && id=="hostname" &&
            QRegularExpression("^[A-Za-z0-9]([A-Za-z0-9-]{0,61}[A-Za-z0-9])?$").match(text).hasMatch())
            return run({"omarchy","setup","hostname",text},30000);
        return Result{{},QCoreApplication::translate("Settings","Setting or value unavailable")};
    },[this](Result result) {
        m_busy=false;
        emit busyChanged();
        emit detailsSaved(result.error);
        if (result.ok()) refresh();
    });
}

void Backend::openMenu(QString route) {
    for (const auto &item : std::as_const(m_menus)) {
        if (item.toMap()["route"] == route) {
            submit([route]{ return run({"omarchy","menu","summon",route},5000); });
            return;
        }
    }
}

void Backend::saveGlass(QVariantMap values, QVariantMap previous) {
    // Saving the glass file is independent of device discovery. Its own
    // locked comparison rejects concurrent edits.
    if (m_busy) return;
    ++m_generation;
    m_busy = true;
    emit busyChanged();
    background<Result>(this, [values,previous] { return Glass::save(values,previous); },
        [this,values](Result result) {
            if (result.ok()) {
                m_glass = values;
                emit glassChanged();
                watch();
            }
            m_busy = false;
            emit busyChanged();
            emit glassSaved(result.error);
            refresh();
        });
}
