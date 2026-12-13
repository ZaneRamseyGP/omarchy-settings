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
    if (key=="dye" || key=="accent" || key=="gleam") return 0x1000000; // RGB + 1, zero follows the theme.
    if (key=="motif") return 12;
    if (key=="typeface") return 3;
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
            {"reflection",50},{"refraction",50},{"shine",50},{"tint",0},{"angle",54},{"desktop",0},
            {"dye",0},{"accent",0},{"gleam",0},{"mix",20},{"motif",0},{"typeface",0},
            {"edge",50},{"prism",50},{"zoom",50},{"response",50},{"shadow",50}};
}

QVariantMap read() {
    auto values = defaults();
    QFile file(path());
    if (file.open(QIODevice::ReadOnly)) {
        auto saved = QJsonDocument::fromJson(file.read(4096)).object();
        // Glass Studio uses tint 7 and a hex color. Keep the validated
        // preferences numeric inside Settings, including the CLI.
        if (saved["tint"].toInt()==7) {
            const auto hex=saved["custom"].toString();
            bool ok=false;
            const auto rgb=hex.mid(1).toInt(&ok,16);
            if (ok && hex.startsWith('#') && hex.size()==7 && rgb>=0) {
                saved["dye"]=rgb+1;
                saved["tint"]=0;
            }
        }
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
    // Leave extensions owned by other consumers untouched. Widget-specific
    // overrides live in a separate file and are never written by Settings.
    auto saved = QJsonDocument::fromJson(old).object();
    for (auto i=json.constBegin(); i!=json.constEnd(); ++i) saved[i.key()]=i.value();
    if (int rgb=json["dye"].toInt()) {
        saved["custom"]=QString("#%1").arg(rgb-1,6,16,QLatin1Char('0'));
        saved["tint"]=7;
    }
    if (!write(QJsonDocument(saved).toJson(QJsonDocument::Compact))) return {{},failure};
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
