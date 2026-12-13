#pragma once

#include "settings.h"

namespace Glass {
QString path();
QVariantMap defaults();
QVariantMap read();
bool linked();
Result save(const QVariantMap &values, const QVariantMap &previous);
}
