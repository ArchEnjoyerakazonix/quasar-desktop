#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

class SettingsStore;

/// Whole-configuration snapshots the user takes and returns to.
///
/// A profile is the user layer of settings.json saved as a file under
/// ~/.config/quasar/profiles. Applying one is a single undoable
/// transaction, so a profile that turns out wrong is one Ctrl+Z away.
class ProfilesModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QVariantList profiles READ profiles NOTIFY profilesChanged)
    Q_PROPERTY(QString activeProfileId READ activeProfileId NOTIFY profilesChanged)

public:
    explicit ProfilesModel(QObject *parent = nullptr);

    static ProfilesModel *create(QQmlEngine *, QJSEngine *);
    static ProfilesModel *global();

    QVariantList profiles() const { return m_profiles; }
    QString activeProfileId() const { return m_activeProfileId; }

    Q_INVOKABLE void refresh();

    /// Snapshots the current settings under \a name and makes it active.
    Q_INVOKABLE bool saveCurrentAs(const QString &name);

    /// Applies a saved profile as one undo step.
    Q_INVOKABLE bool switchProfile(const QString &profileId);

    Q_INVOKABLE bool renameProfile(const QString &profileId, const QString &newName);
    Q_INVOKABLE bool deleteProfile(const QString &profileId);
    Q_INVOKABLE bool importProfile(const QString &sourceFilePath);
    Q_INVOKABLE bool exportProfile(const QString &profileId, const QString &targetFilePath);

signals:
    void profilesChanged();
    void profileSwitched(bool success, const QString &message);

private:
    void loadProfiles();
    QString filePathFor(const QString &profileId) const;
    static QString idFromName(const QString &name);

    QVariantList m_profiles;
    QString m_activeProfileId;

    SettingsStore *m_store = nullptr;
};

} // namespace gf
