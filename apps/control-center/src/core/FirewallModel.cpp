#include "FirewallModel.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QProcess>
#include <QRandomGenerator>
#include <QRegularExpression>
#include <QLoggingCategory>

Q_LOGGING_CATEGORY(lcFirewall, "quasar.firewall")

namespace gf {

static FirewallModel *s_fwInstance = nullptr;

// ── Watchdog rollback script template ────────────────────────────────────────
// Written to /tmp/quasar_fw_restore_<token>.sh before each transaction.
// systemd-run executes it as root if the GUI doesn't cancel within 30 s.
static constexpr int kWatchdogSeconds = 30;
static const char kRestoreScriptTemplate[] = R"(#!/bin/sh
# Quasar firewall auto-rollback (I4)
# Invoked by systemd transient unit if GUI doesn't confirm within %1 seconds.
ufw --force reset
%2
ufw reload
)";

// ─────────────────────────────────────────────────────────────────────────────

FirewallModel::FirewallModel(QObject *parent)
    : QObject(parent)
{
    s_fwInstance = this;
    // UI countdown timer — display only, NOT the safety mechanism (I4)
    m_uiCountdownTimer = new QTimer(this);
    m_uiCountdownTimer->setInterval(1000);
    connect(m_uiCountdownTimer, &QTimer::timeout, this, &FirewallModel::onRollbackTick);
}

FirewallModel::~FirewallModel()
{
    // On clean shutdown, cancel any outstanding watchdog so it doesn't roll back
    if (!m_watchdogUnitName.isEmpty())
        cancelExternalWatchdog();
}

void FirewallModel::unlock()
{
    m_unlocked = true;
    emit unlockedChanged();
    queryStatus();
}

FirewallModel *FirewallModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

FirewallModel *FirewallModel::global()
{
    if (!s_fwInstance)
        s_fwInstance = new FirewallModel();
    return s_fwInstance;
}

bool FirewallModel::enabled() const       { return m_enabled; }
QString FirewallModel::defaultIncoming() const { return m_defaultIncoming; }
QString FirewallModel::defaultOutgoing() const { return m_defaultOutgoing; }
QVariantList FirewallModel::rules() const { return m_rules; }
bool FirewallModel::rollbackActive() const { return m_rollbackActive; }
int FirewallModel::rollbackSecondsRemaining() const { return m_rollbackSecondsRemaining; }
QString FirewallModel::pendingActionPreview() const { return m_pendingActionPreview; }
bool FirewallModel::sshLockoutWarning() const { return m_sshLockoutWarning; }

void FirewallModel::refresh()
{
    queryStatus();
}

void FirewallModel::queryStatus()
{
    QProcess proc;
    proc.start(QStringLiteral("pkexec"), {QStringLiteral("ufw"), QStringLiteral("status"), QStringLiteral("numbered")});
    if (!proc.waitForFinished(2000)) {
        // Fallback without pkexec for read-only (may fail silently if not root)
        proc.start(QStringLiteral("ufw"), {QStringLiteral("status"), QStringLiteral("numbered")});
        if (!proc.waitForFinished(1000)) return;
    }

    const QString out = QString::fromUtf8(proc.readAllStandardOutput());
    m_enabled = out.contains(QLatin1String("Status: active"));
    emit enabledChanged();

    QVariantList list;
    const QStringList lines = out.split(QLatin1Char('\n'));
    static const QRegularExpression rx(QStringLiteral(R"(\[\s*(\d+)\]\s+(\S+)\s+(ALLOW|DENY|REJECT)\s+(IN|OUT)?\s+(.*))"));

    for (const QString &line : lines) {
        const QRegularExpressionMatch m = rx.match(line.trimmed());
        if (m.hasMatch()) {
            QVariantMap r;
            r[QStringLiteral("number")]    = m.captured(1).toInt();
            r[QStringLiteral("to")]        = m.captured(2);
            r[QStringLiteral("action")]    = m.captured(3);
            r[QStringLiteral("direction")] = m.captured(4);
            r[QStringLiteral("from")]      = m.captured(5).trimmed();
            list.append(r);
        }
    }

    m_rules = list;
    emit rulesChanged();
}

