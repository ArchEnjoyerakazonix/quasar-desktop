#pragma once

#include <QDBusAbstractAdaptor>
#include <QDBusVariant>
#include <QVariantMap>

namespace gf {

class SettingsStore;

/// org.quasar.Settings1 -- the contract Quickshell, Hyprland helpers and
/// scripts talk to. Exported on / org/quasar/Settings by DBusNotifier.
///
/// Introspection (also shipped as packaging/org.quasar.Settings1.xml):
///
///   <interface name="org.quasar.Settings1">
///     <property name="Revision"      type="t" access="read"/>
///     <property name="SchemaVersion" type="u" access="read"/>
///     <method name="GetAll">   <arg type="a{sv}" direction="out"/> </method>
///     <method name="Get">      <arg type="s" direction="in"/>  <arg type="v" direction="out"/> </method>
///     <method name="Set">      <arg type="s" direction="in"/>  <arg type="v" direction="in"/> <arg type="b" direction="out"/> </method>
///     <method name="SetMany">  <arg type="a{sv}" direction="in"/> <arg type="b" direction="out"/> </method>
///     <method name="Reset">    <arg type="s" direction="in"/>  <arg type="b" direction="out"/> </method>
///     <method name="Activate"> <arg type="s" direction="in"/> </method>
///     <method name="Ping">     <arg type="s" direction="out"/> </method>
///     <signal name="SettingsChanged">
///       <arg name="section"  type="s"/>
///       <arg name="patch"    type="a{sv}"/>
///       <arg name="revision" type="t"/>
///       <arg name="origin"   type="s"/>
///     </signal>
///     <signal name="ThemeApplied">    <arg name="themeId" type="s"/> </signal>
///     <signal name="ReloadRequested"> <arg name="target"  type="s"/> </signal>
///   </interface>
class SettingsAdaptor : public QDBusAbstractAdaptor
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.quasar.Settings1")

    Q_PROPERTY(qulonglong Revision READ revision)
    Q_PROPERTY(uint SchemaVersion READ schemaVersion)

public:
    explicit SettingsAdaptor(QObject *parent, SettingsStore *store);

    qulonglong revision() const;
    uint schemaVersion() const;

public slots:
    QVariantMap GetAll() const;
    QDBusVariant Get(const QString &path) const;
    bool Set(const QString &path, const QDBusVariant &value);
    bool SetMany(const QVariantMap &patch);
    bool Reset(const QString &path);

    /// Single-instance entry point: raise the running window and optionally
    /// navigate to a deep link such as
    /// "quasar-settings://desktop/switcher?highlight=style".
    void Activate(const QString &deepLink);

    QString Ping() const;

signals:
    void SettingsChanged(const QString &section, const QVariantMap &patch, qulonglong revision,
                         const QString &origin);
    void ThemeApplied(const QString &themeId);
    void ReloadRequested(const QString &target);

private:
    SettingsStore *m_store = nullptr;
};

} // namespace gf
