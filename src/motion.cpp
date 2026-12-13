#include "motion.h"

#include <QDir>
#include <QLockFile>
#include <QSaveFile>
#include <QStandardPaths>

namespace {
constexpr auto tr = [](const char *s) { return QCoreApplication::translate("Settings", s); };
const QStringList profiles{"liquid","drift","quiet","original"};

bool save(const QString &path, const QString &profile) {
    QSaveFile file(path);
    auto data = profile.toUtf8()+'\n';
    return file.open(QIODevice::WriteOnly) && file.write(data)==data.size() && file.commit();
}
}

Motion Motion::read() {
    // Only share state when Control Center's desktop motion layer is installed.
    const QString module = "/.config/omarchy/plugins/zaneramseygp.control/motion.lua";
    const auto home = QDir::homePath();
    const bool desktop = QFileInfo(home+module).isFile() &&
                         readFile(home+"/.config/hypr/hyprland.lua").contains(module);
    const auto base = QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation);
    const auto path = base+(desktop ? "/omarchy/control-center/motion" : "/omaset/motion");
    auto profile = readFile(path);
    if (!profiles.contains(profile))
        profile = desktop ? "original" : "liquid";
    return {path,profile,desktop};
}

void Motion::addTo(Page &p) const {
    const auto hint = desktop ? tr("Shared with Control Center and Hyprland.") : tr("Applies only to Settings.");
    const auto confirm = desktop ? tr("This changes desktop transitions and reloads Hyprland. Liquid can also enable two-pass blur across the desktop.") : QString();
    p.row("motionProfile",tr("Motion profile"),hint,"choice",profile,profiles,
          {tr("Liquid"),tr("Drift"),tr("Quiet"),tr("Original")},confirm);
    p.actions["motionProfile"] = {profiles,[snapshot=*this](QString next) { return snapshot.apply(next); },confirm};
}

Result Motion::apply(const QString &next) const {
    if (!profiles.contains(next))
        return {{},tr("Setting or value unavailable")};
    const auto failure = tr("Cannot safely edit %1").arg(path);
    if (!QDir().mkpath(QFileInfo(path).absolutePath()))
        return {{},failure};
    QLockFile lock(path+".omaset.lock");
    if (!lock.tryLock(1000) || QFileInfo(path).isSymLink())
        return {{},failure};
    const auto current = read();
    if (path!=current.path || profile!=current.profile)
        return {{},tr("The motion profile changed. Refresh and try again.")};
    if (next==profile) return {};
    if (!save(path,next)) return {{},failure};
    if (desktop) {
        auto reload = run({"hyprctl","reload"},6000);
        if (!reload.ok() || reload.output!="ok") {
            if (readFile(path)==next && !save(path,profile)) return {{},failure};
            return {{},reload.ok() ? tr("Could not reload Hyprland.") : reload.error};
        }
    }
    return {};
}
