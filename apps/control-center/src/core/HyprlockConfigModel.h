#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QString>

namespace gf {

class SettingsStore;

/**
 * HyprlockConfigModel owns the lock screen.
 *
 * Settings live in the top-level `lockscreen` object of settings.json, which is
 * exactly what the Quickshell lock surface reads, so a change here reaches the
 * running lock without a second copy of the state anywhere.
 *
 * Two engines are supported:
 *  - "quickshell": the shell's own lock surface, driven over its `lock` IPC;
 *  - "hyprlock":   the native locker, for which this model generates
 *                  ~/.config/hypr/hyprlock.conf.
 * Either way ~/.config/hypr/hypridle.conf gets a matching lock command.
 */
class HyprlockConfigModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(QString engine READ engine WRITE setEngine NOTIFY engineChanged)

    // Backdrop
    Q_PROPERTY(QString wallpaperType READ wallpaperType WRITE setWallpaperType NOTIFY wallpaperChanged)
    Q_PROPERTY(QString wallpaperPath READ wallpaperPath WRITE setWallpaperPath NOTIFY wallpaperChanged)
    Q_PROPERTY(QString effectiveWallpaperPath READ effectiveWallpaperPath NOTIFY wallpaperChanged)
    Q_PROPERTY(int wallpaperBlur READ wallpaperBlur WRITE setWallpaperBlur NOTIFY wallpaperChanged)
    Q_PROPERTY(int wallpaperDim READ wallpaperDim WRITE setWallpaperDim NOTIFY wallpaperChanged)

    // Clock and typography
    Q_PROPERTY(QString clockStyle READ clockStyle WRITE setClockStyle NOTIFY clockChanged)
    Q_PROPERTY(QString clockFormat READ clockFormat WRITE setClockFormat NOTIFY clockChanged)
    Q_PROPERTY(int clockFontSize READ clockFontSize WRITE setClockFontSize NOTIFY clockChanged)
    Q_PROPERTY(bool showClock READ showClock WRITE setShowClock NOTIFY clockChanged)
    Q_PROPERTY(bool showDate READ showDate WRITE setShowDate NOTIFY clockChanged)
    Q_PROPERTY(QString dateFormat READ dateFormat WRITE setDateFormat NOTIFY clockChanged)

    // Greeting and identity
    Q_PROPERTY(bool showGreeting READ showGreeting WRITE setShowGreeting NOTIFY identityChanged)
    Q_PROPERTY(QString greetingText READ greetingText WRITE setGreetingText NOTIFY identityChanged)
    Q_PROPERTY(QString userDisplayName READ userDisplayName WRITE setUserDisplayName NOTIFY identityChanged)
    Q_PROPERTY(QString resolvedUserName READ resolvedUserName NOTIFY identityChanged)
    Q_PROPERTY(QString userAvatarPath READ userAvatarPath WRITE setUserAvatarPath NOTIFY identityChanged)
    Q_PROPERTY(QString avatarShape READ avatarShape WRITE setAvatarShape NOTIFY identityChanged)

    // Widgets
    Q_PROPERTY(bool showCapsLockWarning READ showCapsLockWarning WRITE setShowCapsLockWarning NOTIFY widgetsChanged)
    Q_PROPERTY(bool showMedia READ showMedia WRITE setShowMedia NOTIFY widgetsChanged)
    Q_PROPERTY(bool showStatusPills READ showStatusPills WRITE setShowStatusPills NOTIFY widgetsChanged)
    Q_PROPERTY(bool showPowerButtons READ showPowerButtons WRITE setShowPowerButtons NOTIFY widgetsChanged)
    Q_PROPERTY(bool glassAcrylic READ glassAcrylic WRITE setGlassAcrylic NOTIFY widgetsChanged)

    // Idle
    Q_PROPERTY(int idleLockMinutes READ idleLockMinutes WRITE setIdleLockMinutes NOTIFY idleChanged)

