#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

class ProfileModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QString username READ username CONSTANT)
    Q_PROPERTY(QString realName READ realName NOTIFY profileChanged)
    Q_PROPERTY(QString homeDir READ homeDir CONSTANT)
    Q_PROPERTY(QString shell READ shell CONSTANT)
    Q_PROPERTY(QString avatarPath READ avatarPath NOTIFY profileChanged)
    Q_PROPERTY(QString hostName READ hostName CONSTANT)

public:
    explicit ProfileModel(QObject *parent = nullptr);

    static ProfileModel *create(QQmlEngine *, QJSEngine *);
    static ProfileModel *global();

    QString username() const { return m_username; }
    QString realName() const { return m_realName; }
    QString homeDir() const { return m_homeDir; }
    QString shell() const { return m_shell; }
    QString avatarPath() const { return m_avatarPath; }
    QString hostName() const { return m_hostName; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setAvatar(const QString &sourceFilePath);
    Q_INVOKABLE void setRealName(const QString &name);

signals:
    void profileChanged();
    void operationFinished(bool success, const QString &message);

private:
    void loadProfile();

    QString m_username;
    QString m_realName;
    QString m_homeDir;
    QString m_shell;
    QString m_avatarPath;
    QString m_hostName;
};

} // namespace gf
