#pragma once
#include "settings.h"
void inputControls(Page &page, bool keyboard);
Result writeInput(const QString &path, QString key, QString value, QString hyprctl);
