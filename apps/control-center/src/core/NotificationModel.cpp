#include "NotificationModel.h"

#include <QStandardPaths>
#include "SettingsStore.h"
#include <QFile>
#include <QTextStream>
#include <QVariantMap>

namespace gf {

namespace {

/// Path of the Quickshell config this desktop ships, resolved from the running
/// user's XDG config directory instead of a baked-in home directory.
QString quickshellConfigPath()
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation)
           + QStringLiteral("/quickshell/quasar");
}

} // namespace

static void writeDndRuntimeFlag(bool dnd) {
    QFile dndFile(QStringLiteral("/tmp/quasar_dnd"));
    if (dndFile.open(QIODevice::WriteOnly | QIODevice::Text)) {
        QTextStream out(&dndFile);
        out << (dnd ? "1\n" : "0\n");
        dndFile.close();
    }
}

NotificationModel::NotificationModel(QObject *parent)
    : QObject(parent)
{
    auto *store = SettingsStore::instance();
    if (store) {
        m_dnd = store->value(QStringLiteral("desktop.notifications.dnd")).toBool();
        m_banners = store->value(QStringLiteral("desktop.notifications.banners")).isValid() ? store->value(QStringLiteral("desktop.notifications.banners")).toBool() : true;
        m_showOnLockScreen = store->value(QStringLiteral("desktop.notifications.lockScreen")).isValid() ? store->value(QStringLiteral("desktop.notifications.lockScreen")).toBool() : true;
        m_playAlertSound = store->value(QStringLiteral("desktop.notifications.sound")).isValid() ? store->value(QStringLiteral("desktop.notifications.sound")).toBool() : true;
        m_suppressFullscreen = store->value(QStringLiteral("desktop.notifications.suppressFullscreen")).isValid() ? store->value(QStringLiteral("desktop.notifications.suppressFullscreen")).toBool() : true;
        m_durationIndex = store->value(QStringLiteral("desktop.notifications.durationIndex")).toInt();

        m_appQuasar = store->value(QStringLiteral("desktop.notifications.apps.quasar")).isValid() ? store->value(QStringLiteral("desktop.notifications.apps.quasar")).toBool() : true;
        m_appBrowser = store->value(QStringLiteral("desktop.notifications.apps.browser")).isValid() ? store->value(QStringLiteral("desktop.notifications.apps.browser")).toBool() : true;
        m_appTerminal = store->value(QStringLiteral("desktop.notifications.apps.terminal")).isValid() ? store->value(QStringLiteral("desktop.notifications.apps.terminal")).toBool() : true;
        m_appMessaging = store->value(QStringLiteral("desktop.notifications.apps.messaging")).isValid() ? store->value(QStringLiteral("desktop.notifications.apps.messaging")).toBool() : true;
    }

    // Write initial runtime flag
    writeDndRuntimeFlag(m_dnd);
}

void NotificationModel::setDnd(bool enabled)
{
    if (m_dnd != enabled) {
        m_dnd = enabled;
        emit dndChanged();
        syncToStore();

        // Broadcast to quickshell daemon via native IPC with 0ms latency
        QProcess::startDetached(QStringLiteral("quickshell"), {
            QStringLiteral("ipc"),
            QStringLiteral("-p"), quickshellConfigPath(),
            QStringLiteral("call"), QStringLiteral("notifs"), QStringLiteral("setDnd"),
            enabled ? QStringLiteral("true") : QStringLiteral("false")
        });
    }
}

void NotificationModel::setBanners(bool enabled)
{
    if (m_banners != enabled) {
        m_banners = enabled;
        emit bannersChanged();
        syncToStore();

        // Broadcast to quickshell daemon via native IPC with 0ms latency
        QProcess::startDetached(QStringLiteral("quickshell"), {
            QStringLiteral("ipc"),
            QStringLiteral("-p"), quickshellConfigPath(),
            QStringLiteral("call"), QStringLiteral("notifs"), QStringLiteral("setBanners"),
            enabled ? QStringLiteral("true") : QStringLiteral("false")
        });
    }
}

