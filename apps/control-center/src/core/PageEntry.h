#pragma once

#include <QString>
#include <QStringList>

namespace gf {

/// One node of the navigation tree. Categories are entries too (isCategory),
/// which lets routing, breadcrumbs and search treat everything uniformly.
struct PageEntry
{
    QString     id;          // "personalization" | "personalization/wallpaper"
    QString     categoryId;  // "personalization"
    QString     title;
    QString     subtitle;
    QString     icon;        // glyph today, SVG symbol name in P6
    QString     component;   // QML type in Quasar.App; empty -> PlaceholderPage
    QStringList keywords;    // search synonyms ("alt-tab", "task switcher", ...)
    QStringList settings;    // key paths/prefixes this page owns, for setting-level search
    QString     phase;       // "P2" | "P4" | "v1.1" -- informational for now
    bool        isCategory = false;
    bool        enabled    = true;
};

} // namespace gf
