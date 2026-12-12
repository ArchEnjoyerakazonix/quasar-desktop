#pragma once

#include <QString>

/// Canonical on-disk locations. Nothing else in the codebase may hard-code a
/// path; that keeps the sandboxed/test builds and the real session in sync.
namespace gf::paths {

/// ~/.config/quasar
QString userConfigDir();

/// ~/.config/quasar/settings.json -- the only file we ever write.
QString userSettingsFile();

/// /etc/quasar/settings.json -- admin overrides (read-only for us).
QString systemSettingsFile();

/// /usr/share/quasar/defaults.json -- vendor defaults. Falls back to the
/// copy compiled into the binary when the package is not installed.
QString vendorDefaultsFile();

/// Resource path of the compiled-in defaults.
QString builtinDefaultsResource();

QString themesDir();
QString profilesDir();
QString thumbnailCacheDir();

/// Timestamped backup target for a config file, e.g.
/// ~/.config/quasar/settings.json.20260831-151100.bak
QString backupFileFor(const QString &path);

/// Creates \a dir (recursively) and returns it.
QString ensureDir(const QString &dir);

} // namespace gf::paths
