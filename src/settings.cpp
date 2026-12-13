#include "settings.h"
#include <QDir>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLockFile>
#include <QProcess>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>

namespace {
constexpr auto tr = [](const char *s) { return QCoreApplication::translate("Settings", s); };
}
Result run(Args args, int timeout, bool detach) {
    const QString executable = args.takeFirst();
    if (QStandardPaths::findExecutable(executable).isEmpty())
        return {{}, tr("Missing program: %1").arg(executable)};
    if (detach)
        return QProcess::startDetached(executable, args) ? Result{} : Result{{}, tr("Could not open %1").arg(executable)};
    QProcess p;
    if (executable == "pacman" || executable == "nmcli" || executable == "bluetoothctl" || executable == "lpstat") {
        auto env = QProcessEnvironment::systemEnvironment();
        env.insert("LC_ALL", "C");
        p.setProcessEnvironment(env);
    }
    p.setStandardInputFile(QProcess::nullDevice());
    p.start(executable, args);
    if (!p.waitForStarted(2000))
        return {{}, p.errorString()};
    if (!p.waitForFinished(timeout)) {
        p.kill();
        p.waitForFinished(1000);
        return {{}, tr("%1 timed out").arg(executable)};
    }
    const QString out = QString::fromUtf8(p.readAllStandardOutput()).trimmed();
    if (p.exitStatus() == QProcess::NormalExit && p.exitCode() == 0)
        return {out, {}};
    const QString err = QString::fromUtf8(p.readAllStandardError()).simplified();
    return {{}, err.isEmpty() ? tr("%1 failed").arg(executable) : err.left(320)};
}

QString readFile(const QString &path) {
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.read(1024 * 1024)).trimmed() : QString();
}

QString currentDir() { return QDir::homePath() + "/.local/state/omarchy/current"; }
QString shellPath() { return QDir::homePath() + "/.config/omarchy/shell.json"; }

int baseSize() {
    for (const auto &path : {QDir::homePath() + "/.config/omarchy/shell.toml", currentDir() + "/theme/shell.toml"}) {
        bool font = false;
        for (const auto &line : readFile(path).split('\n')) {
            if (line.trimmed().startsWith('['))
                font = line.trimmed().startsWith("[font]");
            static const QRegularExpression size("^\\s*base-size\\s*=\\s*(\\d+)");
            auto match = size.match(line);
            if (font && match.hasMatch())
                return qBound(9, match.captured(1).toInt(), 20);
        }
    }
    return 12;
}

Result updateIdle(const QString &path, QString key, int seconds) {
    if ((key != "lock" && key != "screensaver") || seconds < 30 || seconds > 3600)
        return {{}, tr("Invalid timeout")};
    QLockFile lock(path + ".omaset.lock");
    if (!lock.tryLock(1000) || QFileInfo(path).isSymLink())
        return {{}, tr("Cannot safely edit %1").arg(path)};
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly) || file.size() > 1024 * 1024)
        return {{}, tr("Cannot read %1").arg(path)};
    auto original = file.readAll();
    auto config = QJsonDocument::fromJson(original);
    auto root = config.object();
    if (!config.isObject() || (root.contains("idle") && !root["idle"].isObject()))
        return {{}, tr("Invalid shell configuration")};
    auto idle = root.value("idle").toObject();
    idle[key] = seconds;
    root["idle"] = idle;
    auto save = [](QString name, const QByteArray &data) {
        QSaveFile out(name);
        out.setDirectWriteFallback(false);
        return out.open(QIODevice::WriteOnly) && out.write(data) == data.size() && out.commit();
    };
    if (!save(path + ".omaset.bak", original) || !file.seek(0) || file.readAll() != original ||
        readFile(path) != QString::fromUtf8(original).trimmed() || !save(path, QJsonDocument(root).toJson()))
        return {{}, tr("Could not save safely. Refresh and try again.")};
    return {};
}

void Page::group(QString title) {
    groups.append(QVariantMap{{"title", title}, {"rows", QVariantList{}}});
}

void Page::row(QString id, QString title, QString hint, QString kind, QString value,
               QStringList choices, QStringList labels, QString confirmation, QString icon) {
    auto group = groups.last().toMap();
    auto rows = group["rows"].toList();
    if (labels.size() != choices.size())
        labels = choices;
    QVariantMap data{{"id", id}, {"title", title}, {"hint", hint}, {"kind", kind},
                     {"value", value}, {"choices", choices}, {"labels", labels},
                     {"confirmation", confirmation}};
    if (!icon.isEmpty())
        data.insert("icon", icon);
    rows.append(data);
    group["rows"] = rows;
    groups.last() = group;
}

void Page::info(QString title, QString value, QString hint, QString icon) {
    row({}, title, hint, "info", value, {}, {}, {}, icon);
}

void Page::open(QString id, QString title, QString hint, Args command, QString confirm, bool detach) {
    if (QStandardPaths::findExecutable(command.first()).isEmpty()) {
        info(title, tr("Missing program: %1").arg(command.first()), hint);
        return;
    }
    actions[id] = {{""}, [command, detach](QString) { return run(command, 8000, detach); }, confirm, true};
    row(id, title, hint, "open", {}, {}, {}, confirm);
}

void Page::choice(QString id, QString title, QString hint, QString value, QStringList choices,
                  Args command, QStringList labels, QString confirm) {
    if (choices.isEmpty() || value.isEmpty()) {
        info(title, value, hint, id);
        return;
    }
    actions[id] = {choices, [command](QString v) { return run(command + Args{v}, 60000); }, confirm};
    row(id, title, hint, "choice", value, choices, labels, confirm);
}

void Page::toggle(QString id, QString title, QString hint, QString state, Args command,
                  QString confirm, bool inverted) {
    if (state != "on" && state != "off") {
        info(title, {}, hint, id);
        return;
    }
    actions[id] = {{"on", "off"}, [command, inverted](QString v) {
        return run(command + Args{(v == "on") != inverted ? "on" : "off"}, 15000);
    }, confirm};
    row(id, title, hint, "toggle", state, {}, {}, confirm);
}

void Page::slider(QString id, QString title, QString hint, int value, Args command, int minimum) {
    if (value < 0) {
        info(title, {}, hint, id);
        return;
    }
    QStringList allowed;
    for (int i = minimum; i <= 100; ++i)
        allowed << QString::number(i);
    actions[id] = {allowed, [command](QString v) { return run(command + Args{v + "%"}, 6000); }, {}};
    row(id, title, hint, "slider", QString::number(value), allowed);
}

Result Page::apply(QString id, QString value, bool confirmed, bool allowExternal) const {
    const auto a = actions.value(id);
    if (!a.run || !a.allowed.contains(value) || (a.external && !allowExternal))
        return {{}, tr("Setting or value unavailable")};
    if (!a.confirmation.isEmpty() && !confirmed)
        return {{}, a.confirmation};
    return a.run(value);
}

QVariantMap Page::data() const {
    return {{"groups", groups}, {"appearance", appearance}};
}
