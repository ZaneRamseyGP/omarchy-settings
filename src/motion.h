#pragma once

#include "settings.h"

struct Motion {
    QString path;
    QString profile;
    bool desktop;

    static Motion read();
    void addTo(Page &page) const;
    Result apply(const QString &next) const;
};
