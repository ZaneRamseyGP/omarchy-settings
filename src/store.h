#pragma once

#include "settings.h"
#include <QImage>

namespace Catalog {
using Items = QList<QVariantMap>;
Items themes(const QString &html);
Items plugins(const QByteArray &json);
}

class Store : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(QString notice READ notice NOTIFY changed)
    Q_PROPERTY(QStringList categories READ categories NOTIFY changed)
public:
    bool busy() const { return m_busy; }
    QString notice() const { return m_notice; }
    QStringList categories() const { return m_categories; }
    Q_INVOKABLE QStringList swatches(const QImage &preview) const;
    Q_INVOKABLE void load(QString section, bool refresh = false);
    Q_INVOKABLE QVariantMap search(QString term, QString filter, QString category, int limit) const;
    Q_INVOKABLE QVariantMap lookup(QString key) const;
    Q_INVOKABLE void activate(QString key, bool installed, QString operation);

signals:
    void tool(QStringList args);
    void changed();
    void themeAdded(QString name);
    void message(QString text, bool error);

private:
    QString m_section, m_notice;
    QStringList m_categories;
    Catalog::Items m_items;
    int m_generation = 0;
    bool m_busy = false, m_installing = false;
};
