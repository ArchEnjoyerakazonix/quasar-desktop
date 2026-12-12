#pragma once

#include <QHash>
#include <QJsonObject>
#include <QString>
#include <QStringList>
#include <QVariant>

namespace gf {

/// Metadata for one settable leaf. Types and default values come from
/// `data/defaults.json`; constraints and human-facing metadata come from
/// `data/schema.json`, which only has to mention keys that need more than a
/// type check.
struct SchemaEntry
{
    QString     path;
    QString     type;            // "bool" | "int" | "double" | "string" | "array" | "object"
    QVariant    defaultValue;
    bool        hasRange   = false;
    double      minimum    = 0.0;
    double      maximum    = 0.0;
    QStringList allowed;         // enum values, empty when unconstrained
    QString     title;           // search index
    QStringList keywords;        // search synonyms
    QString     backend;         // "hyprland" | "quickshell" | "" (no live backend)
    bool        needsRestart = false;
    bool        privileged   = false;   // requires the v1.1 polkit helper
};

/// Compiled-in contract for `settings.json`: defaults, types, ranges.
/// Immutable and shared; validation never touches the filesystem.
class SettingsSchema
{
public:
    static const SettingsSchema &instance();

    quint32 version() const { return m_version; }

    /// The vendor default tree (already merged with /usr/share when installed).
    const QJsonObject &defaults() const { return m_defaults; }

    bool contains(const QString &path) const { return m_entries.contains(path); }
    const SchemaEntry *entry(const QString &path) const;
    QStringList allPaths() const { return m_entries.keys(); }

    /// Validates and normalizes \a value for \a path.
    /// Numbers are clamped to the declared range, ints are rounded, enums are
    /// rejected when unknown. Returns an Undefined QJsonValue on failure.
    QJsonValue coerce(const QString &path, const QVariant &value, QString *error = nullptr) const;

    /// Strips unknown keys from \a tree and reports them, so a config written
    /// by a newer build degrades instead of exploding.
    QJsonObject prune(const QJsonObject &tree, QStringList *removed = nullptr) const;

private:
    SettingsSchema();
    void indexDefaults(const QJsonObject &node, const QString &prefix);
    void applyConstraints(const QJsonObject &constraints);

    quint32 m_version = 1;
    QJsonObject m_defaults;
    QHash<QString, SchemaEntry> m_entries;
};

} // namespace gf
