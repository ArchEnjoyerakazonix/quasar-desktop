#include "PortalModel.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusInterface>
#include <QDBusReply>
#include <QFile>
#include <QLoggingCategory>

Q_LOGGING_CATEGORY(lcPortal, "quasar.portal")

namespace gf {

namespace {

constexpr auto kPortalService = "org.freedesktop.portal.Desktop";
constexpr auto kPortalPath = "/org/freedesktop/portal/desktop";

/// A portal is present when its own interface answers the `version` property on
/// the shared object path -- there is no single flag that covers all of them.
int portalVersion(const QString &interface)
{
    QDBusInterface props(QLatin1String(kPortalService), QLatin1String(kPortalPath),
                         QStringLiteral("org.freedesktop.DBus.Properties"),
                         QDBusConnection::sessionBus());
    if (!props.isValid())
        return 0;

    const QDBusReply<QVariant> reply = props.call(QStringLiteral("Get"), interface, QStringLiteral("version"));
    if (!reply.isValid())
        return 0;
    return reply.value().toInt();
}

/// Reads the executable behind the bus name, so the reported backend is the one
/// actually serving requests rather than a guess.
QString serviceExecutable(const QString &service)
{
    QDBusConnectionInterface *bus = QDBusConnection::sessionBus().interface();
    if (!bus)
        return {};

    const QDBusReply<uint> pid = bus->servicePid(service);
    if (!pid.isValid())
        return {};

    QFile comm(QStringLiteral("/proc/%1/comm").arg(pid.value()));
    if (!comm.open(QIODevice::ReadOnly | QIODevice::Text))
        return {};
    return QString::fromUtf8(comm.readAll()).trimmed();
}

} // namespace

static PortalModel *s_portalInstance = nullptr;

PortalModel::PortalModel(QObject *parent)
    : QObject(parent)
{
    s_portalInstance = this;
    probePortals();
}

PortalModel *PortalModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

PortalModel *PortalModel::global()
{
    if (!s_portalInstance)
        s_portalInstance = new PortalModel();
    return s_portalInstance;
}

void PortalModel::probePortals()
{
    QDBusConnectionInterface *bus = QDBusConnection::sessionBus().interface();
    const bool hasPortal = bus && bus->isServiceRegistered(QLatin1String(kPortalService)).value();

    // Name the frontend and, when one is running, the desktop implementation
    // that backs it. Both are read from the bus, never assumed.
    if (!hasPortal) {
        m_backendImpl = tr("No portal service on the session bus");
    } else {
        QString frontend = serviceExecutable(QLatin1String(kPortalService));
        if (frontend.isEmpty())
            frontend = QStringLiteral("xdg-desktop-portal");

        QStringList impls;
        if (bus) {
            const QStringList names = bus->registeredServiceNames().value();
            for (const QString &name : names) {
                if (name.startsWith(QLatin1String("org.freedesktop.impl.portal.desktop.")))
                    impls << name.section(QLatin1Char('.'), -1);
            }
        }
        impls.removeDuplicates();
        m_backendImpl = impls.isEmpty() ? frontend
                                        : QStringLiteral("%1 (%2)").arg(frontend, impls.join(QStringLiteral(", ")));
    }

    struct Def {
        const char *id;
        const char *name;
        const char *icon;
        const char *interface;
        const char *persistence;
    };

    static const Def kDefs[] = {
        {"screencast", QT_TR_NOOP("Screen cast & window sharing"), "monitor",
         "org.freedesktop.portal.ScreenCast", QT_TR_NOOP("Session-only (PipeWire stream)")},
        {"camera", QT_TR_NOOP("Camera access"), "video",
         "org.freedesktop.portal.Camera", QT_TR_NOOP("Portal-controlled prompt")},
        {"location", QT_TR_NOOP("Location access"), "map-pin",
         "org.freedesktop.portal.Location", QT_TR_NOOP("Persistent (permission store)")},
        {"filechooser", QT_TR_NOOP("File chooser"), "folder",
         "org.freedesktop.portal.FileChooser", QT_TR_NOOP("Per-selection grant")},
        {"clipboard", QT_TR_NOOP("Clipboard"), "clipboard",
         "org.freedesktop.portal.Clipboard", QT_TR_NOOP("Bound to an active session")}
    };

    QVariantList list;
    for (const auto &d : kDefs) {
        const int version = hasPortal ? portalVersion(QString::fromLatin1(d.interface)) : 0;

        QVariantMap m;
        m[QStringLiteral("id")] = QString::fromLatin1(d.id);
        m[QStringLiteral("name")] = tr(d.name);
        m[QStringLiteral("icon")] = QString::fromLatin1(d.icon);
        m[QStringLiteral("interface")] = QString::fromLatin1(d.interface);
        m[QStringLiteral("persistence")] = tr(d.persistence);
        m[QStringLiteral("version")] = version;
        m[QStringLiteral("isAvailable")] = version > 0;
        list.append(m);
    }

    m_portals = list;
    emit portalsChanged();
}

void PortalModel::refresh()
{
    probePortals();
}

} // namespace gf
