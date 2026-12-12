#pragma once

#include <QObject>
#include <QString>
#include <QProcess>

class SessionController : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString userName READ userName CONSTANT)
    Q_PROPERTY(QString hostName READ hostName CONSTANT)
    Q_PROPERTY(QString uptimeStr READ uptimeStr CONSTANT)

public:
    explicit SessionController(QObject *parent = nullptr);

    QString userName() const;
    QString hostName() const;
    QString uptimeStr() const;

    Q_INVOKABLE void powerOff();
    Q_INVOKABLE void reboot();
    Q_INVOKABLE void suspend();
    Q_INVOKABLE void hibernate();
    Q_INVOKABLE void lock();
    Q_INVOKABLE void logout();
    Q_INVOKABLE void cancel();
};
