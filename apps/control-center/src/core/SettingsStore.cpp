#include "SettingsStore.h"

#include "JsonUtils.h"
#include "Migrator.h"
#include "Paths.h"
#include "SettingsSchema.h"

#include <QCoreApplication>
#include <QFile>
#include <QFileInfo>
#include <QLoggingCategory>

Q_LOGGING_CATEGORY(lcStore, "quasar.store")

namespace gf {

namespace {
constexpr int kDebounceMs = 400;   // approved write timing
}

SettingsStore *SettingsStore::instance()
{
    static SettingsStore *store = new SettingsStore(qApp);
    return store;
}

SettingsStore::SettingsStore(QObject *parent)
    : QObject(parent)
{
    m_flushTimer.setSingleShot(true);
    m_flushTimer.setInterval(kDebounceMs);
    connect(&m_flushTimer, &QTimer::timeout, this, &SettingsStore::flush);

    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, &SettingsStore::onFileChanged);
}

void SettingsStore::load()
{
    const SettingsSchema &schema = SettingsSchema::instance();

    m_vendor = schema.defaults();

    QString error;
    m_system = json::readFile(paths::systemSettingsFile(), &error);
    if (!m_system.isEmpty())
        qCInfo(lcStore) << "loaded system overrides from" << paths::systemSettingsFile();

    const QString userFile = paths::userSettingsFile();
    QJsonObject rawUser = json::readFile(userFile, &error);
    if (rawUser.isEmpty() && QFile::exists(userFile)) {
        // Corrupt file: keep it, start from defaults, tell the user.
        const QString backup = paths::backupFileFor(userFile);
        QFile::copy(userFile, backup);
        qCCritical(lcStore) << "settings.json unreadable:" << error << "-- backup kept at" << backup;
        emit writeFailed(tr("settings.json could not be read (%1). Defaults loaded; your file was kept at %2.")
                             .arg(error, backup));
    }

    const Migrator::Result migration = Migrator::run(rawUser, schema.version(), userFile);
    m_readOnly = migration.fromFuture;
    for (const QString &line : migration.log)
        qCInfo(lcStore) << "migration:" << line;

    QStringList unknown;
    m_user = schema.prune(migration.tree, &unknown);
    if (!unknown.isEmpty())
        qCWarning(lcStore) << "ignoring unknown keys:" << unknown;

    m_revision = static_cast<quint64>(m_user.value(QStringLiteral("revision")).toDouble(0));

    rebuildEffective();
    m_loaded = true;

    paths::ensureDir(paths::userConfigDir());
    if (QFile::exists(userFile))
        m_watcher.addPath(userFile);
    else
        m_watcher.addPath(paths::userConfigDir());   // pick the file up once it appears

    if (migration.migrated) {
        // A migration changes the tree without producing a patch; without this
        // flag flush() would bail out and the old keys would come back on every
        // launch.
        m_structuralRewrite = true;
        scheduleFlush(Origin::Internal);
    }

    qCInfo(lcStore) << "loaded revision" << m_revision
                    << "with" << json::leafPaths(m_user).size() << "user overrides";
}

void SettingsStore::rebuildEffective()
{
    m_effective = json::deepMerge(json::deepMerge(m_vendor, m_system), m_user);
}

QVariant SettingsStore::value(const QString &path) const
{
    const QJsonValue v = json::valueAt(m_effective, path);
    return v.isUndefined() ? QVariant() : v.toVariant();
}

QVariant SettingsStore::defaultValue(const QString &path) const
{
    const QJsonValue v = json::valueAt(json::deepMerge(m_vendor, m_system), path);
    return v.isUndefined() ? QVariant() : v.toVariant();
}

bool SettingsStore::isDefault(const QString &path) const
{
    return json::valueAt(m_user, path).isUndefined();
}

bool SettingsStore::setValue(const QString &path, const QVariant &value, Origin origin, QString *error)
{
    return setMany(QVariantMap{ { path, value } }, origin, error);
}

bool SettingsStore::setMany(const QVariantMap &patch, Origin origin, QString *error)
{
    if (patch.isEmpty())
        return true;

    if (m_readOnly) {
        const QString message = tr("This settings.json was written by a newer Quasar build; "
                                   "refusing to modify it.");
        if (error)
            *error = message;
        emit writeFailed(message);
        return false;
    }

    const SettingsSchema &schema = SettingsSchema::instance();

    // ---- validate everything first: all-or-nothing --------------------
    QMap<QString, QJsonValue> accepted;
    for (auto it = patch.constBegin(); it != patch.constEnd(); ++it) {
        QString localError;
        const QJsonValue coerced = schema.coerce(it.key(), it.value(), &localError);
        if (coerced.isUndefined()) {
            if (error)
                *error = localError;
            qCWarning(lcStore) << "rejected" << it.key() << ":" << localError;
            return false;
        }
        accepted.insert(it.key(), coerced);
    }

    // ---- apply --------------------------------------------------------
    bool anyChange = false;
    for (auto it = accepted.constBegin(); it != accepted.constEnd(); ++it) {
        const QVariant oldValue = value(it.key());
        const QVariant newValue = it.value().toVariant();
        if (oldValue == newValue)
            continue;

        json::setValueAt(m_user, it.key(), it.value());
        json::setValueAt(m_effective, it.key(), it.value());
        m_pendingPatch.insert(it.key(), newValue);
        anyChange = true;

        emit changed(it.key(), oldValue, newValue, origin);
    }

    if (anyChange)
        scheduleFlush(origin);
    return true;
}