void NotificationModel::setShowOnLockScreen(bool enabled)
{
    if (m_showOnLockScreen != enabled) {
        m_showOnLockScreen = enabled;
        emit showOnLockScreenChanged();
        syncToStore();
    }
}

void NotificationModel::setPlayAlertSound(bool enabled)
{
    if (m_playAlertSound != enabled) {
        m_playAlertSound = enabled;
        emit playAlertSoundChanged();
        syncToStore();
    }
}

void NotificationModel::setSuppressFullscreen(bool enabled)
{
    if (m_suppressFullscreen != enabled) {
        m_suppressFullscreen = enabled;
        emit suppressFullscreenChanged();
        syncToStore();
    }
}

void NotificationModel::setDurationIndex(int index)
{
    if (m_durationIndex != index) {
        m_durationIndex = index;
        emit durationIndexChanged();
        syncToStore();
    }
}

void NotificationModel::setAppQuasar(bool enabled)
{
    if (m_appQuasar != enabled) {
        m_appQuasar = enabled;
        emit appPermissionsChanged();
        syncToStore();
    }
}

void NotificationModel::setAppBrowser(bool enabled)
{
    if (m_appBrowser != enabled) {
        m_appBrowser = enabled;
        emit appPermissionsChanged();
        syncToStore();
    }
}

void NotificationModel::setAppTerminal(bool enabled)
{
    if (m_appTerminal != enabled) {
        m_appTerminal = enabled;
        emit appPermissionsChanged();
        syncToStore();
    }
}

void NotificationModel::setAppMessaging(bool enabled)
{
    if (m_appMessaging != enabled) {
        m_appMessaging = enabled;
        emit appPermissionsChanged();
        syncToStore();
    }
}

void NotificationModel::syncToStore()
{
    auto *store = SettingsStore::instance();
    if (!store) return;

    store->setValue(QStringLiteral("desktop.notifications.dnd"), m_dnd);
    store->setValue(QStringLiteral("desktop.notifications.banners"), m_banners);
    store->setValue(QStringLiteral("desktop.notifications.lockScreen"), m_showOnLockScreen);
    store->setValue(QStringLiteral("desktop.notifications.sound"), m_playAlertSound);
    store->setValue(QStringLiteral("desktop.notifications.suppressFullscreen"), m_suppressFullscreen);
    store->setValue(QStringLiteral("desktop.notifications.durationIndex"), m_durationIndex);

    // Timeout in ms
    int timeouts[] = { 5000, 7000, 10000, 15000, 0 };
    int ms = (m_durationIndex >= 0 && m_durationIndex < 5) ? timeouts[m_durationIndex] : 5000;
    store->setValue(QStringLiteral("desktop.notifications.timeoutMs"), ms);
    
    // Immediate flush so Quickshell and file listeners pick it up with zero lag
    store->flush();

    // Fast atomic runtime DND flag
    writeDndRuntimeFlag(m_dnd);
}

bool NotificationModel::sendTestNotification()
{
    // If Do Not Disturb is active, strictly suppress popup and sound
    if (m_dnd) {
        return false;
    }

    if (!m_banners) {
        return false;
    }

    QProcess::startDetached(QStringLiteral("notify-send"), {
        QStringLiteral("Quasar Notifications"),
        QStringLiteral("Notification service is fully active and responsive!"),
        QStringLiteral("-i"), QStringLiteral("dialog-information"),
        QStringLiteral("-a"), QStringLiteral("Quasar Desktop")
    });

    if (m_playAlertSound) {
        QProcess::startDetached(QStringLiteral("pw-play"), {
            QStringLiteral("/usr/share/sounds/ocean/stereo/message-new-instant.oga")
        });
    }

    return true;
}

} // namespace gf
