#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

class SessionModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QString currentSession READ currentSession CONSTANT)
    Q_PROPERTY(QString sessionType READ sessionType CONSTANT)
    Q_PROPERTY(bool autologinEnabled READ autologinEnabled NOTIFY autologinChanged)
    Q_PROPERTY(QString autologinUser READ autologinUser NOTIFY autologinChanged)
    Q_PROPERTY(QString displayManager READ displayManager CONSTANT)

public:
    explicit SessionModel(QObject *parent = nullptr);

    static SessionModel *create(QQmlEngine *, QJSEngine *);
    static SessionModel *global();

    QString currentSession() const { return m_currentSession; }
    QString sessionType() const { return m_sessionType; }
    bool autologinEnabled() const { return m_autologinEnabled; }
    QString autologinUser() const { return m_autologinUser; }
    QString displayManager() const { return m_displayManager; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setAutologin(bool enabled, const QString &user);

signals:
    void autologinChanged();
    void operationFinished(bool success, const QString &message);

private:
    void querySession();
    void queryAutologin();

    QString m_currentSession = QStringLiteral("Hyprland");
    QString m_sessionType = QStringLiteral("Wayland");
    bool m_autologinEnabled = false;
    QString m_autologinUser;
    QString m_displayManager = QStringLiteral("SDDM");
};

} // namespace gf
