#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QVariantList>
#include <QVariantMap>
#include <QTimer>   // still used for UI countdown display only
#include <QProcess>

namespace gf {

/**
 * FirewallModel — Transactional UFW Firewall Manager singleton.
 *
 * I4 compliance: Rollback is enforced by an external systemd transient timer
 * unit (quasar-fw-watchdog@<token>.timer) that survives GUI process death.
 * The in-process QTimer is UI-only (countdown display); the actual rollback
 * is triggered by the external unit even if the GUI crashes.
 *
 * I10 compliance: All UFW mutations go through pkexec with a defined action.
 */
class FirewallModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool enabled READ enabled NOTIFY enabledChanged)
    Q_PROPERTY(bool unlocked READ unlocked NOTIFY unlockedChanged)
    Q_PROPERTY(QString defaultIncoming READ defaultIncoming NOTIFY defaultIncomingChanged)
    Q_PROPERTY(QString defaultOutgoing READ defaultOutgoing NOTIFY defaultOutgoingChanged)
    Q_PROPERTY(QVariantList rules READ rules NOTIFY rulesChanged)
    Q_PROPERTY(bool rollbackActive READ rollbackActive NOTIFY rollbackActiveChanged)
    Q_PROPERTY(int rollbackSecondsRemaining READ rollbackSecondsRemaining NOTIFY rollbackSecondsRemainingChanged)
    Q_PROPERTY(QString pendingActionPreview READ pendingActionPreview NOTIFY pendingActionPreviewChanged)
    Q_PROPERTY(bool sshLockoutWarning READ sshLockoutWarning NOTIFY sshLockoutWarningChanged)

public:
    explicit FirewallModel(QObject *parent = nullptr);
    ~FirewallModel();

    static FirewallModel *create(QQmlEngine *, QJSEngine *);
    static FirewallModel *global();

    bool enabled() const;
    bool unlocked() const { return m_unlocked; }
    QString defaultIncoming() const;
    QString defaultOutgoing() const;
    QVariantList rules() const;
    bool rollbackActive() const;
    int rollbackSecondsRemaining() const;
    QString pendingActionPreview() const;
    bool sshLockoutWarning() const;

    Q_INVOKABLE void unlock();
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setFirewallEnabled(bool enable);
    Q_INVOKABLE void setDefaultPolicy(const QString &incoming, const QString &outgoing);
    Q_INVOKABLE bool stageAddRule(const QString &port, const QString &protocol, const QString &action);
    Q_INVOKABLE bool stageDeleteRule(int ruleNumber);
    Q_INVOKABLE void applyStagedRule();
    Q_INVOKABLE void cancelStagedRule();
    Q_INVOKABLE void confirmTransaction();
    Q_INVOKABLE void rollbackTransaction();

signals:
    void enabledChanged();
    void unlockedChanged();
    void defaultIncomingChanged();
    void defaultOutgoingChanged();
    void rulesChanged();
    void rollbackActiveChanged();
    void rollbackSecondsRemainingChanged();
    void pendingActionPreviewChanged();
    void sshLockoutWarningChanged();
    void transactionResult(bool success, const QString &message);

private slots:
    void onRollbackTick();  // UI countdown display only

private:
    void queryStatus();
    // I4: start external systemd transient watchdog; write backup ruleset to tmp file
    void startExternalWatchdog();
    // I4: cancel the external systemd watchdog unit
    void cancelExternalWatchdog();
    // write current UFW rules to a restore-script at tmpPath
    bool writeRestoreScript(const QString &path) const;

    bool m_enabled = false;
    bool m_unlocked = false;
    QString m_defaultIncoming = QStringLiteral("deny");
    QString m_defaultOutgoing = QStringLiteral("allow");
    QVariantList m_rules;
    QVariantList m_backupRules;

    bool m_rollbackActive = false;
    int m_rollbackSecondsRemaining = 30;
    QTimer *m_uiCountdownTimer = nullptr;  // display only — NOT the safety mechanism

    // I4: systemd transient unit name, e.g. "quasar-fw-watchdog-12345.service"
    QString m_watchdogUnitName;

    QString m_pendingActionPreview;
    QStringList m_stagedCommand;
    bool m_sshLockoutWarning = false;
};

} // namespace gf
