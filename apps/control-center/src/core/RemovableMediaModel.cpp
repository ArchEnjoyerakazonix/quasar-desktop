#include "RemovableMediaModel.h"
#include "SettingsStore.h"

#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusArgument>
#include <QLoggingCategory>

Q_LOGGING_CATEGORY(lcRemovable, "quasar.removable")

namespace gf {

static RemovableMediaModel *s_removableInstance = nullptr;

RemovableMediaModel::RemovableMediaModel(QObject *parent)
    : QObject(parent)
    , m_store(SettingsStore::instance())
{
    s_removableInstance = this;

    QDBusConnection systemBus = QDBusConnection::systemBus();
    if (systemBus.isConnected()) {
        systemBus.connect(QStringLiteral("org.freedesktop.UDisks2"),
                          QStringLiteral("/org/freedesktop/UDisks2"),
                          QStringLiteral("org.freedesktop.DBus.ObjectManager"),
                          QStringLiteral("InterfacesAdded"),
                          this,
                          SLOT(refresh()));

        systemBus.connect(QStringLiteral("org.freedesktop.UDisks2"),
                          QStringLiteral("/org/freedesktop/UDisks2"),
                          QStringLiteral("org.freedesktop.DBus.ObjectManager"),
                          QStringLiteral("InterfacesRemoved"),
                          this,
                          SLOT(refresh()));
    }

    refresh();
}

RemovableMediaModel *RemovableMediaModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

RemovableMediaModel *RemovableMediaModel::global()
{
    if (!s_removableInstance)
        s_removableInstance = new RemovableMediaModel();
    return s_removableInstance;
}

QVariantList RemovableMediaModel::devices() const
{
    return m_devices;
}

int RemovableMediaModel::removableCount() const
{
    return m_removableCount;
}

bool RemovableMediaModel::automountEnabled() const
{
    return m_store ? m_store->value(QStringLiteral("system.removableMedia.automount")).toBool() : true;
}

void RemovableMediaModel::setAutomountEnabled(bool enabled)
{
    if (automountEnabled() != enabled && m_store) {
        m_store->setValue(QStringLiteral("system.removableMedia.automount"), enabled);
        emit automountEnabledChanged();
    }
}

bool RemovableMediaModel::openFolderOnMount() const
{
    return m_store ? m_store->value(QStringLiteral("system.removableMedia.openFolder")).toBool() : true;
}

void RemovableMediaModel::setOpenFolderOnMount(bool open)
{
    if (openFolderOnMount() != open && m_store) {
        m_store->setValue(QStringLiteral("system.removableMedia.openFolder"), open);
        emit openFolderOnMountChanged();
    }
}

void RemovableMediaModel::mountDevice(const QString &devicePath)
{
    QDBusInterface iface(QStringLiteral("org.freedesktop.UDisks2"),
                         devicePath,
                         QStringLiteral("org.freedesktop.UDisks2.Filesystem"),
                         QDBusConnection::systemBus());
    if (iface.isValid()) {
        QVariantMap options;
        QDBusMessage reply = iface.call(QStringLiteral("Mount"), options);
        if (reply.type() == QDBusMessage::ReplyMessage) {
            emit actionResult(devicePath, true, QStringLiteral("Mounted successfully"));
        } else {
            emit actionResult(devicePath, false, reply.errorMessage());
        }
        refresh();
    }
}

void RemovableMediaModel::unmountDevice(const QString &devicePath)
{
    QDBusInterface iface(QStringLiteral("org.freedesktop.UDisks2"),
                         devicePath,
                         QStringLiteral("org.freedesktop.UDisks2.Filesystem"),
                         QDBusConnection::systemBus());
    if (iface.isValid()) {
        QVariantMap options;
        QDBusMessage reply = iface.call(QStringLiteral("Unmount"), options);
        if (reply.type() == QDBusMessage::ReplyMessage) {
            emit actionResult(devicePath, true, QStringLiteral("Unmounted successfully"));
        } else {
            emit actionResult(devicePath, false, reply.errorMessage());
        }
        refresh();
    }
}

void RemovableMediaModel::ejectDevice(const QString &devicePath)
{
    // Usually Drive interface on parent drive object
    QDBusInterface block(QStringLiteral("org.freedesktop.UDisks2"),
                         devicePath,
                         QStringLiteral("org.freedesktop.UDisks2.Block"),
                         QDBusConnection::systemBus());
    if (block.isValid()) {
        const QDBusObjectPath drivePath = block.property("Drive").value<QDBusObjectPath>();
        if (!drivePath.path().isEmpty() && drivePath.path() != QLatin1String("/")) {
            QDBusInterface drive(QStringLiteral("org.freedesktop.UDisks2"),
                                 drivePath.path(),
                                 QStringLiteral("org.freedesktop.UDisks2.Drive"),
                                 QDBusConnection::systemBus());
            if (drive.isValid()) {
                QVariantMap options;
                drive.call(QStringLiteral("Eject"), options);
                refresh();
            }
        }
    }
}

void RemovableMediaModel::refresh()
{
    queryBlockDevices();
}

void RemovableMediaModel::queryBlockDevices()
{
    QDBusInterface objManager(QStringLiteral("org.freedesktop.UDisks2"),
                              QStringLiteral("/org/freedesktop/UDisks2"),
                              QStringLiteral("org.freedesktop.DBus.ObjectManager"),
                              QDBusConnection::systemBus());
    if (!objManager.isValid()) return;

    QDBusMessage msg = objManager.call(QStringLiteral("GetManagedObjects"));
    if (msg.type() != QDBusMessage::ReplyMessage || msg.arguments().isEmpty()) return;

    const QDBusArgument arg = msg.arguments().at(0).value<QDBusArgument>();
    QMap<QDBusObjectPath, QMap<QString, QVariantMap>> objects;
    arg >> objects;

    QVariantList list;
    int removable = 0;

    for (auto it = objects.begin(); it != objects.end(); ++it) {
        const QString path = it.key().path();
        const QMap<QString, QVariantMap> ifaces = it.value();

        if (ifaces.contains(QStringLiteral("org.freedesktop.UDisks2.Block"))) {
            const QVariantMap blockProps = ifaces.value(QStringLiteral("org.freedesktop.UDisks2.Block"));
            const QByteArray rawDev = blockProps.value(QStringLiteral("Device")).toByteArray();
            QString devName = QString::fromUtf8(rawDev);
            devName.remove(QChar(0));
            const qulonglong size = blockProps.value(QStringLiteral("Size")).toULongLong();
            const QString idLabel = blockProps.value(QStringLiteral("IdLabel")).toString();
            const QString idType = blockProps.value(QStringLiteral("IdType")).toString();
            const bool hintSystem = blockProps.value(QStringLiteral("HintSystem")).toBool();

            // Skip zero-sized or loop devices without filesystem
            if (size == 0 || devName.contains(QLatin1String("loop")))
                continue;

            QString mountPoint;
            bool isMounted = false;

            if (ifaces.contains(QStringLiteral("org.freedesktop.UDisks2.Filesystem"))) {
                const QVariantMap fsProps = ifaces.value(QStringLiteral("org.freedesktop.UDisks2.Filesystem"));
                const QVariant mountVariant = fsProps.value(QStringLiteral("MountPoints"));
                if (mountVariant.canConvert<QList<QByteArray>>()) {
                    const auto mps = mountVariant.value<QList<QByteArray>>();
                    if (!mps.isEmpty()) {
                        mountPoint = QString::fromUtf8(mps.first());
                        isMounted = true;
                    }
                }
            }

            const bool isRemovable = !hintSystem;
            if (isRemovable) removable++;

            QVariantMap item;
            item[QStringLiteral("path")] = path;
            item[QStringLiteral("device")] = devName;
            item[QStringLiteral("label")] = idLabel.isEmpty() ? devName : idLabel;
            item[QStringLiteral("fsType")] = idType;
            item[QStringLiteral("sizeGb")] = QString::number(size / (1024.0 * 1024.0 * 1024.0), 'f', 1) + QStringLiteral(" GB");
            item[QStringLiteral("mountPoint")] = mountPoint;
            item[QStringLiteral("isMounted")] = isMounted;
            item[QStringLiteral("isRemovable")] = isRemovable;

            list.append(item);
        }
    }

    m_devices = list;
    m_removableCount = removable;
    emit devicesChanged();
    emit removableCountChanged();
}

} // namespace gf
