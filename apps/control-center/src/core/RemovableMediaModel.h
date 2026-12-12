#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

namespace gf {

class SettingsStore;

/**
 * RemovableMediaModel — UDisks2 D-Bus client singleton.
 * Manages block devices, partitions, mount/unmount actions, and automount policies.
 */
class RemovableMediaModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QVariantList devices READ devices NOTIFY devicesChanged)
    Q_PROPERTY(int removableCount READ removableCount NOTIFY removableCountChanged)
    Q_PROPERTY(bool automountEnabled READ automountEnabled WRITE setAutomountEnabled NOTIFY automountEnabledChanged)
    Q_PROPERTY(bool openFolderOnMount READ openFolderOnMount WRITE setOpenFolderOnMount NOTIFY openFolderOnMountChanged)

public:
    explicit RemovableMediaModel(QObject *parent = nullptr);

    static RemovableMediaModel *create(QQmlEngine *, QJSEngine *);
    static RemovableMediaModel *global();

    QVariantList devices() const;
    int removableCount() const;

    bool automountEnabled() const;
    void setAutomountEnabled(bool enabled);

    bool openFolderOnMount() const;
    void setOpenFolderOnMount(bool open);

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void mountDevice(const QString &devicePath);
    Q_INVOKABLE void unmountDevice(const QString &devicePath);
    Q_INVOKABLE void ejectDevice(const QString &devicePath);

signals:
    void devicesChanged();
    void removableCountChanged();
    void automountEnabledChanged();
    void openFolderOnMountChanged();
    void actionResult(const QString &device, bool success, const QString &message);

private:
    void queryBlockDevices();

    SettingsStore *m_store = nullptr;
    QVariantList m_devices;
    int m_removableCount = 0;
};

} // namespace gf
