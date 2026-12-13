#include "store.h"

#include <QDir>
#include <QDirIterator>
#include <QFileInfo>
#include <QFutureWatcher>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSet>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QUrl>
#include <QtConcurrentRun>

namespace {
constexpr auto tr = [](const char *s) { return QCoreApplication::translate("Settings", s); };

QString plain(QString value, int limit) {
    static const QRegularExpression controls(R"([\p{Cc}\p{Cf}])");
    return value.left(limit).remove(controls).simplified();
}

bool validRepo(const QString &repo) {
    static const QRegularExpression pattern(
        R"(\Ahttps://github\.com/[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9_][A-Za-z0-9_.-]{0,99}\z)");
    return pattern.match(repo).hasMatch() && !repo.contains("..") && !repo.endsWith(".git");
}

QString themeFolder(const QString &repo) {
    auto name = repo.section('/',-1);
    if (name.startsWith("omarchy-")) name.remove(0,8);
    if (name.endsWith("-theme")) name.chop(6);
    static const QRegularExpression valid(R"(\A[a-zA-Z0-9_][a-zA-Z0-9_.-]*\z)");
    return valid.match(name).hasMatch() ? name.toLower() : QString();
}

QString themesDir() { return QDir::homePath()+"/.config/omarchy/themes"; }

bool nameTaken(const QString &name) {
    const QFileInfo path(themesDir()+"/"+name);
    return path.exists() || path.isSymLink() ||
           QFileInfo::exists(qEnvironmentVariable("OMARCHY_PATH","/usr/share/omarchy")+"/themes/"+name);
}
}

