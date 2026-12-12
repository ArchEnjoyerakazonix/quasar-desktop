#include "ProfileModel.h"

#include <QDir>
#include <QFile>
#include <QHostInfo>
#include <QLoggingCategory>
#include <QProcess>
#include <pwd.h>
#include <unistd.h>

Q_LOGGING_CATEGORY(lcProfile, "quasar.profile")

namespace gf {

static ProfileModel *s_profInstance = nullptr;

ProfileModel::ProfileModel(QObject *parent)
    : QObject(parent)
{
    s_profInstance = this;
    loadProfile();
}

ProfileModel *ProfileModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

ProfileModel *ProfileModel::global()
{
    if (!s_profInstance)
        s_profInstance = new ProfileModel();
    return s_profInstance;
}

void ProfileModel::loadProfile()
{
    uid_t uid = getuid();
    struct passwd *pw = getpwuid(uid);
    if (pw) {
        m_username = QString::fromUtf8(pw->pw_name);
        m_realName = QString::fromUtf8(pw->pw_gecos).split(QLatin1Char(',')).first();
        m_homeDir = QString::fromUtf8(pw->pw_dir);
        m_shell = QString::fromUtf8(pw->pw_shell);
    } else {
        m_username = QString::fromLocal8Bit(qgetenv("USER"));
        m_realName = m_username;
        m_homeDir = QDir::homePath();
        m_shell = QStringLiteral("/bin/bash");
    }

    m_hostName = QHostInfo::localHostName();

    const QString facePath = m_homeDir + QStringLiteral("/.face");
    const QString faceIconPath = m_homeDir + QStringLiteral("/.face.icon");
    if (QFile::exists(facePath)) {
        m_avatarPath = facePath;
    } else if (QFile::exists(faceIconPath)) {
        m_avatarPath = faceIconPath;
    } else {
        m_avatarPath.clear();
    }

    emit profileChanged();
}

void ProfileModel::refresh()
{
    loadProfile();
}

void ProfileModel::setAvatar(const QString &sourceFilePath)
{
    QString cleanPath = sourceFilePath;
    if (cleanPath.startsWith(QLatin1String("file://"))) {
        cleanPath = cleanPath.mid(7);
    }

    const QString dest1 = m_homeDir + QStringLiteral("/.face");
    const QString dest2 = m_homeDir + QStringLiteral("/.face.icon");

    QFile::remove(dest1);
    QFile::remove(dest2);

    bool ok = QFile::copy(cleanPath, dest1);
    if (ok) {
        QFile::copy(cleanPath, dest2);
        m_avatarPath = dest1;
        emit profileChanged();
        emit operationFinished(true, QStringLiteral("Avatar updated successfully"));
    } else {
        emit operationFinished(false, QStringLiteral("Failed to set avatar"));
    }
}

void ProfileModel::setRealName(const QString &name)
{
    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc, name](int exitCode, QProcess::ExitStatus) {
        const bool ok = (exitCode == 0);
        if (ok) {
            m_realName = name;
            emit profileChanged();
        }
        emit operationFinished(ok, ok ? QStringLiteral("Display name updated") : QStringLiteral("Failed to update display name"));
        proc->deleteLater();
    });
    proc->start(QStringLiteral("chfn"), {QStringLiteral("-f"), name, m_username});
}

} // namespace gf
