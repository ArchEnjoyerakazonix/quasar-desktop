#pragma once

#include <QJsonObject>
#include <QJsonValue>
#include <QString>
#include <QStringList>
#include <QVariantMap>

/// Key-path helpers over a QJsonObject tree.
///
/// A "path" is a dot-separated key chain such as
/// `windowManager.switcher.styles.isometric3d.tiltDeg`.
/// Arrays are always treated as opaque leaves: we never index into them with a
/// path, because array indices are not stable identities.
namespace gf::json {

/// Recursive merge; \a overlay wins. Objects merge, everything else replaces.
QJsonObject deepMerge(const QJsonObject &base, const QJsonObject &overlay);

/// Returns Undefined when the path does not exist.
QJsonValue valueAt(const QJsonObject &root, const QString &path);

/// Creates intermediate objects as needed. Returns false when an intermediate
/// key exists but is not an object.
bool setValueAt(QJsonObject &root, const QString &path, const QJsonValue &value);

/// Removes a leaf and prunes intermediate objects that became empty.
bool removeAt(QJsonObject &root, const QString &path);

/// Every leaf path in the tree, depth-first.
QStringList leafPaths(const QJsonObject &root, const QString &prefix = QString());

/// Flattens the tree into { "a.b.c": value } form -- the wire shape used by the
/// D-Bus `SettingsChanged` patch argument.
QVariantMap flatten(const QJsonObject &root, const QString &prefix = QString());

/// Leaf paths whose values differ between the two trees (added, removed or
/// changed). Used to turn "the file changed underneath us" into a patch.
QVariantMap diff(const QJsonObject &before, const QJsonObject &after);

/// The common ancestor of every path in \a paths, e.g.
/// { "appearance.effects.blur.size", "appearance.effects.rounding" }
///   -> "appearance.effects"
QString commonSection(const QStringList &paths);

QJsonObject readFile(const QString &path, QString *error = nullptr);

/// Atomic write: QSaveFile (temp file + fsync + rename) plus an fsync of the
/// containing directory, so a power loss can never leave a truncated config.
bool writeFileAtomically(const QString &path, const QJsonObject &object, QString *error = nullptr);

} // namespace gf::json