bool SettingsStore::reset(const QString &path, Origin origin)
{
    const QStringList affected = [&] {
        const QJsonValue node = json::valueAt(m_user, path);
        if (node.isObject()) {
            QStringList paths;
            for (const QString &leaf : json::leafPaths(node.toObject()))
                paths << path + QLatin1Char('.') + leaf;
            return paths;
        }
        return node.isUndefined() ? QStringList() : QStringList{ path };
    }();

    if (affected.isEmpty())
        return false;

    for (const QString &leaf : affected) {
        const QVariant oldValue = value(leaf);
        json::removeAt(m_user, leaf);
        rebuildEffective();
        const QVariant newValue = value(leaf);
        m_pendingPatch.insert(leaf, newValue);
        emit changed(leaf, oldValue, newValue, origin);
    }

    scheduleFlush(origin);
    return true;
}

void SettingsStore::scheduleFlush(Origin origin)
{
    m_pendingOrigin = origin;
    m_flushTimer.start();   // restarting collapses a slider drag into one write
}

void SettingsStore::flush()
{
    if (!m_loaded || (m_pendingPatch.isEmpty() && !m_structuralRewrite))
        return;

    m_flushTimer.stop();

    const quint64 nextRevision = m_revision + 1;

    QJsonObject out = m_user;
    out.insert(QStringLiteral("schemaVersion"), static_cast<int>(SettingsSchema::instance().version()));
    out.insert(QStringLiteral("revision"), static_cast<double>(nextRevision));
    out.insert(QStringLiteral("meta"),
               QJsonObject{
                   { QStringLiteral("lastModified"), QDateTime::currentDateTimeUtc().toString(Qt::ISODate) },
                   { QStringLiteral("lastModifiedBy"), originName(m_pendingOrigin) },
               });

    QString error;
    if (!json::writeFileAtomically(paths::userSettingsFile(), out, &error)) {
        qCCritical(lcStore) << "write failed:" << error;
        emit writeFailed(error);
        return;   // keep the pending patch; the next change retries
    }

    m_user = out;
    m_revision = nextRevision;
    m_lastSelfWrite = QDateTime::currentDateTimeUtc();

    // Some editors replace rather than modify; re-arm the watcher.
    if (!m_watcher.files().contains(paths::userSettingsFile()))
        m_watcher.addPath(paths::userSettingsFile());

    m_structuralRewrite = false;
    const QVariantMap patch = std::exchange(m_pendingPatch, {});
    const QString section = json::commonSection(patch.keys());

    qCDebug(lcStore) << "persisted revision" << m_revision << "section" << section
                     << "keys" << patch.size();

    emit persisted(section, patch, m_revision, originName(m_pendingOrigin));
}

void SettingsStore::onFileChanged(const QString &path)
{
    Q_UNUSED(path)

    // Ignore the echo of our own write.
    if (m_lastSelfWrite.isValid() && m_lastSelfWrite.msecsTo(QDateTime::currentDateTimeUtc()) < 500)
        return;

    // An atomic write replaces the file, and QFileSystemWatcher follows the
    // inode, not the name: without this the first external write is also the
    // last one we ever hear about.
    if (!m_watcher.files().contains(paths::userSettingsFile()))
        m_watcher.addPath(paths::userSettingsFile());

    QString error;
    const QJsonObject raw = json::readFile(paths::userSettingsFile(), &error);
    if (raw.isEmpty() && !error.isEmpty()) {
        qCWarning(lcStore) << "external change unreadable, keeping in-memory state:" << error;
        return;
    }

    const QJsonObject before = m_effective;
    m_user = SettingsSchema::instance().prune(raw);
    m_revision = static_cast<quint64>(m_user.value(QStringLiteral("revision")).toDouble(m_revision + 1));
    rebuildEffective();

    const QVariantMap patch = json::diff(before, m_effective);
    if (patch.isEmpty())
        return;

    qCInfo(lcStore) << "reloaded from disk;" << patch.size() << "keys differ";

    for (auto it = patch.constBegin(); it != patch.constEnd(); ++it)
        emit changed(it.key(), json::valueAt(before, it.key()).toVariant(), it.value(), Origin::File);

    emit reloadedFromDisk(patch, m_revision);
}

QString SettingsStore::originName(Origin origin)
{
    switch (origin) {
    case Origin::Ui:       return QStringLiteral("control-center");
    case Origin::DBus:     return QStringLiteral("dbus");
    case Origin::File:     return QStringLiteral("file");
    case Origin::Internal: return QStringLiteral("internal");
    }
    return QStringLiteral("unknown");
}

} // namespace gf
