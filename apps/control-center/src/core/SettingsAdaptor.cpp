#include "SettingsAdaptor.h"

#include "JsonUtils.h"
#include "SettingsSchema.h"
#include "SettingsStore.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QLoggingCategory>

Q_DECLARE_LOGGING_CATEGORY(lcDBus)

namespace gf {

SettingsAdaptor::SettingsAdaptor(QObject *parent, SettingsStore *store)
    : QDBusAbstractAdaptor(parent)
    , m_store(store)
{
    setAutoRelaySignals(false);
}

qulonglong SettingsAdaptor::revision() const
{
    return static_cast<qulonglong>(m_store->revision());
}

uint SettingsAdaptor::schemaVersion() const
{
    return SettingsSchema::instance().version();
}

QVariantMap SettingsAdaptor::GetAll() const
{
    return json::flatten(m_store->effective());
}

QDBusVariant SettingsAdaptor::Get(const QString &path) const
{
    return QDBusVariant(m_store->value(path));
}

bool SettingsAdaptor::Set(const QString &path, const QDBusVariant &value)
{
    QString error;
    if (m_store->setValue(path, value.variant(), SettingsStore::Origin::DBus, &error))
        return true;

    if (auto *connectionMessage = qobject_cast<QObject *>(parent()); connectionMessage)
        qCWarning(lcDBus) << "Set rejected:" << error;
    return false;
}

bool SettingsAdaptor::SetMany(const QVariantMap &patch)
{
    QVariantMap unwrapped;
    for (auto it = patch.constBegin(); it != patch.constEnd(); ++it) {
        unwrapped.insert(it.key(),
                         it.value().canConvert<QDBusVariant>()
                             ? it.value().value<QDBusVariant>().variant()
                             : it.value());
    }

    QString error;
    const bool ok = m_store->setMany(unwrapped, SettingsStore::Origin::DBus, &error);
    if (!ok)
        qCWarning(lcDBus) << "SetMany rejected:" << error;
    return ok;
}

bool SettingsAdaptor::Reset(const QString &path)
{
    return m_store->reset(path, SettingsStore::Origin::DBus);
}

void SettingsAdaptor::Activate(const QString &deepLink)
{
    // DBusNotifier connects to this on the parent object; the app raises its
    // window and Nav follows the deep link.
    QMetaObject::invokeMethod(parent(), "handleActivate", Qt::QueuedConnection,
                              Q_ARG(QString, deepLink));
}

QString SettingsAdaptor::Ping() const
{
    return QStringLiteral("quasar-control-center %1 schema %2 revision %3")
        .arg(QStringLiteral(QUASAR_VERSION))
        .arg(schemaVersion())
        .arg(revision());
}

} // namespace gf
