#include "glass.h"
#include "motion.h"

#include <QDir>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLockFile>
#include <QSaveFile>
#include <QStandardPaths>

namespace Glass {
namespace {
constexpr auto tr = [](const char *s) { return QCoreApplication::translate("Settings", s); };

int maximum(const QString &key) {
    if (key=="desktop") return 1;
    if (key=="angle") return 360;
    if (key=="tint") return 6;
    return 100;
}

bool write(const QByteArray &data) {
    QSaveFile file(path());
    file.setDirectWriteFallback(false);
    return file.open(QIODevice::WriteOnly) && file.write(data)==data.size() && file.commit();
}
}

QString path() {
    return QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation)
        + "/omarchy/control-center/glass.json";
}

QVariantMap defaults() {
    return {{"blur",70},{"transparency",50},{"saturation",50},{"roundness",50},
            {"reflection",50},{"refraction",50},{"shine",50},{"tint",0},{"angle",54},{"desktop",0}};
}

QVariantMap read() {
    auto values = defaults();
    QFile file(path());
    if (file.open(QIODevice::ReadOnly)) {
        auto saved = QJsonDocument::fromJson(file.read(4096)).object();
        for (auto i=values.begin(); i!=values.end(); ++i) {
            const int n = saved.value(i.key()).toInt(-1);
            if (n >= 0 && n <= maximum(i.key())) i.value() = n;
        }
    }
    return values;
}

bool linked() {
    const auto dir = QDir::homePath()+"/.config/omarchy/plugins/zaneramseygp.control/";
    return Motion::read().desktop && readFile(dir+"motion.lua").contains("control-center/glass.json")
        && readFile(dir+"BarWidget.qml").contains("control-center/glass.json");
}

Result save(const QVariantMap &values, const QVariantMap &previous) {
    const auto invalid = tr("Setting or value unavailable");
    if (values.keys()!=defaults().keys()) return {{},invalid};
    QJsonObject json;
    for (auto i=values.begin(); i!=values.end(); ++i) {
        int n = QJsonValue::fromVariant(i.value()).toInt(-1);
        if (n<0 || n>maximum(i.key())) return {{},invalid};
        json.insert(i.key(),n);
    }

    const auto failure = tr("Cannot safely edit %1").arg(path());
    if (!QDir().mkpath(QFileInfo(path()).absolutePath())) return {{},failure};
    QLockFile lock(path()+".lock");
    if (!lock.tryLock(1000) || QFileInfo(path()).isSymLink()) return {{},failure};
    if (read()!=previous) return {{},tr("Glass settings changed. Reopen the editor and try again.")};
    // Only the optional compositor setting needs a reload. All other controls
    // are consumed directly by Settings and compatible shell surfaces.
    const bool desktop = json["desktop"].toInt();
    const bool shared = linked();
    if (desktop && !shared) return {{},invalid};
    const bool reload = shared && Motion::read().profile=="liquid" &&
        (desktop!=previous["desktop"].toBool() || (desktop && previous["blur"].toInt()!=json["blur"].toInt()));
    QFile original(path());
    const bool existed = original.exists();
    if (existed && (!original.open(QIODevice::ReadOnly) || original.size()>4096)) return {{},failure};
    const auto old = existed ? original.readAll() : QByteArray();
    if (existed && !QJsonDocument::fromJson(old).isObject()) return {{},failure};
    if (!write(QJsonDocument(json).toJson(QJsonDocument::Compact))) return {{},failure};
    if (reload) {
        const auto result = run({"hyprctl","reload"},6000);
        if (!result.ok() || result.output!="ok") {
            if (!(existed ? write(old) : QFile::remove(path()))) return {{},failure};
            return {{},tr("Could not reload Hyprland.")};
        }
    }
    return {};
}
}
