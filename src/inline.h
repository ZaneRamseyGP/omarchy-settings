#pragma once
#include "settings.h"

// The editor exposes only the four user configuration files linked by pages.
namespace Inline {
QVariantMap inspect(const QString &id);
QString configPath(QString section, QString id);
QVariantMap readConfig(const QString &path);
Result saveConfig(const QString &path, const QString &original, const QString &text);
}
