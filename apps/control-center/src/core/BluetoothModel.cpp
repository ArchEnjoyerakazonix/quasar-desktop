#include "BluetoothModel.h"

#include <QDBusInterface>
#include <QDBusReply>
#include <QDBusMessage>
#include <QDBusArgument>
#include <QLoggingCategory>

Q_LOGGING_CATEGORY(lcBluetooth, "quasar.bluetooth")

namespace gf {

static BluetoothModel *s_btInstance = nullptr;

BluetoothModel::BluetoothModel(QObject *parent)
    : QObject(parent)
{
    s_btInstance = this;

    QDBusConnection systemBus = QDBusConnection::systemBus();
    if (systemBus.isConnected()) {
        systemBus.connect(QStringLiteral("org.bluez"),
                          QStringLiteral("/"),
                          QStringLiteral("org.freedesktop.DBus.ObjectManager"),
                          QStringLiteral("InterfacesAdded"),
                          this,
                          SLOT(onInterfacesAdded(QDBusObjectPath,QVariantMap)));

        systemBus.connect(QStringLiteral("org.bluez"),
                          QStringLiteral("/"),
                          QStringLiteral("org.freedesktop.DBus.ObjectManager"),
                          QStringLiteral("InterfacesRemoved"),
                          this,
                          SLOT(onInterfacesRemoved(QDBusObjectPath,QStringList)));

        systemBus.connect(QStringLiteral("org.bluez"),
                          m_adapterPath,
                          QStringLiteral("org.freedesktop.DBus.Properties"),
                          QStringLiteral("PropertiesChanged"),
                          this,
                          SLOT(onPropertiesChanged(QString,QVariantMap,QStringList)));
    }

    refresh();
}

BluetoothModel *BluetoothModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

BluetoothModel *BluetoothModel::global()
{
    if (!s_btInstance)
        s_btInstance = new BluetoothModel();
    return s_btInstance;
}

bool BluetoothModel::powered() const
{
    return m_powered;
}

void BluetoothModel::setPowered(bool power)
{
    QDBusInterface iface(QStringLiteral("org.bluez"),
                         m_adapterPath,
                         QStringLiteral("org.freedesktop.DBus.Properties"),
                         QDBusConnection::systemBus());
    if (iface.isValid()) {
        iface.call(QStringLiteral("Set"),
                   QStringLiteral("org.bluez.Adapter1"),
                   QStringLiteral("Powered"),
                   QVariant::fromValue(QDBusVariant(power)));
        m_powered = power;
        emit poweredChanged();
    }
}

bool BluetoothModel::discovering() const
{
    return m_discovering;
}

bool BluetoothModel::pairable() const
{
    return m_pairable;
}

void BluetoothModel::setPairable(bool p)
{
    QDBusInterface iface(QStringLiteral("org.bluez"),
                         m_adapterPath,
                         QStringLiteral("org.freedesktop.DBus.Properties"),
                         QDBusConnection::systemBus());
    if (iface.isValid()) {
        iface.call(QStringLiteral("Set"),
                   QStringLiteral("org.bluez.Adapter1"),
                   QStringLiteral("Pairable"),
                   QVariant::fromValue(QDBusVariant(p)));
        m_pairable = p;
        emit pairableChanged();
    }
}

QString BluetoothModel::adapterName() const
{
    return m_adapterName;
}

QString BluetoothModel::adapterAddress() const
{
    return m_adapterAddress;
}

QVariantList BluetoothModel::devices() const
{
    return m_devices;
}

int BluetoothModel::connectedCount() const
{
    return m_connectedCount;
}

void BluetoothModel::startDiscovery()
{
    QDBusInterface adapter(QStringLiteral("org.bluez"),
                           m_adapterPath,
                           QStringLiteral("org.bluez.Adapter1"),
                           QDBusConnection::systemBus());
    if (adapter.isValid()) {
        adapter.call(QStringLiteral("StartDiscovery"));
        m_discovering = true;
        emit discoveringChanged();
    }
}

void BluetoothModel::stopDiscovery()
{
    QDBusInterface adapter(QStringLiteral("org.bluez"),
                           m_adapterPath,
                           QStringLiteral("org.bluez.Adapter1"),
                           QDBusConnection::systemBus());
    if (adapter.isValid()) {
        adapter.call(QStringLiteral("StopDiscovery"));
        m_discovering = false;
        emit discoveringChanged();
    }
}

QString BluetoothModel::devicePathFromAddress(const QString &address) const
{
    QString formatted = address;
    formatted.replace(QLatin1Char(':'), QLatin1Char('_'));
    return QStringLiteral("%1/dev_%2").arg(m_adapterPath, formatted);
}

void BluetoothModel::connectDevice(const QString &address)
{
    const QString devPath = devicePathFromAddress(address);
    QDBusInterface dev(QStringLiteral("org.bluez"),
                       devPath,
                       QStringLiteral("org.bluez.Device1"),
                       QDBusConnection::systemBus());
    if (dev.isValid()) {
        dev.asyncCall(QStringLiteral("Connect"));
    }
}

void BluetoothModel::disconnectDevice(const QString &address)
{
    const QString devPath = devicePathFromAddress(address);
    QDBusInterface dev(QStringLiteral("org.bluez"),
                       devPath,
                       QStringLiteral("org.bluez.Device1"),
                       QDBusConnection::systemBus());
    if (dev.isValid()) {
        dev.asyncCall(QStringLiteral("Disconnect"));
    }
}

void BluetoothModel::pairDevice(const QString &address)
{
    const QString devPath = devicePathFromAddress(address);
    QDBusInterface dev(QStringLiteral("org.bluez"),
                       devPath,
                       QStringLiteral("org.bluez.Device1"),
                       QDBusConnection::systemBus());
    if (dev.isValid()) {
        dev.asyncCall(QStringLiteral("Pair"));
    }
}

void BluetoothModel::removeDevice(const QString &address)
{
    const QString devPath = devicePathFromAddress(address);
    QDBusInterface adapter(QStringLiteral("org.bluez"),
                           m_adapterPath,
                           QStringLiteral("org.bluez.Adapter1"),
                           QDBusConnection::systemBus());
    if (adapter.isValid()) {
        adapter.call(QStringLiteral("RemoveDevice"), QVariant::fromValue(QDBusObjectPath(devPath)));
        refresh();
    }
}

void BluetoothModel::refresh()
{
    queryAdapter();
    queryDevices();
}

void BluetoothModel::queryAdapter()
{
    QDBusInterface iface(QStringLiteral("org.bluez"),
                         m_adapterPath,
                         QStringLiteral("org.freedesktop.DBus.Properties"),
                         QDBusConnection::systemBus());
    if (iface.isValid()) {
        QDBusReply<QVariantMap> reply = iface.call(QStringLiteral("GetAll"), QStringLiteral("org.bluez.Adapter1"));
        if (reply.isValid()) {
            const QVariantMap props = reply.value();
            m_powered = props.value(QStringLiteral("Powered")).toBool();
            m_discovering = props.value(QStringLiteral("Discovering")).toBool();
            m_pairable = props.value(QStringLiteral("Pairable")).toBool();
            m_adapterName = props.value(QStringLiteral("Alias")).toString();
            if (m_adapterName.isEmpty())
                m_adapterName = props.value(QStringLiteral("Name")).toString();
            m_adapterAddress = props.value(QStringLiteral("Address")).toString();

            emit poweredChanged();
            emit discoveringChanged();
            emit pairableChanged();
            emit adapterNameChanged();
            emit adapterAddressChanged();
        }
    }
}

void BluetoothModel::queryDevices()
{
    QDBusInterface objManager(QStringLiteral("org.bluez"),
                              QStringLiteral("/"),
                              QStringLiteral("org.freedesktop.DBus.ObjectManager"),
                              QDBusConnection::systemBus());
    if (!objManager.isValid()) return;

    QDBusMessage msg = objManager.call(QStringLiteral("GetManagedObjects"));
    if (msg.type() != QDBusMessage::ReplyMessage || msg.arguments().isEmpty()) return;

    const QDBusArgument arg = msg.arguments().at(0).value<QDBusArgument>();
    QMap<QDBusObjectPath, QMap<QString, QVariantMap>> objects;
    arg >> objects;

    QVariantList list;
    int connected = 0;

    for (auto it = objects.begin(); it != objects.end(); ++it) {
        const QString path = it.key().path();
        const QMap<QString, QVariantMap> ifaces = it.value();

        if (ifaces.contains(QStringLiteral("org.bluez.Device1"))) {
            const QVariantMap devProps = ifaces.value(QStringLiteral("org.bluez.Device1"));
            QVariantMap item;
            const QString addr = devProps.value(QStringLiteral("Address")).toString();
            QString name = devProps.value(QStringLiteral("Alias")).toString();
            if (name.isEmpty())
                name = devProps.value(QStringLiteral("Name")).toString();
            if (name.isEmpty())
                name = addr;

            const bool isConnected = devProps.value(QStringLiteral("Connected")).toBool();
            const bool isPaired = devProps.value(QStringLiteral("Paired")).toBool();
            const bool isTrusted = devProps.value(QStringLiteral("Trusted")).toBool();
            const QString icon = devProps.value(QStringLiteral("Icon"), QStringLiteral("bluetooth")).toString();

            if (isConnected) connected++;

            item[QStringLiteral("address")] = addr;
            item[QStringLiteral("name")] = name;
            item[QStringLiteral("connected")] = isConnected;
            item[QStringLiteral("paired")] = isPaired;
            item[QStringLiteral("trusted")] = isTrusted;
            item[QStringLiteral("icon")] = icon;
            item[QStringLiteral("path")] = path;
            list.append(item);
        }
    }

    m_devices = list;
    m_connectedCount = connected;
    emit devicesChanged();
    emit connectedCountChanged();
}

void BluetoothModel::onInterfacesAdded(const QDBusObjectPath &, const QVariantMap &)
{
    queryDevices();
}

void BluetoothModel::onInterfacesRemoved(const QDBusObjectPath &, const QStringList &)
{
    queryDevices();
}

void BluetoothModel::onPropertiesChanged(const QString &interface, const QVariantMap &changed, const QStringList &)
{
    if (interface == QLatin1String("org.bluez.Adapter1")) {
        if (changed.contains(QStringLiteral("Powered"))) {
            m_powered = changed.value(QStringLiteral("Powered")).toBool();
            emit poweredChanged();
        }
        if (changed.contains(QStringLiteral("Discovering"))) {
            m_discovering = changed.value(QStringLiteral("Discovering")).toBool();
            emit discoveringChanged();
        }
    }
    queryDevices();
}

} // namespace gf
