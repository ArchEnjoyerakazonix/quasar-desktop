#include "ResetCoordinator.h"
#include "SettingsStore.h"

#include <QDir>
#include <QFile>
#include <QLoggingCategory>

Q_LOGGING_CATEGORY(lcReset, "quasar.reset")

namespace gf {

static ResetCoordinator *s_resetCoordInst = nullptr;

ResetCoordinator::ResetCoordinator(QObject *parent)
    : QObject(parent)
    , m_store(SettingsStore::instance())
{
    s_resetCoordInst = this;
    populateTargets();
}

ResetCoordinator *ResetCoordinator::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

ResetCoordinator *ResetCoordinator::global()
{
    if (!s_resetCoordInst)
        s_resetCoordInst = new ResetCoordinator();
    return s_resetCoordInst;
}

void ResetCoordinator::populateTargets()
{
    QVariantList list;

    list.append(QVariantMap{
        {QStringLiteral("id"), QStringLiteral("appearance")},
        {QStringLiteral("title"), QStringLiteral("Reset Appearance & Themes")},
        {QStringLiteral("scope"), QStringLiteral("Quasar-owned")},
        {QStringLiteral("riskLevel"), QStringLiteral("Low")},
        {QStringLiteral("description"), QStringLiteral("Reverts colors, fonts, wallpapers, blur, and corner radiuses to factory defaults.")},
        {QStringLiteral("privilegeRequired"), false}
    });

    list.append(QVariantMap{
        {QStringLiteral("id"), QStringLiteral("desktop")},
        {QStringLiteral("title"), QStringLiteral("Reset Window Management & Tiling")},
        {QStringLiteral("scope"), QStringLiteral("Quasar-owned")},
        {QStringLiteral("riskLevel"), QStringLiteral("Low")},
        {QStringLiteral("description"), QStringLiteral("Reverts gaps, workspace bindings, window switcher style and layout policies.")},
        {QStringLiteral("privilegeRequired"), false}
    });

    list.append(QVariantMap{
        {QStringLiteral("id"), QStringLiteral("input")},
        {QStringLiteral("title"), QStringLiteral("Reset Input & Keyboards")},
        {QStringLiteral("scope"), QStringLiteral("Quasar-owned")},
        {QStringLiteral("riskLevel"), QStringLiteral("Low")},
        {QStringLiteral("description"), QStringLiteral("Reverts repeat rates, delay, mouse sensitivity, and touchpad natural scroll defaults.")},
        {QStringLiteral("privilegeRequired"), false}
    });

    list.append(QVariantMap{
        {QStringLiteral("id"), QStringLiteral("network_firewall")},
        {QStringLiteral("title"), QStringLiteral("Reset Firewall Rules (UFW)")},
        {QStringLiteral("scope"), QStringLiteral("System / Network")},
        {QStringLiteral("riskLevel"), QStringLiteral("High")},
        {QStringLiteral("description"), QStringLiteral("Requires Polkit. Reverts UFW ruleset to default drop incoming / allow outgoing policy.")},
        {QStringLiteral("privilegeRequired"), true}
    });

    m_targets = list;
}

void ResetCoordinator::resetSection(const QString &targetId)
{
    // Enforces I17: Only Quasar-owned properties are mutated directly via SettingsStore
    if (targetId == QLatin1String("appearance") || targetId == QLatin1String("desktop") || targetId == QLatin1String("input")) {
        if (m_store) {
            m_store->reset(targetId, SettingsStore::Origin::Ui);
            emit resetFinished(true, QStringLiteral("Section '%1' reset to defaults.").arg(targetId));
            return;
        }
    } else if (targetId == QLatin1String("network_firewall")) {
        // High risk: requires safeguarded transaction
        emit resetFinished(false, QStringLiteral("Firewall reset must be confirmed through Firewall security page."));
        return;
    }
    emit resetFinished(false, QStringLiteral("Unknown reset target."));
}

void ResetCoordinator::resetAllQuasarPreferences()
{
    // Conforms strictly to I17: QuasarOwnershipManifest solely removes ~/.config/quasar/settings.json
    const QString userJson = QDir::homePath() + QStringLiteral("/.config/quasar/settings.json");
    if (QFile::exists(userJson)) {
        QFile::remove(userJson);
        if (m_store) {
            m_store->load();
        }
        emit resetFinished(true, QStringLiteral("All Quasar preferences restored to factory defaults."));
    } else {
        emit resetFinished(true, QStringLiteral("Preferences are already at factory defaults."));
    }
}

} // namespace gf
