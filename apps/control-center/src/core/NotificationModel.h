#pragma once

#include <QObject>
#include <QProcess>
#include <QtQml/qqml.h>
#include "SettingsStore.h"

namespace gf {

class NotificationModel : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool dnd READ dnd WRITE setDnd NOTIFY dndChanged)
    Q_PROPERTY(bool banners READ banners WRITE setBanners NOTIFY bannersChanged)
    Q_PROPERTY(bool showOnLockScreen READ showOnLockScreen WRITE setShowOnLockScreen NOTIFY showOnLockScreenChanged)
    Q_PROPERTY(bool playAlertSound READ playAlertSound WRITE setPlayAlertSound NOTIFY playAlertSoundChanged)
    Q_PROPERTY(bool suppressFullscreen READ suppressFullscreen WRITE setSuppressFullscreen NOTIFY suppressFullscreenChanged)
    Q_PROPERTY(int durationIndex READ durationIndex WRITE setDurationIndex NOTIFY durationIndexChanged)

    Q_PROPERTY(bool appQuasar READ appQuasar WRITE setAppQuasar NOTIFY appPermissionsChanged)
    Q_PROPERTY(bool appBrowser READ appBrowser WRITE setAppBrowser NOTIFY appPermissionsChanged)
    Q_PROPERTY(bool appTerminal READ appTerminal WRITE setAppTerminal NOTIFY appPermissionsChanged)
    Q_PROPERTY(bool appMessaging READ appMessaging WRITE setAppMessaging NOTIFY appPermissionsChanged)

public:
    explicit NotificationModel(QObject *parent = nullptr);

    bool dnd() const { return m_dnd; }
    Q_INVOKABLE void setDnd(bool enabled);

    bool banners() const { return m_banners; }
    Q_INVOKABLE void setBanners(bool enabled);

    bool showOnLockScreen() const { return m_showOnLockScreen; }
    Q_INVOKABLE void setShowOnLockScreen(bool enabled);

    bool playAlertSound() const { return m_playAlertSound; }
    Q_INVOKABLE void setPlayAlertSound(bool enabled);

    bool suppressFullscreen() const { return m_suppressFullscreen; }
    Q_INVOKABLE void setSuppressFullscreen(bool enabled);

    int durationIndex() const { return m_durationIndex; }
    Q_INVOKABLE void setDurationIndex(int index);

    bool appQuasar() const { return m_appQuasar; }
    Q_INVOKABLE void setAppQuasar(bool enabled);

    bool appBrowser() const { return m_appBrowser; }
    Q_INVOKABLE void setAppBrowser(bool enabled);

    bool appTerminal() const { return m_appTerminal; }
    Q_INVOKABLE void setAppTerminal(bool enabled);

    bool appMessaging() const { return m_appMessaging; }
    Q_INVOKABLE void setAppMessaging(bool enabled);

    Q_INVOKABLE bool sendTestNotification();

signals:
    void dndChanged();
    void bannersChanged();
    void showOnLockScreenChanged();
    void playAlertSoundChanged();
    void suppressFullscreenChanged();
    void durationIndexChanged();
    void appPermissionsChanged();

private:
    void syncToStore();

    bool m_dnd = false;
    bool m_banners = true;
    bool m_showOnLockScreen = true;
    bool m_playAlertSound = true;
    bool m_suppressFullscreen = true;
    int m_durationIndex = 0;

    bool m_appQuasar = true;
    bool m_appBrowser = true;
    bool m_appTerminal = true;
    bool m_appMessaging = true;
};

} // namespace gf