    // Capabilities: what this machine can actually do (I12)
    Q_PROPERTY(bool isHyprlockInstalled READ isHyprlockInstalled CONSTANT)
    Q_PROPERTY(bool isHypridleInstalled READ isHypridleInstalled CONSTANT)
    Q_PROPERTY(bool isQuickshellLockAvailable READ isQuickshellLockAvailable NOTIFY capabilitiesChanged)
    Q_PROPERTY(QString shellConfigName READ shellConfigName NOTIFY capabilitiesChanged)

public:
    explicit HyprlockConfigModel(QObject *parent = nullptr);

    static HyprlockConfigModel *create(QQmlEngine *, QJSEngine *);
    static HyprlockConfigModel *global();

    bool enabled() const;
    void setEnabled(bool on);

    QString engine() const;
    void setEngine(const QString &engine);

    QString wallpaperType() const;
    void setWallpaperType(const QString &type);

    QString wallpaperPath() const;
    void setWallpaperPath(const QString &path);

    /// The file the lock will actually show: the explicit choice, or the
    /// current desktop wallpaper when none was made.
    QString effectiveWallpaperPath() const;

    int wallpaperBlur() const;
    void setWallpaperBlur(int radius);

    int wallpaperDim() const;
    void setWallpaperDim(int percent);

    QString clockStyle() const;
    void setClockStyle(const QString &style);

    QString clockFormat() const;
    void setClockFormat(const QString &format);

    int clockFontSize() const;
    void setClockFontSize(int size);

    bool showClock() const;
    void setShowClock(bool show);

    bool showDate() const;
    void setShowDate(bool show);

    QString dateFormat() const;
    void setDateFormat(const QString &format);

    bool showGreeting() const;
    void setShowGreeting(bool show);

    QString greetingText() const;
    void setGreetingText(const QString &text);

    QString userDisplayName() const;
    void setUserDisplayName(const QString &name);

    /// The name the lock shows: the override, or the account's own name.
    QString resolvedUserName() const;

    QString userAvatarPath() const;
    void setUserAvatarPath(const QString &path);

    QString avatarShape() const;
    void setAvatarShape(const QString &shape);

    bool showCapsLockWarning() const;
    void setShowCapsLockWarning(bool show);

    bool showMedia() const;
    void setShowMedia(bool show);

    bool showStatusPills() const;
    void setShowStatusPills(bool show);

    bool showPowerButtons() const;
    void setShowPowerButtons(bool show);

    bool glassAcrylic() const;
    void setGlassAcrylic(bool on);

    int idleLockMinutes() const;
    void setIdleLockMinutes(int minutes);

    bool isHyprlockInstalled() const;
    bool isHypridleInstalled() const;

    /// True when a running Quickshell instance exposes the `lock` IPC target.
    bool isQuickshellLockAvailable() const;

    /// Name of the Quickshell config that is running (`qs -c <name>`).
    QString shellConfigName() const;

    /// The greeting with {user} substituted, as the lock surface renders it.
    Q_INVOKABLE QString greetingPreview() const;

    Q_INVOKABLE void generateConfigs();
    Q_INVOKABLE QString renderHyprlockConfig() const;
    Q_INVOKABLE QString renderHypridleConfig() const;
    /// Rewrites hypridle.conf and restarts the daemon. Used by the Power
    /// page, which owns the blanking and suspend listeners.
    static void regenerateIdleConfig();
    Q_INVOKABLE bool testLock();
    Q_INVOKABLE void useCurrentDesktopWallpaper();
    Q_INVOKABLE void refreshCapabilities();
    Q_INVOKABLE void resetToDefaults();

signals:
    void enabledChanged();
    void engineChanged();
    void wallpaperChanged();
    void clockChanged();
    void identityChanged();
    void widgetsChanged();
    void idleChanged();
    void capabilitiesChanged();
    void configsGenerated(const QString &hyprlockPath, const QString &hypridlePath);
    void error(const QString &message);

private:
    void reloadFromStore();
    void detectShellLock();
    void syncGeneratedConfigs();

    SettingsStore *m_store = nullptr;
    bool m_inInternalUpdate = false;
    bool m_quickshellLockAvailable = false;
    QString m_shellConfigName;
};

} // namespace gf
