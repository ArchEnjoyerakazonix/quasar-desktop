#pragma once

#include <QObject>
#include <QProcess>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>
#include <QtConcurrent/QtConcurrent>

namespace gf {

class UserModel : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QString currentUsername READ currentUsername CONSTANT)
    Q_PROPERTY(QVariantList users READ users NOTIFY usersChanged)
    Q_PROPERTY(int selectedIndex READ selectedIndex WRITE setSelectedIndex NOTIFY selectedIndexChanged)
    Q_PROPERTY(QVariantMap selectedUser READ selectedUser NOTIFY selectedUserChanged)
    Q_PROPERTY(bool hasFingerprintDaemon READ hasFingerprintDaemon NOTIFY fingerprintChanged)
    Q_PROPERTY(bool isProcessing READ isProcessing NOTIFY processingChanged)

public:
    explicit UserModel(QObject *parent = nullptr);
    ~UserModel() override = default;

    QString currentUsername() const { return m_currentUsername; }
    QVariantList users() const { return m_users; }
    int selectedIndex() const { return m_selectedIndex; }
    void setSelectedIndex(int idx);

    QVariantMap selectedUser() const;
    bool hasFingerprintDaemon() const { return m_hasFingerprintDaemon; }
    bool isProcessing() const { return m_isProcessing; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setRealName(const QString &username, const QString &realName);
    Q_INVOKABLE void setAccountType(const QString &username, bool isAdministrator);
    Q_INVOKABLE void changePassword(const QString &username, const QString &currentPassword, const QString &newPassword);
    Q_INVOKABLE void addNewUser(const QString &username, const QString &realName, const QString &password, bool isAdministrator);
    Q_INVOKABLE void deleteUser(const QString &username, bool deleteHome);
    Q_INVOKABLE void enrollFingerprint(const QString &username);

signals:
    void usersChanged();
    void selectedIndexChanged();
    void selectedUserChanged();
    void fingerprintChanged();
    void processingChanged();
    void operationFinished(const QString &message, bool success);

private:
    void scanUsers();
    void checkFingerprintSupport();

    QString m_currentUsername;
    QVariantList m_users;
    int m_selectedIndex = 0;
    bool m_hasFingerprintDaemon = false;
    bool m_isProcessing = false;
};

} // namespace gf
