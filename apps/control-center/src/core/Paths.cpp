#include "Paths.h"

#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QStandardPaths>

namespace gf::paths {

QString userConfigDir()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation)
           + QStringLiteral("/quasar");
}

QString userSettingsFile()
{
    return userConfigDir() + QStringLiteral("/settings.json");
}

QString systemSettingsFile()
{
    return QStringLiteral("/etc/quasar/settings.json");
}

QString builtinDefaultsResource()
{
    return QStringLiteral(":/qt/qml/Quasar/Core/data/defaults.json");
}

QString vendorDefaultsFile()
{
    const QString installed = QStringLiteral("/usr/share/quasar/defaults.json");
    return QFileInfo::exists(installed) ? installed : builtinDefaultsResource();
}

QString themesDir()
{
    return userConfigDir() + QStringLiteral("/themes");
}

QString profilesDir()
{
    return userConfigDir() + QStringLiteral("/profiles");
}

QString thumbnailCacheDir()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation)
           + QStringLiteral("/quasar/thumbs");
}

QString backupFileFor(const QString &path)
{
    const QString stamp = QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-hhmmss"));
    return path + QLatin1Char('.') + stamp + QStringLiteral(".bak");
}

QString ensureDir(const QString &dir)
{
    QDir().mkpath(dir);
    return dir;
}

} // namespace gf::paths
