#include "UserModel.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QTextStream>
#include <QDebug>
#include <unistd.h>
#include <pwd.h>

namespace gf {

UserModel::UserModel(QObject *parent)
    : QObject(parent)
{
    m_currentUsername = QString::fromLocal8Bit(qgetenv("USER"));
    if (m_currentUsername.isEmpty()) {
        m_currentUsername = QString::fromLocal8Bit(getlogin());
    }
    if (m_currentUsername.isEmpty()) {
        if (const auto *pw = getpwuid(getuid()))
            m_currentUsername = QString::fromLocal8Bit(pw->pw_name);
    }

    refresh();
}

QVariantMap UserModel::selectedUser() const
{
    if (m_selectedIndex >= 0 && m_selectedIndex < m_users.size()) {
        return m_users.at(m_selectedIndex).toMap();
    }
    if (!m_users.isEmpty()) {
        return m_users.first().toMap();
    }
    return QVariantMap();
}

void UserModel::setSelectedIndex(int idx)
{
    if (m_selectedIndex != idx && idx >= 0 && idx < m_users.size()) {
        m_selectedIndex = idx;
        emit selectedIndexChanged();
        emit selectedUserChanged();
    }
}

void UserModel::refresh()
{
    scanUsers();
    checkFingerprintSupport();
}

void UserModel::checkFingerprintSupport()
{
    QProcess proc;
    proc.start(QStringLiteral("which"), { QStringLiteral("fprintd-enroll") });
    proc.waitForFinished(1500);
    bool available = (proc.exitCode() == 0);
    if (m_hasFingerprintDaemon != available) {
        m_hasFingerprintDaemon = available;
        emit fingerprintChanged();
    }
}

void UserModel::scanUsers()
{
    QtConcurrent::run([this]() {
        QProcess proc;
        proc.start(QStringLiteral("getent"), { QStringLiteral("passwd") });
        proc.waitForFinished(3000);
        QString out = QString::fromUtf8(proc.readAllStandardOutput());
        QStringList lines = out.split('\n', Qt::SkipEmptyParts);

        QVariantList list;

        for (const QString &line : lines) {
            QStringList fields = line.split(':');
            if (fields.size() < 7) continue;

            QString name = fields[0];
            int uid = fields[2].toInt();
            QString gecos = fields[4];
            QString home = fields[5];
            QString shell = fields[6];

            // Local user accounts: UID between 1000 and 60000, or the current user
            if ((uid >= 1000 && uid < 60000) || name == m_currentUsername) {
                // Check if admin (wheel or sudo group)
                QProcess grpProc;
                grpProc.start(QStringLiteral("id"), { QStringLiteral("-Gn"), name });
                grpProc.waitForFinished(1500);
                QString grpOut = QString::fromUtf8(grpProc.readAllStandardOutput());
                bool isAdmin = grpOut.contains(QStringLiteral("wheel")) || grpOut.contains(QStringLiteral("sudo"));

                // Real display name
                QString realName = gecos.section(',', 0, 0).trimmed();
                if (realName.isEmpty()) {
                    realName = name.at(0).toUpper() + name.mid(1);
                }

                // Avatar path
                QString avatar = QStringLiteral("");
                if (QFile::exists(home + QStringLiteral("/.face"))) {
                    avatar = home + QStringLiteral("/.face");
                } else if (QFile::exists(home + QStringLiteral("/.face.icon"))) {
                    avatar = home + QStringLiteral("/.face.icon");
                }

                // Check fingerprint enrollment
                bool hasFp = false;
                if (m_hasFingerprintDaemon) {
                    QProcess fpProc;
                    fpProc.start(QStringLiteral("fprintd-list"), { name });
                    fpProc.waitForFinished(1500);
                    QString fpOut = QString::fromUtf8(fpProc.readAllStandardOutput());
                    hasFp = fpOut.contains(QStringLiteral("found"));
                }

                QVariantMap userMap;
                userMap[QStringLiteral("username")] = name;
                userMap[QStringLiteral("realName")] = realName;
                userMap[QStringLiteral("uid")] = uid;
                userMap[QStringLiteral("home")] = home;
                userMap[QStringLiteral("shell")] = shell;
                userMap[QStringLiteral("isAdministrator")] = isAdmin;
                userMap[QStringLiteral("accountType")] = isAdmin ? QStringLiteral("Administrator") : QStringLiteral("Standard");
                userMap[QStringLiteral("isCurrent")] = (name == m_currentUsername);
                userMap[QStringLiteral("avatar")] = avatar;
                userMap[QStringLiteral("initial")] = name.at(0).toUpper();
                userMap[QStringLiteral("hasFingerprint")] = hasFp;
                userMap[QStringLiteral("email")] = name + QStringLiteral("@local");

                // Put current user first
                if (name == m_currentUsername) {
                    list.prepend(userMap);
                } else {
                    list.append(userMap);
                }
            }
        }

        QMetaObject::invokeMethod(this, [this, list]() {
            m_users = list;
            emit usersChanged();
            emit selectedUserChanged();
        });
    });
}

void UserModel::setRealName(const QString &username, const QString &realName)
{
    if (username.isEmpty()) return;
    m_isProcessing = true;
    emit processingChanged();

    QtConcurrent::run([this, username, realName]() {
        QProcess::execute(QStringLiteral("pkexec"), { QStringLiteral("usermod"), QStringLiteral("-c"), realName, username });
        QMetaObject::invokeMethod(this, [this, realName]() {
            m_isProcessing = false;
            emit processingChanged();
            refresh();
            emit operationFinished(QStringLiteral("Display name updated to %1").arg(realName), true);
        });
    });
}

void UserModel::setAccountType(const QString &username, bool isAdministrator)
{
    if (username.isEmpty()) return;
    m_isProcessing = true;
    emit processingChanged();

    QtConcurrent::run([this, username, isAdministrator]() {
        if (isAdministrator) {
            QProcess::execute(QStringLiteral("pkexec"), { QStringLiteral("usermod"), QStringLiteral("-aG"), QStringLiteral("wheel"), username });
        } else {
            QProcess::execute(QStringLiteral("pkexec"), { QStringLiteral("gpasswd"), QStringLiteral("-d"), username, QStringLiteral("wheel") });
        }

        QMetaObject::invokeMethod(this, [this, username, isAdministrator]() {
            m_isProcessing = false;
            emit processingChanged();
            refresh();
            emit operationFinished(QStringLiteral("%1 account type set to %2").arg(username).arg(isAdministrator ? QStringLiteral("Administrator") : QStringLiteral("Standard")), true);
        });
    });
}

void UserModel::changePassword(const QString &username, const QString &currentPassword, const QString &newPassword)
{
    if (username.isEmpty() || newPassword.isEmpty()) return;
    m_isProcessing = true;
    emit processingChanged();

    QtConcurrent::run([this, username, currentPassword, newPassword]() {
        // If changing current user's password, verify current password first
        if (username == m_currentUsername && !currentPassword.isEmpty()) {
            QProcess authProc;
            authProc.start(QStringLiteral("su"), { QStringLiteral("-c"), QStringLiteral("true"), username });
            authProc.write(currentPassword.toUtf8() + "\n");
            authProc.closeWriteChannel();
            authProc.waitForFinished(3000);
            if (authProc.exitCode() != 0) {
                QMetaObject::invokeMethod(this, [this]() {
                    m_isProcessing = false;
                    emit processingChanged();
                    emit operationFinished(QStringLiteral("Current password is incorrect!"), false);
                });
                return;
            }
        }

        QProcess proc;
        proc.start(QStringLiteral("pkexec"), { QStringLiteral("chpasswd") });
        proc.write(QStringLiteral("%1:%2\n").arg(username, newPassword).toUtf8());
        proc.closeWriteChannel();
        proc.waitForFinished(4000);
        bool ok = (proc.exitCode() == 0);

        QMetaObject::invokeMethod(this, [this, username, ok]() {
            m_isProcessing = false;
            emit processingChanged();
            emit operationFinished(ok ? QStringLiteral("Password changed successfully for %1").arg(username) : QStringLiteral("Failed to change password"), ok);
        });
    });
}

void UserModel::addNewUser(const QString &username, const QString &realName, const QString &password, bool isAdministrator)
{
    if (username.isEmpty()) return;
    m_isProcessing = true;
    emit processingChanged();

    QtConcurrent::run([this, username, realName, password, isAdministrator]() {
        // 1. useradd
        QStringList args = { QStringLiteral("useradd"), QStringLiteral("-m"), QStringLiteral("-s"), QStringLiteral("/bin/bash") };
        if (!realName.isEmpty()) {
            args.append({ QStringLiteral("-c"), realName });
        }
        if (isAdministrator) {
            args.append({ QStringLiteral("-G"), QStringLiteral("wheel") });
        }
        args.append(username);
        QProcess::execute(QStringLiteral("pkexec"), args);

        // 2. Set password if provided
        if (!password.isEmpty()) {
            QProcess proc;
            proc.start(QStringLiteral("pkexec"), { QStringLiteral("chpasswd") });
            proc.write(QStringLiteral("%1:%2\n").arg(username, password).toUtf8());
            proc.closeWriteChannel();
            proc.waitForFinished(4000);
        }

        QMetaObject::invokeMethod(this, [this, username]() {
            m_isProcessing = false;
            emit processingChanged();
            refresh();
            emit operationFinished(QStringLiteral("User %1 created!").arg(username), true);
        });
    });
}

void UserModel::deleteUser(const QString &username, bool deleteHome)
{
    if (username.isEmpty() || username == m_currentUsername) return;
    m_isProcessing = true;
    emit processingChanged();

    QtConcurrent::run([this, username, deleteHome]() {
        QStringList args = { QStringLiteral("userdel") };
        if (deleteHome) args.append(QStringLiteral("-r"));
        args.append(username);
        QProcess::execute(QStringLiteral("pkexec"), args);

        QMetaObject::invokeMethod(this, [this, username]() {
            m_isProcessing = false;
            m_selectedIndex = 0;
            emit processingChanged();
            refresh();
            emit operationFinished(QStringLiteral("User %1 deleted").arg(username), true);
        });
    });
}

void UserModel::enrollFingerprint(const QString &username)
{
    if (username.isEmpty()) return;
    // Launch interactive enrollment terminal
    QString cmd = QStringLiteral("fprintd-enroll %1").arg(username);
    QProcess::startDetached(QStringLiteral("alacritty"), { QStringLiteral("-e"), QStringLiteral("bash"), QStringLiteral("-c"), QStringLiteral("echo 'Enrolling fingerprint for %1... Touch sensor repeatedly:'; fprintd-enroll %1; echo 'Done! Press Enter to close.'; read").arg(username) });
}

} // namespace gf