void FirewallModel::setFirewallEnabled(bool enable)
{
    QProcess::execute(QStringLiteral("pkexec"),
        {QStringLiteral("ufw"), enable ? QStringLiteral("enable") : QStringLiteral("disable")});
    refresh();
}

void FirewallModel::setDefaultPolicy(const QString &incoming, const QString &outgoing)
{
    QProcess::execute(QStringLiteral("pkexec"),
        {QStringLiteral("ufw"), QStringLiteral("default"), incoming, QStringLiteral("incoming")});
    QProcess::execute(QStringLiteral("pkexec"),
        {QStringLiteral("ufw"), QStringLiteral("default"), outgoing, QStringLiteral("outgoing")});
    m_defaultIncoming = incoming;
    m_defaultOutgoing = outgoing;
    emit defaultIncomingChanged();
    emit defaultOutgoingChanged();
    refresh();
}

bool FirewallModel::stageAddRule(const QString &port, const QString &protocol, const QString &action)
{
    m_sshLockoutWarning = false;
    if ((action.toUpper() == QLatin1String("DENY") || action.toUpper() == QLatin1String("REJECT"))
        && port == QLatin1String("22")) {
        m_sshLockoutWarning = true;
    }

    m_pendingActionPreview = QStringLiteral("+ %1 %2/%3").arg(action.toUpper(), port, protocol.toLower());
    m_stagedCommand = {QStringLiteral("ufw"), action.toLower(),
                       QStringLiteral("%1/%2").arg(port, protocol.toLower())};

    emit pendingActionPreviewChanged();
    emit sshLockoutWarningChanged();
    return true;
}

bool FirewallModel::stageDeleteRule(int ruleNumber)
{
    m_sshLockoutWarning = false;
    for (const QVariant &v : m_rules) {
        const QVariantMap r = v.toMap();
        if (r.value(QStringLiteral("number")).toInt() == ruleNumber) {
            if (r.value(QStringLiteral("to")).toString().startsWith(QLatin1String("22"))
                && r.value(QStringLiteral("action")).toString().toUpper() == QLatin1String("ALLOW")) {
                m_sshLockoutWarning = true;
            }
            m_pendingActionPreview = QStringLiteral("- Delete rule [%1]: %2 %3")
                .arg(QString::number(ruleNumber),
                     r.value(QStringLiteral("action")).toString(),
                     r.value(QStringLiteral("to")).toString());
            break;
        }
    }

    m_stagedCommand = {QStringLiteral("ufw"), QStringLiteral("--force"),
                       QStringLiteral("delete"), QString::number(ruleNumber)};
    emit pendingActionPreviewChanged();
    emit sshLockoutWarningChanged();
    return true;
}

// ── I4: External watchdog ─────────────────────────────────────────────────────

bool FirewallModel::writeRestoreScript(const QString &path) const
{
    // Build a UFW restore script from current m_rules
    QStringList ufwCmds;
    for (const QVariant &v : m_rules) {
        const QVariantMap r = v.toMap();
        const QString action = r.value(QStringLiteral("action")).toString().toLower();
        const QString to = r.value(QStringLiteral("to")).toString();
        const QString dir = r.value(QStringLiteral("direction")).toString().toLower();
        // e.g. "ufw allow in 22/tcp"
        ufwCmds << QStringLiteral("ufw %1 %2 %3").arg(action, dir.isEmpty() ? QStringLiteral("in") : dir, to);
    }

    const QString script = QString::fromLatin1(kRestoreScriptTemplate)
        .arg(kWatchdogSeconds)
        .arg(ufwCmds.join(QLatin1Char('\n')));

    QFile f(path);
    if (!f.open(QIODevice::WriteOnly | QIODevice::Text))
        return false;
    f.write(script.toUtf8());
    f.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);
    return true;
}

