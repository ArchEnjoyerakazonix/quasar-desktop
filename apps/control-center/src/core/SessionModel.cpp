#include "SessionModel.h"

#include <QFile>
#include <QLoggingCategory>
#include <QProcess>
#include <QStandardPaths>
#include <QTextStream>

Q_LOGGING_CATEGORY(lcSession, "quasar.session")

namespace gf {

static SessionModel *s_sessInstance = nullptr;

SessionModel::SessionModel(QObject *parent)
    : QObject(parent)
{
    s_sessInstance = this;
    querySession();
    queryAutologin();
}

SessionModel *SessionModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

SessionModel *SessionModel::global()
{
    if (!s_sessInstance)
        s_sessInstance = new SessionModel();
    return s_sessInstance;
}

void SessionModel::querySession()
{
    QProcess proc;
    proc.start(QStringLiteral("loginctl"), {QStringLiteral("show-session"), QStringLiteral("self"), QStringLiteral("-p"), QStringLiteral("Type"), QStringLiteral("-p"), QStringLiteral("Desktop")});
    if (proc.waitForFinished(800)) {
        const QString out = QString::fromUtf8(proc.readAllStandardOutput());
        const QStringList lines = out.split(QLatin1Char('\n'));
        for (const QString &l : lines) {
            if (l.startsWith(QLatin1String("Type=")))
                m_sessionType = l.mid(5).trimmed();
            else if (l.startsWith(QLatin1String("Desktop=")))
                m_currentSession = l.mid(8).trimmed();
        }
    }
}

void SessionModel::queryAutologin()
{
    QFile f(QStringLiteral("/etc/sddm.conf.d/autologin.conf"));
    if (f.exists() && f.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QTextStream in(&f);
        while (!in.atEnd()) {
            const QString line = in.readLine().trimmed();
            if (line.startsWith(QLatin1String("User="))) {
                m_autologinUser = line.mid(5).trimmed();
                m_autologinEnabled = !m_autologinUser.isEmpty();
            }
        }
    } else {
        m_autologinEnabled = false;
        m_autologinUser.clear();
    }
    emit autologinChanged();
}

void SessionModel::refresh()
{
    querySession();
    queryAutologin();
}

void SessionModel::setAutologin(bool enabled, const QString &user)
{
    const QString targetUser = enabled ? user : QString();
    if (enabled && targetUser.isEmpty()) {
        emit operationFinished(false, tr("No user to enable auto-login for"));
        return;
    }

    // The session written into the SDDM config is the one actually in use, not
    // a build-time guess.
    QString session = m_currentSession.isEmpty() ? QStringLiteral("hyprland") : m_currentSession;

    const QString script = QStringLiteral(
        "#!/bin/sh\n"
        "set -e\n"
        "mkdir -p /etc/sddm.conf.d\n"
        "if [ -z \"%1\" ]; then\n"
        "    rm -f /etc/sddm.conf.d/autologin.conf\n"
        "else\n"
        "    cat << 'CONF' > /etc/sddm.conf.d/autologin.conf\n"
        "[Autologin]\n"
        "User=%1\n"
        "Session=%2\n"
        "CONF\n"
        "fi\n"
    ).arg(targetUser, session);

    // XDG_RUNTIME_DIR is private to this user (0700); /tmp is not, and a script
    // handed to pkexec from a world-writable directory can be swapped between
    // the write and the elevated run.
    QString runtimeDir = QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation);
    if (runtimeDir.isEmpty()) {
        emit operationFinished(false, tr("No private runtime directory available"));
        return;
    }

    const QString scriptPath = runtimeDir + QStringLiteral("/quasar-sddm-autologin.sh");
    {
        QFile f(scriptPath);
        if (!f.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
            emit operationFinished(false, tr("Failed to prepare the helper script"));
            return;
        }
        f.write(script.toUtf8());
        f.close();
        f.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);
    }

    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc, scriptPath](int exitCode, QProcess::ExitStatus) {
        QFile::remove(scriptPath);
        const bool ok = (exitCode == 0);
        emit operationFinished(ok, ok ? tr("Auto-login updated")
                                      : tr("Auto-login was not changed (authorisation denied or SDDM missing)"));
        queryAutologin();
        proc->deleteLater();
    });
    proc->start(QStringLiteral("pkexec"), {QStringLiteral("/bin/sh"), scriptPath});
}

} // namespace gf
