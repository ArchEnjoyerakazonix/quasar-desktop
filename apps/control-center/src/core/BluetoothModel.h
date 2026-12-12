#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <QDBusConnection>
#include <QDBusObjectPath>

namespace gf {

/**
 * BluetoothModel — Native BlueZ 5 D-Bus client singleton.
 * Uses org.bluez on the system bus.
 */
class BluetoothModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool powered READ powered WRITE setPowered NOTIFY poweredChanged)
    Q_PROPERTY(bool discovering READ discovering NOTIFY discoveringChanged)
    Q_PROPERTY(bool pairable READ pairable WRITE setPairable NOTIFY pairableChanged)
    Q_PROPERTY(QString adapterName READ adapterName NOTIFY adapterNameChanged)
    Q_PROPERTY(QString adapterAddress READ adapterAddress NOTIFY adapterAddressChanged)
    Q_PROPERTY(QVariantList devices READ devices NOTIFY devicesChanged)
    Q_PROPERTY(int connectedCount READ connectedCount NOTIFY connectedCountChanged)

public:
    explicit BluetoothModel(QObject *parent = nullptr);

    static BluetoothModel *create(QQmlEngine *, QJSEngine *);
    static BluetoothModel *global();

    bool powered() const;
    void setPowered(bool power);

    bool discovering() const;
    bool pairable() const;
    void setPairable(bool p);

    QString adapterName() const;
    QString adapterAddress() const;
    QVariantList devices() const;
    int connectedCount() const;

    Q_INVOKABLE void startDiscovery();
    Q_INVOKABLE void stopDiscovery();
    Q_INVOKABLE void connectDevice(const QString &address);
    Q_INVOKABLE void disconnectDevice(const QString &address);
    Q_INVOKABLE void pairDevice(const QString &address);
    Q_INVOKABLE void removeDevice(const QString &address);
    Q_INVOKABLE void refresh();

signals:
    void poweredChanged();
    void discoveringChanged();
    void pairableChanged();
    void adapterNameChanged();
    void adapterAddressChanged();
    void devicesChanged();
    void connectedCountChanged();

private slots:
    void onInterfacesAdded(const QDBusObjectPath &path, const QVariantMap &interfaces);
    void onInterfacesRemoved(const QDBusObjectPath &path, const QStringList &interfaces);
    void onPropertiesChanged(const QString &interface, const QVariantMap &changed, const QStringList &invalidated);

private:
    void queryAdapter();
    void queryDevices();
    QString devicePathFromAddress(const QString &address) const;

    bool m_powered = false;
    bool m_discovering = false;
    bool m_pairable = false;
    QString m_adapterName;
    QString m_adapterAddress;
    QString m_adapterPath = QStringLiteral("/org/bluez/hci0");
    QVariantList m_devices;
    int m_connectedCount = 0;
};

} // namespace gf
