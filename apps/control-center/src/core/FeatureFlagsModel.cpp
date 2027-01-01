#include "FeatureFlagsModel.h"
#include "SettingsStore.h"

#include <QLoggingCategory>

Q_LOGGING_CATEGORY(lcFlags, "quasar.flags")

namespace gf {

static FeatureFlagsModel *s_flagsInst = nullptr;

FeatureFlagsModel::FeatureFlagsModel(QObject *parent)
    : QObject(parent)
    , m_store(SettingsStore::instance())
{
    s_flagsInst = this;
    loadFlags();
}

FeatureFlagsModel *FeatureFlagsModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

FeatureFlagsModel *FeatureFlagsModel::global()
{
    if (!s_flagsInst)
        s_flagsInst = new FeatureFlagsModel();
    return s_flagsInst;
}

void FeatureFlagsModel::loadFlags()
{
    QVariantList list;

    list.append(QVariantMap{
        {QStringLiteral("id"), QStringLiteral("ai_hermes_bridge")},
        {QStringLiteral("title"), QStringLiteral("AI Context Bridge (Hermes IPC)")},
        {QStringLiteral("description"), QStringLiteral("Exposes realtime window context and state to background AI agents via secure unix socket.")},
        {QStringLiteral("maturity"), QStringLiteral("preview")},
        {QStringLiteral("supported"), true},
        {QStringLiteral("enabled"), m_store ? m_store->value(QStringLiteral("flags.ai_hermes_bridge")).toBool() : false},
        {QStringLiteral("requiresRestart"), false},
        {QStringLiteral("warning"), QStringLiteral("")}
    });

    list.append(QVariantMap{
        {QStringLiteral("id"), QStringLiteral("direct_scanout_tearing")},
        {QStringLiteral("title"), QStringLiteral("Direct Scanout & Asynchronous Tearing")},
        {QStringLiteral("description"), QStringLiteral("Allows fullscreen games to bypass compositor rendering overhead for lowest possible latency.")},
        {QStringLiteral("maturity"), QStringLiteral("experimental")},
        {QStringLiteral("supported"), true},
        {QStringLiteral("enabled"), m_store ? m_store->value(QStringLiteral("flags.direct_scanout_tearing")).toBool() : false},
        {QStringLiteral("requiresRestart"), false},
        {QStringLiteral("warning"), QStringLiteral("May cause visual tearing artifacts on multi-monitor setups.")}
    });

    list.append(QVariantMap{
        {QStringLiteral("id"), QStringLiteral("hdr_wide_color")},
        {QStringLiteral("title"), QStringLiteral("Experimental HDR / Wide Color Gamut")},
        {QStringLiteral("description"), QStringLiteral("Enables 10-bit color pipelines and experimental HDR tonemapping curves.")},
        {QStringLiteral("maturity"), QStringLiteral("experimental")},
        {QStringLiteral("supported"), false}, // Hardware check: assumes standard 8-bit SDR display unless overridden
        {QStringLiteral("enabled"), false},
        {QStringLiteral("requiresRestart"), true},
        {QStringLiteral("warning"), QStringLiteral("Your display may only support standard 8-bit sRGB color gamut.")}
    });

    m_flags = list;
    emit flagsChanged();
}

void FeatureFlagsModel::refresh()
{
    loadFlags();
}

void FeatureFlagsModel::setFlagEnabled(const QString &flagId, bool enabled)
{
    if (m_store) {
        m_store->setValue(QStringLiteral("flags.") + flagId, enabled);
    }
    loadFlags();
}

} // namespace gf
