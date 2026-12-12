#include "DBusNotifier.h"

#include "SettingsAdaptor.h"
#include "SettingsStore.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusInterface>
#include <QDBusReply>
#include <QLoggingCategory>

Q_LOGGING_CATEGORY(lcDBus, "quasar.dbus")

namespace gf {

DBusNotifier::DBusNotifier(SettingsStore *store, QObject *parent)
    : QObject(parent)
    , m_store(store)
{
}

bool DBusNotifier::tryOwnService()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        qCWarning(lcDBus) << "no session bus:" << bus.lastError().message()
                          << "-- running without IPC (settings still persist)";
        return true;   // degrade gracefully rather than refuse to start
    }

    m_owned = bus.registerService(QLatin1String(kServiceName));
    if (!m_owned)
        qCInfo(lcDBus) << kServiceName << "already owned -- this launch will activate it instead";
    return m_owned;
}

bool DBusNotifier::registerObject()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return false;

    m_adaptor = new SettingsAdaptor(this, m_store);

    if (!bus.registerObject(QLatin1String(kObjectPath), this,
                            QDBusConnection::ExportAdaptors | QDBusConnection::ExportAllSlots)) {
        qCWarning(lcDBus) << "could not export" << kObjectPath << ":" << bus.lastError().message();
        return false;
    }

    // One persisted write -> one broadcast.
    connect(m_store, &SettingsStore::persisted, this,
            [this](const QString &section, const QVariantMap &patch, quint64 revision, const QString &origin) {
                qCDebug(lcDBus) << "SettingsChanged" << section << patch.keys() << "rev" << revision;
                emit m_adaptor->SettingsChanged(section, patch, static_cast<qulonglong>(revision), origin);
            });

    // A hand edit of settings.json must reach the shell too.
    connect(m_store, &SettingsStore::reloadedFromDisk, this,
            [this](const QVariantMap &patch, quint64 revision) {
                emit m_adaptor->SettingsChanged(QStringLiteral("*"), patch,
                                                static_cast<qulonglong>(revision),
                                                QStringLiteral("file"));
            });

    qCInfo(lcDBus) << "exported" << kInterfaceName << "on" << kObjectPath;
    return true;
}

bool DBusNotifier::callActivateOnRunning(const QString &deepLink)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return false;

    QDBusInterface iface(QLatin1String(kServiceName), QLatin1String(kObjectPath),
                         QLatin1String(kInterfaceName), bus);
    if (!iface.isValid()) {
        qCWarning(lcDBus) << "running instance not reachable:" << iface.lastError().message();
        return false;
    }

    const QDBusReply<void> reply = iface.call(QStringLiteral("Activate"), deepLink);
    if (!reply.isValid()) {
        qCWarning(lcDBus) << "Activate failed:" << reply.error().message();
        return false;
    }
    return true;
}

void DBusNotifier::handleActivate(const QString &deepLink)
{
    qCInfo(lcDBus) << "activation requested" << (deepLink.isEmpty() ? QStringLiteral("(no deep link)") : deepLink);
    emit activationRequested(deepLink);
}

void DBusNotifier::notifyThemeApplied(const QString &themeId)
{
    if (m_adaptor)
        emit m_adaptor->ThemeApplied(themeId);
}

void DBusNotifier::requestReload(const QString &target)
{
    if (m_adaptor)
        emit m_adaptor->ReloadRequested(target);
}

} // namespace gf
