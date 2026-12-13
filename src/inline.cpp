#include "inline.h"
#include <QJsonArray>
#include <QJsonObject>
#include <QJsonDocument>
#include <QStandardPaths>
#include <QDir>
#include <QSaveFile>
#include <QTemporaryFile>
#include <QLockFile>

namespace Inline {
namespace {
constexpr auto tr = [](const char *s) { return QCoreApplication::translate("Settings", s); };
constexpr int limit = 512*1024;
}
QString configPath(QString section, QString id) {
    static const QHash<QString,QString> files{
        {"windows/look","looknfeel.lua"},{"input/bindings","bindings.lua"},
        {"input/input","input.lua"},{"apps/startup","autostart.lua"}
    };
    const auto file = files.value(section+"/"+id);
    return file.isEmpty() ? QString() : QDir::homePath()+"/.config/hypr/"+file;
}

QVariantMap readConfig(const QString &path) {
    QFile f(path);
    const QFileInfo info(path);
    if (!path.isEmpty() && !info.isSymLink() && info.isFile() && f.open(QIODevice::ReadOnly)) {
        const auto bytes = f.read(limit+1);
        auto text = QString::fromUtf8(bytes);
        if (bytes.size()<=limit && f.atEnd() && f.error()==QFile::NoError && !bytes.contains('\0') && text.toUtf8()==bytes)
            return {{"text",text},{"name",info.fileName()}};
    }
    return {{"error",tr("Cannot safely edit %1").arg(path)}};
}

Result saveConfig(const QString &path, const QString &original, const QString &text) {
    const auto failure = tr("Cannot safely edit %1").arg(path);
    const auto bytes=text.toUtf8();
    if (path.isEmpty() || bytes.size()>limit || bytes.contains('\0')) return {{},failure};
    QTemporaryFile candidate;
    if (!candidate.open() || candidate.write(bytes)!=bytes.size() || !candidate.flush()) return {{},failure};
    auto check = run({"luac","-p",candidate.fileName()});
    if (!check.ok()) return {{},check.error.replace(candidate.fileName(),QFileInfo(path).fileName())};
    QLockFile lock(path+".omaset.lock");
    if (!lock.tryLock(500)) return {{},failure};
    const auto current=readConfig(path);
    if (current.contains("error") || current["text"].toString()!=original)
        return {{},tr("The file changed. Reopen it before saving.")};
    QSaveFile output(path);
    if (!output.open(QIODevice::WriteOnly) || output.write(bytes)!=bytes.size() || !output.commit())
        return {{},failure};
    return {};
}
}

QVariantMap Inline::inspect(const QString &id) {
    QVariantList list;
    auto append = [&](QString title,QString text) {
        list.append(QVariantMap{{"title",title},{"text",text}});
    };
    if (id=="history") {
        const auto path=QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation)+"/omarchy/notifications/history.json";
        const auto entries=QJsonDocument::fromJson(readFile(path).toUtf8()).array();
        for (auto value : entries) {
            const auto row=value.toObject();
            append(row["app"].toString()+"  ·  "+row["summary"].toString(),row["body"].toString());
        }
    } else if (id=="keys") {
        const auto bindings=run({"hyprctl","-j","binds"});
        if (!bindings.ok()) return {{"error",bindings.error}};
        const auto entries=QJsonDocument::fromJson(bindings.output.toUtf8()).array();
        for (auto value : entries) {
            const auto row=value.toObject();
            const int mask=row["modmask"].toInt();
            QStringList parts;
            if (mask&64) parts<<"Super";
            if (mask&4) parts<<"Ctrl";
            if (mask&8) parts<<"Alt";
            if (mask&1) parts<<"Shift";
            const auto key=row["key"].toString();
            parts << (key.isEmpty() ? "#"+QString::number(row["keycode"].toInt()) : key);
            auto description=row["description"].toString();
            append(parts.join(" + "),description.isEmpty() ? row["dispatcher"].toString() : description);
        }
    } else if (id=="resources" || id=="disks" || id=="printers") {
        Args args = id=="resources" ? Args{"ps","-eo","pid,pcpu,pmem,comm","--sort=-pcpu"} :
            id=="disks" ? Args{"lsblk","-o","NAME,SIZE,FSTYPE,MOUNTPOINTS"} : Args{"lpstat","-t"};
        const auto result=run(args);
        if (!result.ok()) return {{"error",result.error}};
        for (auto line : result.output.split('\n',Qt::SkipEmptyParts)) append(line,{});
    } else if (id=="hostname") return {{"text",QSysInfo::machineHostName()}};
    return {{"entries",list}};
}
