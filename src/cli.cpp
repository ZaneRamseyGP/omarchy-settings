#include "cli.h"
#include "settings.h"
#include "glass.h"
#include <QDir>
#include <QJsonDocument>
#include <QSaveFile>
#include <QTextStream>

int cli(QStringList args) {
    bool json = args.removeAll("--json");
    bool confirm = args.removeAll("--confirm");
    auto reply = [json](QVariantMap data,QString error = {}) {
        if (!error.isEmpty())
            data["error"] = error;
        QTextStream stream(error.isEmpty() ? stdout : stderr);
        stream << QJsonDocument::fromVariant(data).toJson(json ? QJsonDocument::Compact : QJsonDocument::Indented)
               << Qt::endl;
        return error.isEmpty() ? 0 : 1;
    };
    if (args == QStringList{"--help"} || args == QStringList{"-h"}) {
        QTextStream(stdout) << "omaset [open [PAGE]] | list | show PAGE | set PAGE KEY VALUE [--confirm] | glass [KEY VALUE] | skill install\n"
                             << "Use --json with list, show, set, glass or skill install.\n";
        return 0;
    }
    if (args == QStringList{"--version"})
        return reply({{"version",QCoreApplication::applicationVersion()}});
    if (args.value(0)=="glass" && (args.size()==1 || args.size()==3)) {
        auto values = Glass::read();
        if (args.size()==3) {
            auto previous = values;
            bool ok = false;
            values[args[1]] = args[2].toInt(&ok);
            if (args[1]=="tint") values["dye"]=0;
            if (args[1]=="dye") values["tint"]=0;
            if (!ok) return reply({},"Expected an integer");
            if (!confirm && (args[1]=="desktop" || (args[1]=="blur" && previous["desktop"].toBool())))
                return reply({},"Desktop blur can reload Hyprland. Use --confirm.");
            const auto result = Glass::save(values,previous);
            if (!result.ok()) return reply({},result.error);
        }
        return reply(values);
    }
    if (args == QStringList{"list"})
        return reply({{"pages",pageIds()}});
    if (args == QStringList{"skill","install"}) {
        const auto dir = QDir::homePath()+"/.agents/skills/omaset";
        QSaveFile file(dir+"/SKILL.md");
        file.setDirectWriteFallback(false);
        const auto contents = readFile(":/SKILL.md").toUtf8();
        if (!QDir().mkpath(dir) || QFileInfo::exists(file.fileName()) || contents.isEmpty()
            || !file.open(QIODevice::WriteOnly) || file.write(contents)!=contents.size() || !file.commit())
            return reply({},"Could not install skill or file already exists");
        return reply({{"path",file.fileName()}});
    }
    if (!pageIds().contains(args.value(1)))
        return reply({},"Unknown page or command. See omaset --help");
    if (args.size()==2 && args.first()=="show")
        return reply(loadPage(args[1]).data());
    if (args.size()==4 && args.first()=="set") {
        auto page = loadPage(args[1]);
        auto result = page.apply(args[2],args[3],confirm);
        return reply({{"ok",result.ok()}},result.error);
    }
    return reply({},"See omaset --help");
}
