#pragma once

#include <QObject>
#include <QString>

namespace gf {

class SettingsAdaptor;
class SettingsStore;

/// Owns the session-bus presence of the control center.
///
/// Two jobs:
///  1. Single instance (approved): the first process to own the well-known name
///     `org.quasar.Settings` is the app. Any later launch fails to own it,
///     calls Activate() on the running one -- passing its deep link -- and quits.
///  2. Change broadcast: every persisted write becomes one
///     `SettingsChanged(section, patch, revision, origin)` signal that Quickshell
///     and the Hyprland backend hot-reload from. Because SettingsStore debounces
///     at 400 ms, a slider drag produces exactly one signal.
class DBusNotifier : public QObject
{
    Q_OBJECT

public:
    static constexpr const char *kServiceName   = "org.quasar.Settings";
    static constexpr const char *kObjectPath    = "/org/quasar/Settings";
    static constexpr const char *kInterfaceName = "org.quasar.Settings1";

    explicit DBusNotifier(SettingsStore *store, QObject *parent = nullptr);

    /// Tries to become the primary instance. False means another one is running.
    bool tryOwnService();

    /// Exports the adaptor and starts relaying store signals. Call after
    /// tryOwnService() returned true.
    bool registerObject();

    /// Client side of single instance: ask the running app to raise itself.
    /// Returns false if nobody answered.
    static bool callActivateOnRunning(const QString &deepLink);

    /// Convenience broadcasts used by later phases.
    void notifyThemeApplied(const QString &themeId);
    void requestReload(const QString &target);

signals:
    /// Raised when another launch asked us to come to the front.
    void activationRequested(const QString &deepLink);

public slots:
    /// Invoked by the adaptor (by name) when Activate() arrives.
    void handleActivate(const QString &deepLink);

private:
    SettingsStore *m_store = nullptr;
    SettingsAdaptor *m_adaptor = nullptr;
    bool m_owned = false;
};

} // namespace gf
