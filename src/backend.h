#pragma once

#include "settings.h"
#include "glass.h"
#include "store.h"
#include <QFileSystemWatcher>
#include <QTimer>

class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantMap page READ page NOTIFY pageChanged)
    Q_PROPERTY(QVariantList menus READ menus NOTIFY menusChanged)
    Q_PROPERTY(QString current READ current NOTIFY currentChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(int textSize READ textSize NOTIFY pageChanged)
    Q_PROPERTY(QString motionProfile READ motionProfile NOTIFY pageChanged)
    Q_PROPERTY(QVariantMap glass READ glass NOTIFY glassChanged)
    Q_PROPERTY(QVariantMap glassDefaults READ glassDefaults CONSTANT)
    Q_PROPERTY(bool glassLinked READ glassLinked NOTIFY glassChanged)
    Q_PROPERTY(QString wallpaper READ wallpaper NOTIFY pageChanged)
    Q_PROPERTY(QString logo READ logo CONSTANT)
    Q_PROPERTY(Store *store READ store CONSTANT)

public:
    using Loader = std::function<Page(QString)>;
    explicit Backend(Loader loader = loadPage);
    QVariantMap page() const { return m_page.data(); }
    QVariantList menus() const { return m_menus; }
    QString current() const { return m_current; }
    QString motionProfile() const { return m_profile; }
    QVariantMap glass() const { return m_glass; }
    QVariantMap glassDefaults() const { return Glass::defaults(); }
    bool glassLinked() const { return m_linked; }
    Q_INVOKABLE void saveGlass(QVariantMap values, QVariantMap previous);
    QString wallpaper() const { return m_wallpaper; }
    QString logo() const;
    Store *store() { return &m_store; }
    bool busy() const { return m_busy; }
    bool loading() const { return m_loading; }
    int textSize() const { return m_size; }
    Q_INVOKABLE void select(QString id);
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void apply(QString id, QString value, bool confirmed);
    Q_INVOKABLE void openMenu(QString route);
    void translateMenus(QString language);

signals:
    void glassChanged();
    void glassSaved(QString error);
    void pageChanged();
    void currentChanged();
    void busyChanged();
    void loadingChanged();
    void menusChanged();
    void message(QString text, bool error);

private:
    void watch();
    void submit(std::function<Result()> action);
    Loader m_loader;
    Store m_store;
    Page m_page;
    QVariantMap m_glass = Glass::defaults();
    bool m_linked = false;
    QVariantList m_menus;
    QString m_current, m_wallpaper, m_motionPath, m_profile;
    int m_size = 12, m_generation = 0;
    bool m_busy = false, m_loading = false;
    QFileSystemWatcher m_files;
    QTimer m_refresh;
};
