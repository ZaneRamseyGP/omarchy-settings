#include "backend.h"
#include "motion.h"

#include <QDir>
#include <QFutureWatcher>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QtConcurrentRun>

namespace {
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
        m_menus.append(QVariantMap{{"title",label(id)},{"path",path.join("  /  ")},{"route",route},
                                   {"keywords",id+" "+entries[id].toObject()["label"].toString()}});
    }
    emit menusChanged();
    refresh();
}

void Backend::select(QString id) {
    if (m_busy || !pageIds().contains(id) || id == m_current)
        return;
    m_current = id;
    m_page = {};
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
        m_page = loaded.page;
        m_size = loaded.size;
        m_wallpaper = loaded.wallpaper;
        m_profile = loaded.motion.profile;
        m_motionPath = loaded.motion.path;
        m_loading = false;
        watch();
        if (changed)
            emit pageChanged();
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
        if (!result.ok())
            emit message(result.error,true);
        refresh();
    });
}

void Backend::apply(QString id, QString value, bool confirmed) {
    if (m_loading)
        return;
    submit([page=m_page,id,value,confirmed]{ return page.apply(id,value,confirmed,true); });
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
    if (m_busy || m_loading) return;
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
