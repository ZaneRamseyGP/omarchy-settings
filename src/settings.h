#pragma once

#include <QCoreApplication>
#include <QVariantMap>
#include <functional>

using Args = QStringList;
struct Result {
    QString output, error;
    bool ok() const { return error.isEmpty(); }
};

struct Action {
    QStringList allowed;
    std::function<Result(QString)> run;
    QString confirmation;
    bool external = false;
};

// Each snapshot owns the operations that were valid for its devices and choices.
// Neither QML nor the CLI supplies command lines.
struct Page {
    QVariantList groups;
    QVariantMap appearance;
    QHash<QString, Action> actions;
    void group(QString title);
    void row(QString id, QString title, QString hint, QString kind, QString value = {},
             QStringList choices = {}, QStringList labels = {}, QString confirmation = {}, QString icon = {});
    void info(QString title, QString value, QString hint = {}, QString icon = {});
    void open(QString id, QString title, QString hint, Args command, QString confirm = {}, bool detach = false);
    void choice(QString id, QString title, QString hint, QString value, QStringList choices,
                Args command, QStringList labels = {}, QString confirm = {});
    void toggle(QString id, QString title, QString hint, QString state, Args command,
                QString confirm = {}, bool inverted = false);
    void slider(QString id, QString title, QString hint, int value, Args command, int minimum = 0);
    Result apply(QString id, QString value, bool confirmed, bool allowExternal = false) const;
    QVariantMap data() const;
};

Result run(Args args, int timeout = 2500, bool detach = false);
QString readFile(const QString &path);
QString currentDir();
QString wallpaperUrl();
QString shellPath();
int baseSize();
Page loadPage(QString name);
QStringList pageIds();
Result updateIdle(const QString &path, QString key, int seconds);
