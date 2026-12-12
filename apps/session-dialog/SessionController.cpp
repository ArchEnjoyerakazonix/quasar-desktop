#include "SessionController.h"
#include <QCoreApplication>
#include <QHostInfo>
#include <QDBusInterface>
#include <QDBusReply>
#include <unistd.h>
#include <sys/sysinfo.h>

SessionController::SessionController(QObject *parent)
    : QObject(parent)
{
}

QString SessionController::userName() const {
    const char *user = getenv("USER");
    return user ? QString::fromUtf8(user) : QStringLiteral("user");
}

QString SessionController::hostName() const {
    return QHostInfo::localHostName();
}

QString SessionController::uptimeStr() const {
    struct sysinfo s_info;
    if (sysinfo(&s_info) == 0) {
        long uptime = s_info.uptime;
        long hours = uptime / 3600;
        long minutes = (uptime % 3600) / 60;
        if (hours > 0)
            return QStringLiteral("Uptime: %1h %2m").arg(hours).arg(minutes);
        return QStringLiteral("Uptime: %1m").arg(minutes);
    }
    return QStringLiteral("Uptime: Active");
}

void SessionController::powerOff() {
    QDBusInterface logind("org.freedesktop.login1", "/org/freedesktop/login1",
                          "org.freedesktop.login1.Manager", QDBusConnection::systemBus());
    if (logind.isValid()) {
        logind.call("PowerOff", true);
    } else {
        QProcess::startDetached("systemctl", {"poweroff"});
    }
    QCoreApplication::quit();
}

void SessionController::reboot() {
    QDBusInterface logind("org.freedesktop.login1", "/org/freedesktop/login1",
                          "org.freedesktop.login1.Manager", QDBusConnection::systemBus());
    if (logind.isValid()) {
        logind.call("Reboot", true);
    } else {
        QProcess::startDetached("systemctl", {"reboot"});
    }
    QCoreApplication::quit();
}

void SessionController::suspend() {
    QDBusInterface logind("org.freedesktop.login1", "/org/freedesktop/login1",
                          "org.freedesktop.login1.Manager", QDBusConnection::systemBus());
    if (logind.isValid()) {
        logind.call("Suspend", true);
    } else {
        QProcess::startDetached("systemctl", {"suspend"});
    }
    QCoreApplication::quit();
}

void SessionController::hibernate() {
    QDBusInterface logind("org.freedesktop.login1", "/org/freedesktop/login1",
                          "org.freedesktop.login1.Manager", QDBusConnection::systemBus());
    if (logind.isValid()) {
        logind.call("Hibernate", true);
    } else {
        QProcess::startDetached("systemctl", {"hibernate"});
    }
    QCoreApplication::quit();
}

// Small helper: the shell answers in milliseconds, but a hung call must not
// leave the dialog sitting on screen forever.
static bool runOk(const QString &prog, const QStringList &args, int ms = 1500) {
    QProcess p;
    p.start(prog, args);
    if (!p.waitForFinished(ms)) {
        p.kill();
        p.waitForFinished(200);
        return false;
    }
    return p.exitStatus() == QProcess::NormalExit && p.exitCode() == 0;
}

void SessionController::lock() {
    // The lock screen belongs to the shell -- a Quickshell WlSessionLock
    // surface driven by LockscreenService -- so ask it over IPC. Calling
    // hyprlock here bypassed the user's own lock screen entirely.
    const QStringList call{"ipc", "call", "lock", "lock"};
    if (!runOk("qs", QStringList{"-c", "quasar"} + call) && !runOk("qs", call)) {
        // No shell running (a bare session, or it crashed): something still has
        // to lock the screen.
        QProcess::startDetached("hyprlock", {});
    }
    QCoreApplication::quit();
}

void SessionController::logout() {
    // This Hyprland is the Lua-config fork: `hyprctl dispatch exit` answers
    // "expected a dispatcher" and logs nobody out. The compositor's own bundled
    // example config spells it hl.dsp.exit().
    QProcess::startDetached("hyprctl", {"dispatch", "hl.dsp.exit()"});
    QCoreApplication::quit();
}

void SessionController::cancel() {
    QCoreApplication::quit();
}