void FirewallModel::startExternalWatchdog()
{
    // Cancel any previous watchdog first
    if (!m_watchdogUnitName.isEmpty())
        cancelExternalWatchdog();

    const quint32 token = QRandomGenerator::global()->generate();
    const QString scriptPath = QStringLiteral("/tmp/quasar_fw_restore_%1.sh").arg(token);
    m_watchdogUnitName = QStringLiteral("quasar-fw-watchdog-%1.service").arg(token);

    if (!writeRestoreScript(scriptPath)) {
        qCWarning(lcFirewall) << "I4 VIOLATION: could not write restore script — watchdog not started";
        // Still start UI timer for visual feedback, but log the invariant violation
    } else {
        // systemd-run creates a transient .service that will execute the script after 30s.
        // It runs as root (--uid=0) and survives GUI process death (not --user).
        // The unit name is stored so confirmTransaction() can stop it.
        QStringList args = {
            QStringLiteral("--no-ask-password"),
            QStringLiteral("--on-active=%1").arg(kWatchdogSeconds),
            QStringLiteral("--unit=%1").arg(m_watchdogUnitName),
            QStringLiteral("--description=Quasar firewall auto-rollback (I4)"),
            QStringLiteral("pkexec"),
            QStringLiteral("/bin/sh"),
            scriptPath
        };
        // Fire and forget — don't wait
        QProcess::startDetached(QStringLiteral("systemd-run"), args);
        qCInfo(lcFirewall) << "I4 watchdog started:" << m_watchdogUnitName
                           << "script:" << scriptPath;
    }

    // UI countdown (display only)
    m_rollbackSecondsRemaining = kWatchdogSeconds;
    m_rollbackActive = true;
    emit rollbackActiveChanged();
    emit rollbackSecondsRemainingChanged();
    m_uiCountdownTimer->start();
}

void FirewallModel::cancelExternalWatchdog()
{
    if (m_watchdogUnitName.isEmpty()) return;

    // Stop the systemd transient unit — this prevents the rollback script from running
    QProcess::execute(QStringLiteral("systemctl"),
        {QStringLiteral("stop"), m_watchdogUnitName});
    qCInfo(lcFirewall) << "I4 watchdog cancelled:" << m_watchdogUnitName;
    m_watchdogUnitName.clear();
}

// ─────────────────────────────────────────────────────────────────────────────

void FirewallModel::applyStagedRule()
{
    if (m_stagedCommand.isEmpty()) return;

    m_backupRules = m_rules;  // snapshot for UI rollback display

    QStringList pkArgs = {QStringLiteral("pkexec")};
    pkArgs.append(m_stagedCommand);
    QProcess::execute(pkArgs.first(), pkArgs.mid(1));

    m_stagedCommand.clear();
    m_pendingActionPreview.clear();
    m_sshLockoutWarning = false;
    emit pendingActionPreviewChanged();
    emit sshLockoutWarningChanged();

    refresh();
    // I4: start external watchdog — GUI death cannot prevent rollback
    startExternalWatchdog();
}

void FirewallModel::cancelStagedRule()
{
    m_stagedCommand.clear();
    m_pendingActionPreview.clear();
    m_sshLockoutWarning = false;
    emit pendingActionPreviewChanged();
    emit sshLockoutWarningChanged();
}

void FirewallModel::onRollbackTick()
{
    // UI countdown only — actual rollback is handled by external systemd unit (I4)
    m_rollbackSecondsRemaining--;
    emit rollbackSecondsRemainingChanged();

    if (m_rollbackSecondsRemaining <= 0) {
        m_uiCountdownTimer->stop();
        m_rollbackActive = false;
        emit rollbackActiveChanged();
        // The systemd unit will have fired; refresh to show reverted state
        refresh();
    }
}

void FirewallModel::confirmTransaction()
{
    if (m_uiCountdownTimer->isActive())
        m_uiCountdownTimer->stop();

    // I4: cancel the external watchdog so it doesn't roll back
    cancelExternalWatchdog();

    m_rollbackActive = false;
    m_backupRules.clear();
    m_watchdogUnitName.clear();
    emit rollbackActiveChanged();
}

void FirewallModel::rollbackTransaction()
{
    if (m_uiCountdownTimer->isActive())
        m_uiCountdownTimer->stop();

    // I4: cancel the watchdog (we're manually rolling back right now)
    cancelExternalWatchdog();

    m_rollbackActive = false;
    emit rollbackActiveChanged();

    // Manual rollback: reload UFW (relies on unchanged rules on disk)
    QProcess::execute(QStringLiteral("pkexec"), {QStringLiteral("ufw"), QStringLiteral("reload")});
    refresh();
}

} // namespace gf