// Only extract known fields. Never evaluate markup, installCommand or arbitrary
// links from the directories. Both network responses and the cache use this path.
Catalog::Items Catalog::themes(const QString &html) {
    static const QRegularExpression card(
        R"re(<a href="([^"]{1,180})"[^>]{0,512}>\s*<img src="(/assets/themes/[a-zA-Z0-9._-]{1,128}\.webp)"[^>]{0,512}>\s*<span[^>]{0,512}>([^<]{1,96})</span>)re");
    Items items;
    QSet<QString> seen;
    auto matches = card.globalMatch(html);
    while (matches.hasNext() && items.size() < 3000) {
        auto match = matches.next();
        QString repo = match.captured(1);
        if (repo.endsWith(".git")) repo.chop(4);
        const auto folder = themeFolder(repo);
        const auto name = plain(match.captured(3),96).replace("&amp;","&").replace("&#39;","'");
        if (!validRepo(repo) || folder.isEmpty() || name.isEmpty() || seen.contains(repo)) continue;
        seen.insert(repo);
        items.append({{"key",repo},{"id",folder},{"name",name},{"author",repo.section('/',3,3)},
                      {"repo",repo},{"image","https://omarchy.org"+match.captured(2)},
                      {"source","community"},{"installed",nameTaken(folder)}});
    }
    return items;
}

Catalog::Items Catalog::plugins(const QByteArray &json) {
    static const QRegularExpression identifier(R"(\A[A-Za-z0-9][A-Za-z0-9._-]{0,127}\z)");
    static const QRegularExpression commit(R"(\A[a-f0-9]{40}\z)");
    static const QRegularExpression preview(R"(\Aassets/img/plugins/[a-zA-Z0-9._-]{1,200}\.webp\z)");
    const auto root = QJsonDocument::fromJson(json).object();
    if (root["stateSchemaVersion"].toInt() != 2 || root["mode"] != "production") return {};
    Items items;
    QSet<QString> seen;
    const auto list = root["plugins"].toArray();
    for (const auto &record : list) {
        const auto obj = record.toObject();
        if (!obj["installAvailable"].toBool() || obj["sourceType"] != "community" ||
            obj["repositoryLayout"] != "root-plugin" || obj["manifestPath"] != "manifest.json" ||
            obj["upstreamCheckStatus"] != "passed") continue;
        const auto id = obj["id"].toString();
        auto repo = obj["repo"].toString();
        if (repo.endsWith(".git")) repo.chop(4);
        const auto name = plain(obj["name"].toString(),96);
        if (!identifier.match(id).hasMatch() || id.contains("..") || id.startsWith("omarchy.") ||
            name.isEmpty() || !validRepo(repo) || seen.contains(id)) continue;
        seen.insert(id);
        auto sha = obj["verificationCommit"].toString();
        if (obj["verificationStatus"] != "verified" || obj["verificationCoverage"] != "snapshot-verified" ||
            obj["verificationSnapshotStatus"] != "verified" || obj["listingValidatedCommit"].toString() != sha ||
            !commit.match(sha).hasMatch() || obj["upstreamObservedCommit"].toString() != sha) sha.clear();
        const auto image = obj["previewThumbnail"].toString();
        const auto hero = obj["previewImage"].toString();
        items.append({{"key",id},{"id",id},{"name",name},{"repo",repo},{"source","community"},
                      {"author",repo.section('/',3,3)},{"description",plain(obj["description"].toString(),450)},
                      {"category",plain(obj["category"].toString(),40)},{"version",plain(obj["version"].toString(),40)},
                      {"image",preview.match(image).hasMatch() ? "https://plugins.omarchy.org/"+image : QString()},
                      {"hero",preview.match(hero).hasMatch() ? "https://plugins.omarchy.org/"+hero : QString()},
                      {"license",plain(obj["license"].toString(),60)},{"kind",plain(obj["kind"].toString(),40)},
                      {"sha",sha},{"stars",qBound(0,obj["stars"].toInt(),1000000)}});
        if (items.size() >= 12000) break;
    }
    std::stable_sort(items.begin(),items.end(),[](const auto &a,const auto &b) {
        return a.value("stars").toInt() > b.value("stars").toInt();
    });
    return items;
}

namespace {
struct Listing {
    Catalog::Items items;
    QString notice;
};

Listing apps() {
    // Package identifiers and display names are local. Resolve the actual
    // repository, version and description from this machine's pacman databases.
    struct App { const char *pkg, *name, *icon; QString category; };
    const auto office = tr("Productivity"), media = tr("Media"), creative = tr("Design");
    const auto dev = tr("Development"), web = tr("Internet"), games = tr("Games"), tools = tr("Utilities");
    const App picks[] = {
        {"omawrite","Omawrite","editor",office},{"omareel","Omareel","video",media},
        {"folio","Folio","files",tools},{"omacharts","Omacharts","chart",office},
        {"omafeed","Omafeed","feed",web},{"omakade","Omakade","gamepad",games},
        {"omaview","Omaview","image",media},{"omacalc","Omacalc","apps",tools},
        {"omasnap","Omasnap","camera",creative},{"omacut","Omacut","scissors",media},
        {"plain","Plain","input",dev},{"hype","Hype","displays",office},
        {"monologue","Monologue","mic",media},{"signed","Signed","security",office},
        {"herdr","Herdr","windows",dev},{"omatrack","Omatrack","clock",tools},
        {"firefox","Firefox","region",web},{"chromium","Chromium","region",web},
        {"brave-bin","Brave","security",web},{"thunderbird","Thunderbird","mail",web},
        {"signal-desktop","Signal","chat",web},{"discord","Discord","headphones",web},
        {"telegram-desktop","Telegram","send",web},{"obs-studio","OBS Studio","record",media},
        {"vlc","VLC","sound",media},{"audacity","Audacity","mic",media},
        {"kdenlive","Kdenlive","windows",media},{"mpv","mpv","displays",media},
        {"gimp","GIMP","image",creative},{"krita","Krita","appearance",creative},
        {"inkscape","Inkscape","editor",creative},{"blender","Blender","apps",creative},
        {"libreoffice-fresh","LibreOffice","input",office},{"obsidian","Obsidian","editor",office},
        {"okular","Okular","input",office},{"keepassxc","KeePassXC","lock",tools},
        {"syncthing","Syncthing","network",tools},{"filelight","Filelight","storage",tools},
        {"code","Code - OSS","code",dev},{"zed","Zed","input",dev},
        {"neovim","Neovim","terminal",dev},{"godot","Godot","apps",dev},
        {"steam","Steam","gamepad",games},{"lutris","Lutris","apps",games},
        {"supertuxkart","SuperTuxKart","apps",games},{"0ad","0 A.D.","apps",games}
    };
    const QMap<QString,QString> summaries{
        {"omawrite",tr("Write notes and drafts in Markdown with a distraction-free editor.")},
        {"omareel",tr("Record your screen, zoom in on the action and edit the recording.")},
        {"folio",tr("Browse files and organize folders with keyboard shortcuts.")},
        {"omacharts",tr("Turn data into charts for reports and presentations.")},
        {"omafeed",tr("Follow blogs and news from your RSS feeds in one place.")},
        {"omakade",tr("Organize and launch games from your local library.")},
        {"omaview",tr("View photos and play videos in a single app.")},
        {"omacalc",tr("Do everyday calculations in a compact desktop calculator.")},
        {"omasnap",tr("Capture part of your screen and annotate the screenshot.")},
        {"omacut",tr("Trim the beginning or end of a video clip.")},
        {"plain",tr("Edit configuration files and plain text on your desktop.")},
        {"hype",tr("Create slide decks in Markdown and edit slides visually.")},
        {"monologue",tr("Record video from your webcam in a window that follows your theme.")},
        {"signed",tr("Fill out PDF forms, add dates and sign documents.")},
        {"herdr",tr("Keep terminal sessions and coding agents together in one workspace.")},
        {"omatrack",tr("Compare motorsport telemetry across different recording formats.")}
    };
    const auto available = run({"pacman","-Sl"},10000);
    const auto local = run({"pacman","-Q"},10000);
    if (!available.ok() || !local.ok()) return {{},tr("Could not read the pacman package databases.")};
    QMap<QString,QString> sources, versions;
    for (const auto &line : available.output.split('\n')) {
        auto repo = line.section(' ',0,0), pkg = line.section(' ',1,1);
        if ((repo=="omarchy" || repo=="extra" || repo=="multilib") && !sources.contains(pkg))
            sources.insert(pkg,repo);
    }
    for (const auto &line : local.output.split('\n'))
        versions.insert(line.section(' ',0,0),line.section(' ',1,1));
    Args info{"pacman","-Si"};
    for (const auto &app : picks)
        if (sources.contains(app.pkg)) info << sources[app.pkg]+"/"+app.pkg;
    if (info.size()==2) return {{},tr("No matching packages found.")};
    auto details = run(info,10000);
    if (!details.ok()) return {{},details.error};
    QMap<QString,QVariantMap> metadata;
    QString pkg;
    for (const auto &line : details.output.split('\n')) {
        const auto field = line.section(':',0,0).trimmed(), value = line.section(':',1).trimmed();
        if (field=="Name") pkg = value;
        if (field=="Version") metadata[pkg]["version"] = value;
        if (field=="Description") metadata[pkg]["description"] = value;
        if (field=="Licenses") metadata[pkg]["license"] = value;
        if (field=="Installed Size") metadata[pkg]["disk"] = value;
        if (field=="Download Size") metadata[pkg]["size"] = value;
    }
    Catalog::Items items;
    for (const auto &app : picks) {
        if (!metadata.contains(app.pkg)) continue;
        auto item = metadata[app.pkg];
        if (summaries.contains(app.pkg)) item["description"] = summaries.value(app.pkg);
        // Resolve only desktop entries in the system applications directory.
        // A community listing can never supply a launcher or executable.
        static const QMap<QString,QString> launchers{
            {"code","code-oss"},{"obs-studio","com.obsproject.Studio"},{"brave-bin","brave-browser"},
            {"krita","org.kde.krita"},{"inkscape","org.inkscape.Inkscape"},{"okular","org.kde.okular"},
            {"libreoffice-fresh","libreoffice-startcenter"},{"kdenlive","org.kde.kdenlive"},
            {"telegram-desktop","org.telegram.desktop"},{"godot","org.godotengine.Godot"},
            {"filelight","org.kde.filelight"},{"keepassxc","org.keepassxc.KeePassXC"}};
        const auto launcher = launchers.value(app.pkg,app.pkg);
        const auto desktop = "/usr/share/applications/"+launcher+".desktop";
        // Keep icon lookup off the scroll path, and never upscale a tiny bitmap.
        for (const QString size : {"scalable","256x256","128x128"}) {
            const auto icon = "/usr/share/icons/hicolor/"+size+"/apps/"+launcher+
                              (size=="scalable" ? ".svg" : ".png");
            if (QFileInfo(icon).isFile()) {
                item["artwork"] = QUrl::fromLocalFile(icon).toString();
                break;
            }
        }
        if (versions.contains(app.pkg) && QFileInfo(desktop).isFile() && !QStandardPaths::findExecutable("gio").isEmpty())
            item["desktop"] = desktop;
        item.insert(QVariantMap{{"key",app.pkg},{"id",app.pkg},{"name",app.name},{"category",app.category},
                                {"icon",app.icon},{"source",sources[app.pkg]},{"installed",versions.contains(app.pkg)},
                                {"localVersion",versions.value(app.pkg)}});
        items << item;
    }
    return {items,{}};
}

Listing directory(bool plugins, bool refresh) {
    const QString url = plugins ? "https://plugins.omarchy.org/catalog.json" : "https://omarchy.org/themes/";
    const QString cache = QStandardPaths::writableLocation(QStandardPaths::CacheLocation)+"/store/";
    QFile saved(cache+(plugins ? "plugins.json" : "themes.html"));
    const int limit = (plugins ? 40 : 3)*1024*1024;
    auto parse = [plugins](const QByteArray &bytes) {
        return plugins ? Catalog::plugins(bytes) : Catalog::themes(QString::fromUtf8(bytes));
    };
    const QFileInfo file(saved);
    const bool recent = file.lastModified().secsTo(QDateTime::currentDateTime()) < 3600;
    QByteArray bytes;
    if (file.size() <= limit && saved.open(QIODevice::ReadOnly)) {
        bytes = saved.read(limit);
        saved.close();
    }
    if (!refresh && recent && !bytes.isEmpty()) {
        auto items = parse(bytes);
        if (!items.isEmpty()) return {items,{}};
    }
    // No curlrc, redirects or third-party mirrors. A broken feed never replaces
    // the last successfully parsed catalog.
    auto result = run({"curl","--disable","--fail","--silent","--compressed","--max-time","25",
                       "--max-filesize",QString::number(limit),"--proto","=https",url},28000);
    const auto fresh = result.output.toUtf8();
    if (result.ok() && fresh.size() <= limit) {
        auto items = parse(fresh);
        if (!items.isEmpty()) {
            QDir().mkpath(cache);
            QSaveFile out(saved.fileName());
            if (out.open(QIODevice::WriteOnly) && out.write(fresh)==fresh.size()) out.commit();
            return {items,{}};
        }
    }
    auto items = parse(bytes);
    return {items,items.isEmpty() ? tr("Directory unavailable. Refresh to try again.")
                                  : tr("Showing a saved catalog. Refresh to check for changes.")};
}

Listing listing(QString section, bool refresh) {
    if (section=="apps") return apps();
    if (section=="themes") return directory(false,refresh);
    const auto local = run({"omarchy-plugin-catalog"},10000);
    const auto manifests = QJsonDocument::fromJson(local.output.toUtf8());
    if (!local.ok() || !manifests.isArray()) return {{},tr("Could not read installed plugins.")};
    Listing list;
    QSet<QString> installed;
    const QString root = qEnvironmentVariable("OMARCHY_PATH","/usr/share/omarchy")+"/shell/plugins/";
    const QMap<QString,QString> labels{{"bar-widget",tr("Bar widget")},{"service",tr("Service")},
        {"panel",tr("Panel")},{"overlay",tr("Overlay")},{"bar",tr("Bar")},{"menu",tr("Menu")}};
    const auto entries = manifests.array();
    for (const auto &record : entries) {
        const auto obj = record.toObject();
        const auto id = obj["id"].toString();
        installed.insert(id);
        if (section=="community") continue;
        const auto manifest = QFileInfo(obj["manifestPath"].toString()).canonicalFilePath();
        const bool builtin = obj["firstParty"].toBool() && manifest.startsWith(root);
        if (section=="builtin" && !builtin) continue;
        const bool managed = !builtin && manifest==QDir::homePath()+"/.config/omarchy/plugins/"+id+"/manifest.json"
            && QRegularExpression(R"(\A[A-Za-z0-9][A-Za-z0-9._-]{0,127}\z)").match(id).hasMatch() && !id.contains("..");
        const auto kinds = obj["kinds"].toArray();
        list.items.append({{"key",id},{"id",id},{"name",plain(obj["name"].toString(),96)},
                           {"source",builtin ? "builtin" : "local"},{"managed",managed},
                           {"description",plain(obj["description"].toString(),450)},{"installed",true},
                           {"version",plain(obj["version"].toString(),40)},
                           {"category",kinds.isEmpty() ? tr("Plugin") : labels.value(kinds.first().toString(),kinds.first().toString())}});
    }
    if (section=="community") {
        list = directory(true,refresh);
        for (auto &item : list.items) item["installed"] = installed.contains(item["id"].toString());
    }
    return list;
}

Result installTheme(QString repo) {
    // omarchy-theme-install replaces a same-named directory and switches
    // immediately. Stage a new checkout instead so installation stays reversible.
    auto name = themeFolder(repo);
    if (!validRepo(repo) || name.isEmpty() || nameTaken(name) || !QDir().mkpath(themesDir()))
        return {{},tr("Theme folder unavailable or already in use.")};
    QTemporaryDir staging(themesDir()+"/.omaset-XXXXXX");
    if (!staging.isValid()) return {{},tr("Could not create a temporary folder.")};
    const auto path = staging.filePath("theme");
    auto clone = run({"git","-c","http.followRedirects=false","clone","--",repo,path},120000);
    if (!clone.ok()) return clone;
    const QFileInfo colors(path+"/colors.toml");
    QDirIterator files(path,QDir::AllEntries | QDir::Hidden | QDir::System | QDir::NoDotAndDotDot,QDirIterator::Subdirectories);
    while (files.hasNext()) {
        files.next();
        if (files.fileInfo().isSymLink()) return {{},tr("This theme contains symbolic links and cannot be added.")};
    }
    if (!colors.isFile() || colors.isSymLink() || nameTaken(name) || !QDir().rename(path,themesDir()+"/"+name))
        return {{},tr("Could not add this theme. Check colors.toml and the folder name.")};
    return {name,{}};
}
}

void Store::load(QString section, bool refresh) {
    if (section!="apps" && section!="themes" && section!="builtin" && section!="local" && section!="community") return;
    if (m_busy && section==m_section) return;
    if (m_section!=section) {
        m_items.clear();
        m_categories.clear();
    }
    m_section = section;
    m_busy = true;
    m_notice.clear();
    emit changed();
    const int generation = ++m_generation;
    auto *watcher = new QFutureWatcher<Listing>(this);
    auto lock = std::make_shared<QEventLoopLocker>();
    connect(watcher,&QFutureWatcher<Listing>::finished,this,[this,watcher,generation,lock] {
        watcher->deleteLater();
        if (generation!=m_generation) return;
        const auto result = watcher->result();
        m_notice = result.notice;
        m_items = result.items;
        m_categories.clear();
        for (const auto &item : std::as_const(m_items)) {
            const auto category = item.value("category").toString();
            if (!category.isEmpty() && !m_categories.contains(category)) m_categories << category;
        }
        m_categories.sort();
        m_busy = false;
        emit changed();
    });
    watcher->setFuture(QtConcurrent::run(listing,section,refresh));
}

QVariantMap Store::search(QString term, QString filter, QString category, int limit) const {
    QVariantList page;
    int count = 0;
    for (const auto &item : m_items) {
        const auto source = item.value("source").toString();
        if (filter=="installed" && !item.value("installed").toBool()) continue;
        if (filter=="omarchy" && source!="omarchy") continue;
        if (filter=="arch" && source!="extra" && source!="multilib") continue;
        if (filter=="reviewed" && item.value("sha").toString().isEmpty()) continue;
        if (filter=="other" && !item.value("sha").toString().isEmpty()) continue;
        if (!category.isEmpty() && item.value("category")!=category) continue;
        if (!term.isEmpty()) {
            bool matches = false;
            for (auto field : {"name","id","category","author","description"}) {
                if (item.value(field).toString().contains(term,Qt::CaseInsensitive)) {
                    matches = true;
                    break;
                }
            }
            if (!matches) continue;
        }
        if (++count<=limit) page << item;
    }
    return {{"items",page},{"total",count}};
}

QVariantMap Store::lookup(QString key) const {
    auto match = std::find_if(m_items.cbegin(),m_items.cend(),[&](const auto &i){return i.value("key")==key;});
    return match==m_items.cend() ? QVariantMap{} : *match;
}

void Store::activate(QString key, bool installed, QString operation) {
    if (m_busy) return;
    const auto item = lookup(key);
    if (item.isEmpty() || item.value("installed").toBool()!=installed) {
        emit message(tr("Listing changed. Refresh and try again."),true);
        return;
    }
    if (operation=="launch" && m_section=="apps" && installed && item.contains("desktop")) {
        const auto result = run({"gio","launch",item.value("desktop").toString()},5000,true);
        if (!result.ok()) emit message(result.error,true);
        return;
    }
    const QString repo = item.value("repo").toString();
    if (!operation.isEmpty() && (m_section!="local" || !installed || !item.value("managed").toBool() ||
                                 (operation!="remove" && operation!="update"))) return;
    if (m_section=="themes") {
        if (installed || m_installing) return;
        m_installing = true;
        m_busy = true;
        emit changed();
        auto *watcher = new QFutureWatcher<Result>(this);
        auto lock = std::make_shared<QEventLoopLocker>();
        connect(watcher,&QFutureWatcher<Result>::finished,this,[this,watcher,lock] {
            const auto result = watcher->result();
            watcher->deleteLater();
            m_installing = false;
            if (m_section=="themes") {
                m_busy = false;
                load("themes");
            }
            if (result.ok()) emit themeAdded(result.output);
            else emit message(result.error,true);
        });
        watcher->setFuture(QtConcurrent::run(installTheme,repo));
        return;
    }
    Args args{"xdg-terminal-exec","--app-id=org.omarchy.terminal","--"};
    if (m_section=="apps") {
        args << "sudo" << "pacman";
        if (installed) args << "-R" << key;
        else args << "-S" << "--needed" << item.value("source").toString()+"/"+key;
    } else if (!operation.isEmpty()) {
        args << (operation=="remove" ? "omarchy-plugin-remove" : "omarchy-plugin-update") << key;
    } else if (installed) {
        args = {"omarchy","menu","summon","setup.plugin"};
    } else if (m_section=="community" && validRepo(repo)) {
        args << "omarchy-plugin-add" << repo;
    } else return;
    auto result = run(args,5000,true);
    if (!result.ok()) emit message(result.error,true);
    else if (args.first()=="xdg-terminal-exec") emit message(tr("Continue in the terminal. Refresh after it closes."),false);
}

// Sample only the pixels already displayed by the preview. The website supplies
// screenshots, so these colors describe the image rather than the theme files.
QStringList Store::swatches(const QImage &preview) const {
    auto sample = preview.scaled(80,45,Qt::IgnoreAspectRatio,Qt::SmoothTransformation);
    QMap<QRgb,int> counts;
    for (int y=0; y<sample.height(); ++y)
        for (int x=0; x<sample.width(); ++x)
            ++counts[sample.pixel(x,y) & 0xfff8f8f8];
    auto keys = counts.keys();
    std::stable_sort(keys.begin(),keys.end(),[&](QRgb a,QRgb b){return counts.value(a)>counts.value(b);});
    QStringList colors;
    for (QRgb rgb : keys) {
        const QColor candidate(rgb);
        bool distinct = true;
        for (const auto &name : std::as_const(colors)) {
            const QColor color(name);
            if (qAbs(color.red()-candidate.red())+qAbs(color.green()-candidate.green())+
                qAbs(color.blue()-candidate.blue())<86) distinct=false;
        }
        if (distinct) colors << candidate.name();
        if (colors.size()==6) break;
    }
    return colors;
}
