#pragma once

#include <QJsonObject>
#include <QString>
#include <QStringList>

namespace gf {

/// Versioned upgrade chain for the user's settings.json.
///
/// Rules:
///  * migrations run in order, one version step at a time;
///  * a timestamped backup is written before the first step;
///  * a config from the *future* (higher schemaVersion than this build) is
///    never rewritten -- we load it read-mostly and warn, so downgrading a
///    package cannot destroy a newer config.
class Migrator
{
public:
    struct Result
    {
        QJsonObject tree;
        bool        migrated   = false;
        bool        fromFuture = false;
        QString     backupPath;
        QStringList log;
    };

    /// \a userTree is the raw user layer as read from disk.
    static Result run(const QJsonObject &userTree, quint32 targetVersion, const QString &sourceFile);

    /// Each step takes the tree at version N and returns it at version N+1.
    /// Public so the migration can be exercised without touching the filesystem.
    static QJsonObject stepTo2(const QJsonObject &in, QStringList *log);
    static QJsonObject stepTo3(const QJsonObject &in, QStringList *log);
    static QJsonObject stepTo4(const QJsonObject &in, QStringList *log);
    static QJsonObject stepTo5(const QJsonObject &in, QStringList *log);
    static QJsonObject stepTo6(const QJsonObject &in, QStringList *log);
    static QJsonObject stepTo7(const QJsonObject &in, QStringList *log);
};

} // namespace gf
