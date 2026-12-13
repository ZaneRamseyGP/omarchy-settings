#include "input.h"
#include <QDir>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLockFile>
#include <QSaveFile>

namespace {
constexpr auto tr = [](const char *s) { return QCoreApplication::translate("Settings", s); };
const QStringList switches{"on","off"};
const QMap<QString,QStringList> options{
    {"repeat_rate", {"15","25","30","40","50","60"}},
    {"repeat_delay", {"150","200","250","300","400","500","600"}},
    {"sensitivity", {"-1","-0.75","-0.5","-0.25","0","0.25","0.5","0.75","1"}},
    {"touchpad:natural_scroll", switches},
    {"touchpad:tap_to_click", switches},
    {"touchpad:disable_while_typing", switches}
};

QString readOption(QString program, QString key) {
    auto result = run({program,"-j","getoption","input:"+key});
    auto data = QJsonDocument::fromJson(result.output.toUtf8()).object();
    if (data["bool"].isBool())
        return data["bool"].toBool() ? "on" : "off";
    for (auto field : {"int","float"})
        if (data[field].isDouble())
            return QString::number(data[field].toDouble());
    return {};
}

QByteArray statement(QString key, QString value) {
    if (value == "on" || value == "off")
        value = value == "on" ? "true" : "false";
    auto setting = key.section(':',-1) + " = " + value;
    if (key.startsWith("touchpad:"))
        setting = "touchpad = { "+setting+" }";
    return ("hl.config({ input = { "+setting+" } }) -- omaset "+key).toUtf8();
}

bool save(QString path, QByteArray bytes) {
    QSaveFile f(path);
    f.setDirectWriteFallback(false);
    return f.open(QIODevice::WriteOnly) && f.write(bytes)==bytes.size() && f.commit();
}
}

// Only replace a line this app could have generated. Preserve all other
// bytes, including comments, custom Lua and other people's overrides.
Result writeInput(const QString &path, QString key, QString value, QString hyprctl) {
    QLockFile lock(path+".omaset.lock");
    QFile file(path);
    if (!options.value(key).contains(value) || !lock.tryLock(1000) || QFileInfo(path).isSymLink()
        || !file.open(QIODevice::ReadOnly) || file.size()>1024*1024)
        return {{},tr("Cannot safely edit %1").arg(path)};
    auto errors = run({hyprctl,"configerrors"});
    if (!errors.ok() || !errors.output.isEmpty() || readOption(hyprctl,key).isEmpty())
        return {{},tr("Check your Hyprland session and configuration first.")};
    auto original = file.readAll();
    auto lines = original.split('\n');
    for (const auto &v : options.value(key))
        lines.removeAll(statement(key,v));
    if (lines.last().isEmpty())
        lines.removeLast();
    auto next = lines.join('\n')+"\n"+statement(key,value)+"\n";
    auto unchanged = [&](const QByteArray &expected) {
        QFile current(path);
        return !QFileInfo(path).isSymLink() && current.open(QIODevice::ReadOnly) && current.readAll()==expected;
    };
    if (!save(path+".omaset.bak",original) || !unchanged(original) || !save(path,next))
        return {{},tr("Could not save safely. Refresh and try again.")};
    auto reload = run({hyprctl,"reload"});
    errors = run({hyprctl,"configerrors"});
    if (reload.ok() && errors.ok() && errors.output.isEmpty() && readOption(hyprctl,key)==value)
        return {};
    if (!unchanged(next) || !save(path,original))
        return {{},tr("Check input.lua and its .omaset.bak backup.")};
    run({hyprctl,"reload"});
    return {{},tr("Hyprland rejected the change. Restored input.lua.")};
}

void inputControls(Page &page, bool keyboard) {
    auto path = QDir::homePath()+"/.config/hypr/input.lua";
    if (!QFileInfo(path).isFile())
        return;
    auto option = [&](QString key, QString title, QString suffix = {}) {
        auto current = readOption("hyprctl",key);
        if (current.isEmpty())
            return;
        const auto choices = options.value(key);
        QStringList labels;
        for (auto v : choices)
            labels << v+suffix;
        page.row(key,title,{},choices == switches ? "toggle" : "choice",current,choices,labels);
        page.actions[key] = {choices,[key,path](QString value){ return writeInput(path,key,value,"hyprctl"); },{}};
    };
    if (keyboard) {
        option("repeat_rate",tr("Key repeat rate")," Hz");
        option("repeat_delay",tr("Repeat delay")," ms");
    } else {
        option("sensitivity",tr("Pointer sensitivity"));
        if (page.actions.contains("touchpad")) {
            option("touchpad:natural_scroll",tr("Natural scrolling"));
            option("touchpad:tap_to_click",tr("Tap to click"));
            option("touchpad:disable_while_typing",tr("Disable touchpad while typing"));
        }
    }
}
