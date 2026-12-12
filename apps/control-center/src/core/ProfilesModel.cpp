#include "ProfilesModel.h"

#include "JsonUtils.h"
#include "Paths.h"
#include "SettingsController.h"
#include "SettingsStore.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QRegularExpression>
#include <QUrl>

Q_LOGGING_CATEGORY(lcProfiles, "quasar.profiles")

namespace gf {

namespace {
constexpr auto kActiveKey = "advanced.activeProfile";
}

static ProfilesModel *s_profilesInstance = nullptr;

ProfilesModel::ProfilesModel(QObject *parent)
    : QObject(parent)
    , m_store(SettingsStore::instance())
{
    s_profilesInstance = this;
    if (m_store)
        m_activeProfileId = m_store->value(QLatin1String(kActiveKey)).toString();
    loadProfiles();
}

ProfilesModel *ProfilesModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

ProfilesModel *ProfilesModel::global()
{
    if (!s_profilesInstance)
        s_profilesInstance = new ProfilesModel();
    return s_profilesInstance;
}

QString ProfilesModel::idFromName(const QString &name)
{
    QString id = name.trimmed().toLower();
    id.replace(QRegularExpression(QStringLiteral("[^a-z0-9]+")), QStringLiteral("-"));
    while (id.startsWith(QLatin1Char('-')))
        id.remove(0, 1);
    while (id.endsWith(QLatin1Char('-')))
        id.chop(1);
    return id;
}

QString ProfilesModel::filePathFor(const QString &profileId) const
{
    return paths::profilesDir() + QLatin1Char('/') + profileId + QStringLiteral(".json");
}

void ProfilesModel::loadProfiles()
{
    QVariantList list;

    const QDir dir(paths::ensureDir(paths::profilesDir()));
    const QFileInfoList files = dir.entryInfoList({QStringLiteral("*.json")}, QDir::Files, QDir::Name);
    for (const QFileInfo &fi : files) {
        QString error;
        const QJsonObject obj = json::readFile(fi.absoluteFilePath(), &error);
        if (obj.isEmpty() && !error.isEmpty()) {
            qCWarning(lcProfiles) << "skipping unreadable profile" << fi.fileName() << error;
            continue;
        }

        const QJsonObject meta = obj.value(QStringLiteral("profile")).toObject();
        const QString id = fi.completeBaseName();
        const int keyCount = json::leafPaths(obj.value(QStringLiteral("settings")).toObject()).size();

        list.append(QVariantMap{
            { QStringLiteral("id"), id },
            { QStringLiteral("name"), meta.value(QStringLiteral("name")).toString(id) },
            { QStringLiteral("description"),
              tr("%n saved setting(s) · captured %1", nullptr, keyCount)
                  .arg(meta.value(QStringLiteral("created")).toString(tr("unknown date"))) },
            { QStringLiteral("icon"), QStringLiteral("layers") },
            { QStringLiteral("isActive"), id == m_activeProfileId },
        });
    }

    m_profiles = list;
    emit profilesChanged();
}

void ProfilesModel::refresh()
{
    if (m_store)
        m_activeProfileId = m_store->value(QLatin1String(kActiveKey)).toString();
    loadProfiles();
}

bool ProfilesModel::saveCurrentAs(const QString &name)
{
    if (!m_store) return false;

    const QString id = idFromName(name);
    if (id.isEmpty()) {
        emit profileSwitched(false, tr("Give the profile a name"));
        return false;
    }

    QJsonObject settings = m_store->userLayer();
    // Bookkeeping is not configuration.
    for (const QString &key : { QStringLiteral("meta"), QStringLiteral("revision"),
                                QStringLiteral("schemaVersion"), QStringLiteral("$schema") }) {
        settings.remove(key);
    }

    QJsonObject file;
    file.insert(QStringLiteral("profile"),
                QJsonObject{
                    { QStringLiteral("name"), name.trimmed() },
                    { QStringLiteral("created"), QDateTime::currentDateTime().toString(Qt::ISODate) },
                });
    file.insert(QStringLiteral("settings"), settings);

    paths::ensureDir(paths::profilesDir());
    QString error;
    if (!json::writeFileAtomically(filePathFor(id), file, &error)) {
        emit profileSwitched(false, tr("Could not save the profile: %1").arg(error));
        return false;
    }

    m_activeProfileId = id;
    m_store->setValue(QLatin1String(kActiveKey), id);
    loadProfiles();
    emit profileSwitched(true, tr("Saved “%1”").arg(name.trimmed()));
    return true;
}

bool ProfilesModel::switchProfile(const QString &profileId)
{
    if (!m_store) return false;

    QString error;
    const QJsonObject file = json::readFile(filePathFor(profileId), &error);
    const QJsonObject settings = file.value(QStringLiteral("settings")).toObject();
    if (settings.isEmpty()) {
        emit profileSwitched(false, tr("That profile is empty or unreadable"));
        return false;
    }

    QVariantMap patch = json::flatten(settings);
    patch.insert(QLatin1String(kActiveKey), profileId);

    const QString name = file.value(QStringLiteral("profile")).toObject()
                             .value(QStringLiteral("name")).toString(profileId);

    // One undo entry for the whole profile, not one per key.
    auto *settingsController = SettingsController::global();
    bool ok = false;
    if (settingsController) {
        settingsController->beginTransaction(tr("Applied profile “%1”").arg(name));
        ok = settingsController->setMany(patch, tr("Applied profile “%1”").arg(name));
        settingsController->commitTransaction();
    } else {
        ok = m_store->setMany(patch, SettingsStore::Origin::Ui, &error);
    }

    if (!ok) {
        emit profileSwitched(false, tr("Could not apply the profile: %1").arg(error));
        return false;
    }

    m_activeProfileId = profileId;
    loadProfiles();
    emit profileSwitched(true, tr("Applied “%1”").arg(name));
    return true;
}

bool ProfilesModel::renameProfile(const QString &profileId, const QString &newName)
{
    QString error;
    QJsonObject file = json::readFile(filePathFor(profileId), &error);
    if (file.isEmpty()) {
        emit profileSwitched(false, tr("Profile not found"));
        return false;
    }

    QJsonObject meta = file.value(QStringLiteral("profile")).toObject();
    meta.insert(QStringLiteral("name"), newName.trimmed());
    file.insert(QStringLiteral("profile"), meta);

    if (!json::writeFileAtomically(filePathFor(profileId), file, &error)) {
        emit profileSwitched(false, tr("Could not rename: %1").arg(error));
        return false;
    }
    loadProfiles();
    emit profileSwitched(true, tr("Renamed to “%1”").arg(newName.trimmed()));
    return true;
}

bool ProfilesModel::deleteProfile(const QString &profileId)
{
    if (!QFile::remove(filePathFor(profileId))) {
        emit profileSwitched(false, tr("Could not delete the profile"));
        return false;
    }
    if (m_activeProfileId == profileId) {
        m_activeProfileId.clear();
        if (m_store)
            m_store->reset(QLatin1String(kActiveKey));
    }
    loadProfiles();
    emit profileSwitched(true, tr("Profile deleted"));
    return true;
}

bool ProfilesModel::importProfile(const QString &sourceFilePath)
{
    QString path = sourceFilePath;
    if (path.startsWith(QLatin1String("file://")))
        path = QUrl(path).toLocalFile();

    QString error;
    const QJsonObject file = json::readFile(path, &error);
    if (file.isEmpty()) {
        emit profileSwitched(false, tr("Could not read %1").arg(QFileInfo(path).fileName()));
        return false;
    }

    // Accept both a profile bundle and a bare settings tree.
    QJsonObject settings = file.value(QStringLiteral("settings")).toObject();
    QString name = file.value(QStringLiteral("profile")).toObject()
                       .value(QStringLiteral("name")).toString();
    if (settings.isEmpty()) {
        settings = file;
        settings.remove(QStringLiteral("meta"));
        settings.remove(QStringLiteral("revision"));
        settings.remove(QStringLiteral("schemaVersion"));
    }
    if (name.isEmpty())
        name = QFileInfo(path).completeBaseName();

    const QString id = idFromName(name);
    if (id.isEmpty() || settings.isEmpty()) {
        emit profileSwitched(false, tr("That file does not contain any settings"));
        return false;
    }

    QJsonObject out;
    out.insert(QStringLiteral("profile"),
               QJsonObject{
                   { QStringLiteral("name"), name },
                   { QStringLiteral("created"), QDateTime::currentDateTime().toString(Qt::ISODate) },
               });
    out.insert(QStringLiteral("settings"), settings);

    paths::ensureDir(paths::profilesDir());
    if (!json::writeFileAtomically(filePathFor(id), out, &error)) {
        emit profileSwitched(false, tr("Could not import: %1").arg(error));
        return false;
    }

    loadProfiles();
    emit profileSwitched(true, tr("Imported “%1”").arg(name));
    return true;
}

bool ProfilesModel::exportProfile(const QString &profileId, const QString &targetFilePath)
{
    QString path = targetFilePath;
    if (path.startsWith(QLatin1String("file://")))
        path = QUrl(path).toLocalFile();

    QString error;
    const QJsonObject file = json::readFile(filePathFor(profileId), &error);
    if (file.isEmpty()) {
        emit profileSwitched(false, tr("Profile not found"));
        return false;
    }
    if (!json::writeFileAtomically(path, file, &error)) {
        emit profileSwitched(false, tr("Could not export: %1").arg(error));
        return false;
    }
    emit profileSwitched(true, tr("Exported to %1").arg(QFileInfo(path).fileName()));
    return true;
}

} // namespace gf
