#include "HyprlandEffectsModel.h"
#include "SettingsStore.h"

#include <QColor>
#include <QDir>
#include <QFile>
#include <QLocalSocket>
#include <QProcess>
#include <QSaveFile>
#include <QTextStream>
#include <QtMath>

namespace gf {

namespace {

// Hyprland 0.56.2+ uses a Lua parser. The legacy `keyword` IPC command is
// rejected with "keyword can't work with non-legacy parsers. Use eval."
// We must send `eval hl.config({...})` instead.
bool sendHyprlandEval(const QString &lua)
{
    if (qEnvironmentVariableIsEmpty("HYPRLAND_INSTANCE_SIGNATURE") || lua.isEmpty())
        return false;

    const QString his = qEnvironmentVariable("HYPRLAND_INSTANCE_SIGNATURE");
    QString socketPath;
    const QString xdgRuntime = qEnvironmentVariable("XDG_RUNTIME_DIR");
    if (!xdgRuntime.isEmpty()) {
        socketPath = xdgRuntime + QStringLiteral("/hypr/") + his + QStringLiteral("/.socket.sock");
    }
    if (socketPath.isEmpty() || !QFile::exists(socketPath)) {
        socketPath = QStringLiteral("/tmp/hypr/") + his + QStringLiteral("/.socket.sock");
    }

    if (QFile::exists(socketPath)) {
        QLocalSocket socket;
        socket.connectToServer(socketPath);
        if (socket.waitForConnected(200)) {
            // Hyprland socket protocol: "eval <lua code>"
            QByteArray payload = ("eval " + lua).toUtf8();
            socket.write(payload);
            socket.flush();
            socket.waitForReadyRead(300);
            socket.close();
            return true;
        }
    }

    // Fallback to hyprctl eval
    return QProcess::startDetached(QStringLiteral("hyprctl"),
                                   {QStringLiteral("eval"), lua});
}

struct PresetDetails {
    QString points;
    QString windowsInStyle;
    double windowsInSpeed;
    QString windowsOutStyle;
    double windowsOutSpeed;
    bool windowsMoveEnabled;
    QString windowsMoveStyle;
    double windowsMoveSpeed;
    QString workspacesStyle;
    double workspacesSpeed;
    QString fallbackCurve;
};

static PresetDetails getPresetDetails(const QString &preset)
{
    if (preset == QLatin1String("snappy") || preset == QLatin1String("gaming")) {
        return {
            QStringLiteral("{ { 0.1, 0.9 }, { 0.2, 1.0 } }"),
            QStringLiteral("popin 90%"), 6.5,
            QStringLiteral("popin 90%"), 6.0,
            false, QStringLiteral("slide"), 7.0,
            QStringLiteral("slide"), 6.5,
            QStringLiteral("gaming")
        };
    }
    if (preset == QLatin1String("spring") || preset == QLatin1String("bouncy")) {
        return {
            QStringLiteral("{ { 0.34, 1.56 }, { 0.64, 1.0 } }"),
            QStringLiteral("popin 50%"), 3.2,
            QStringLiteral("popin 70%"), 3.0,
            true, QStringLiteral("slide"), 3.2,
            QStringLiteral("slide"), 3.2,
            QStringLiteral("spring")
        };
    }
    if (preset == QLatin1String("minimal") || preset == QLatin1String("fade")) {
        return {
            QStringLiteral("{ { 0.0, 0.0 }, { 0.0, 1.0 } }"),
            QStringLiteral("fade"), 2.5,
            QStringLiteral("fade"), 2.0,
            false, QStringLiteral("fade"), 1.0,
            QStringLiteral("fade"), 2.5,
            QStringLiteral("standard")
        };
    }
    // Default: "smooth" (Fluid / iOS)
    return {
        QStringLiteral("{ { 0.25, 1.0 }, { 0.5, 1.0 } }"),
        QStringLiteral("popin 65%"), 3.8,
        QStringLiteral("popin 65%"), 3.2,
        true, QStringLiteral("slide"), 3.8,
        QStringLiteral("slidefade 20%"), 3.8,
        QStringLiteral("emphasized")
    };
}

static QString buildAnimationLua(const QString &preset, double speedMultiplier)
{
    const PresetDetails p = getPresetDetails(preset);
    const double sm = qBound(0.1, speedMultiplier, 3.0);

    QString s;
    QTextStream ts(&s);
    ts << "hl.curve(\"gfCustom\", { type = \"bezier\", points = " << p.points << " }); ";
    ts << "hl.animation({ leaf = \"windows\", enabled = true, speed = " << QString::number(p.windowsInSpeed * sm, 'f', 1) << ", bezier = \"gfCustom\" }); ";
    ts << "hl.animation({ leaf = \"windowsIn\", enabled = true, speed = " << QString::number(p.windowsInSpeed * sm, 'f', 1) << ", bezier = \"gfCustom\", style = \"" << p.windowsInStyle << "\" }); ";
    ts << "hl.animation({ leaf = \"windowsOut\", enabled = true, speed = " << QString::number(p.windowsOutSpeed * sm, 'f', 1) << ", bezier = \"gfCustom\", style = \"" << p.windowsOutStyle << "\" }); ";
    if (p.windowsMoveEnabled) {
        ts << "hl.animation({ leaf = \"windowsMove\", enabled = true, speed = " << QString::number(p.windowsMoveSpeed * sm, 'f', 1) << ", bezier = \"gfCustom\", style = \"" << p.windowsMoveStyle << "\" }); ";
    } else {
        ts << "hl.animation({ leaf = \"windowsMove\", enabled = false }); ";
    }
    ts << "hl.animation({ leaf = \"workspaces\", enabled = true, speed = " << QString::number(p.workspacesSpeed * sm, 'f', 1) << ", bezier = \"gfCustom\", style = \"" << p.workspacesStyle << "\" })";
    return s;
}

// Returns Lua table points string for hl.curve()
// Each curve is represented as two control points: {{x1,y1},{x2,y2}}
static QString curveToLuaPoints(const QString &curve)
{
    if (curve == QLatin1String("ios") || curve == QLatin1String("smooth"))
        return QStringLiteral("{ { 0.25, 1.0 }, { 0.5, 1.0 } }");
    if (curve == QLatin1String("gaming") || curve == QLatin1String("snappy"))
        return QStringLiteral("{ { 0.1, 0.9 }, { 0.2, 1.0 } }");
    if (curve == QLatin1String("spring") || curve == QLatin1String("bouncy"))
        return QStringLiteral("{ { 0.34, 1.56 }, { 0.64, 1.0 } }");
    // "fluent", "emphasized", default
    return QStringLiteral("{ { 0.05, 0.9 }, { 0.1, 1.05 } }");
}

static QString toHyprColor(const QString &hex, int alphaPercent = 100)
{
    const QColor color(hex);
    if (!color.isValid())
        return QStringLiteral("rgba(7cd9a2ff)");
    const int alpha = qBound(0, alphaPercent * 255 / 100, 255);
    return QStringLiteral("rgba(%1%2%3%4)")
        .arg(color.red(), 2, 16, QLatin1Char('0'))
        .arg(color.green(), 2, 16, QLatin1Char('0'))
        .arg(color.blue(), 2, 16, QLatin1Char('0'))
        .arg(alpha, 2, 16, QLatin1Char('0'));
}

struct ScopedGuard {
    bool &flag;
    ScopedGuard(bool &f) : flag(f) { flag = true; }
    ~ScopedGuard() { flag = false; }
};

} // namespace

HyprlandEffectsModel::HyprlandEffectsModel(QObject *parent)
    : QObject(parent)
    , m_store(SettingsStore::instance())
{
    if (m_store) {
        connect(m_store, &SettingsStore::changed, this, [this](const QString &path) {
            if (path == QLatin1String("appearance.theme") ||
                path.startsWith(QLatin1String("appearance.cornerRadius")) ||
                path.startsWith(QLatin1String("appearance.effects.")) ||
                path.startsWith(QLatin1String("windowManager.")) ||
                path.startsWith(QLatin1String("appearance.accentColor"))) {
                reloadFromStore();
                if (!m_inInternalUpdate)
                    applyAllToHyprland();
            }
        });
    }
}

HyprlandEffectsModel *HyprlandEffectsModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

HyprlandEffectsModel *HyprlandEffectsModel::global()
{
    static HyprlandEffectsModel *instance = new HyprlandEffectsModel();
    return instance;
}

int HyprlandEffectsModel::cornerRadius() const
{
    if (!m_store)
        return 12;
    int val = m_store->value(QStringLiteral("appearance.cornerRadius")).toInt();
    if (val == 0)
        val = 12;
    return qBound(0, val, 24);
}

void HyprlandEffectsModel::setCornerRadius(int radius)
{
    int clamped = qBound(0, radius, 24);
    if (!m_store || cornerRadius() == clamped)
        return;

    ScopedGuard guard(m_inInternalUpdate);
    m_store->setValue(QStringLiteral("appearance.cornerRadius"), clamped);
    sendHyprlandEval(QStringLiteral("hl.config({ decoration = { rounding = %1 } })").arg(clamped));
    emit cornerRadiusChanged();
    persistEffectsToLua();
}

int HyprlandEffectsModel::gapsInner() const
{
    if (!m_store)
        return 6;
    if (m_store->value(QStringLiteral("windowManager.gapsIn")).isValid())
        return qBound(0, m_store->value(QStringLiteral("windowManager.gapsIn")).toInt(), 20);
    return 6;
}

void HyprlandEffectsModel::setGapsInner(int gaps)
{
    int clamped = qBound(0, gaps, 20);
    if (!m_store || gapsInner() == clamped)
        return;

    ScopedGuard guard(m_inInternalUpdate);
    m_store->setValue(QStringLiteral("windowManager.gapsIn"), clamped);
    sendHyprlandEval(QStringLiteral("hl.config({ general = { gaps_in = %1 } })").arg(clamped));
    emit gapsInnerChanged();
    persistEffectsToLua();
}

int HyprlandEffectsModel::gapsOuter() const
{
    if (!m_store)
        return 12;
    if (m_store->value(QStringLiteral("windowManager.gapsOut")).isValid())
        return qBound(0, m_store->value(QStringLiteral("windowManager.gapsOut")).toInt(), 32);
    return 12;
}

void HyprlandEffectsModel::setGapsOuter(int gaps)
{
    int clamped = qBound(0, gaps, 32);
    if (!m_store || gapsOuter() == clamped)
        return;

    ScopedGuard guard(m_inInternalUpdate);
    m_store->setValue(QStringLiteral("windowManager.gapsOut"), clamped);
    sendHyprlandEval(QStringLiteral("hl.config({ general = { gaps_out = %1 } })").arg(clamped));
    emit gapsOuterChanged();
    persistEffectsToLua();
}

bool HyprlandEffectsModel::blurEnabled() const
{
    if (!m_store)
        return true;
    return m_store->value(QStringLiteral("appearance.effects.blurEnabled")).toBool();
}

void HyprlandEffectsModel::setBlurEnabled(bool enabled)
{
    if (!m_store || blurEnabled() == enabled)
        return;

    ScopedGuard guard(m_inInternalUpdate);
    m_store->setValue(QStringLiteral("appearance.effects.blurEnabled"), enabled);
    sendHyprlandEval(QStringLiteral("hl.config({ decoration = { blur = { enabled = %1 } } })")
                     .arg(enabled ? QStringLiteral("true") : QStringLiteral("false")));
    emit blurEnabledChanged();
    persistEffectsToLua();
}

int HyprlandEffectsModel::blurPasses() const
{
    if (!m_store)
        return 3;
    int passes = m_store->value(QStringLiteral("appearance.effects.blurPasses")).toInt();
    if (passes <= 0)
        passes = 3;
    return qBound(1, passes, 5);
}

void HyprlandEffectsModel::setBlurPasses(int passes)
{
    int clamped = qBound(1, passes, 5);
    if (!m_store || blurPasses() == clamped)
        return;

    ScopedGuard guard(m_inInternalUpdate);
    m_store->setValue(QStringLiteral("appearance.effects.blurPasses"), clamped);
    sendHyprlandEval(QStringLiteral("hl.config({ decoration = { blur = { passes = %1 } } })").arg(clamped));
    emit blurPassesChanged();
    persistEffectsToLua();
}

int HyprlandEffectsModel::activeOpacity() const
{
    if (!m_store)
        return 100;
    double d = m_store->value(QStringLiteral("appearance.effects.opacityActive")).toDouble();
    if (d <= 0.0) d = 1.0;
    if (d > 1.0) return qBound(0, qRound(d), 100);
    return qBound(0, qRound(d * 100.0), 100);
}

void HyprlandEffectsModel::setActiveOpacity(int opacity)
{
    int clamped = qBound(0, opacity, 100);
    if (!m_store || activeOpacity() == clamped)
        return;

    ScopedGuard guard(m_inInternalUpdate);
    double d = clamped / 100.0;
    m_store->setValue(QStringLiteral("appearance.effects.opacityActive"), d);
    sendHyprlandEval(QStringLiteral("hl.config({ decoration = { active_opacity = %1 } })")
                     .arg(QString::number(d, 'f', 2)));
    emit activeOpacityChanged();
    persistEffectsToLua();
}

int HyprlandEffectsModel::inactiveOpacity() const
{
    if (!m_store)
        return 94;
    double d = m_store->value(QStringLiteral("appearance.effects.opacityInactive")).toDouble();
    if (d <= 0.0) d = 0.94;
    if (d > 1.0) return qBound(0, qRound(d), 100);
    return qBound(0, qRound(d * 100.0), 100);
}

void HyprlandEffectsModel::setInactiveOpacity(int opacity)
{
    int clamped = qBound(0, opacity, 100);
    if (!m_store || inactiveOpacity() == clamped)
        return;

    ScopedGuard guard(m_inInternalUpdate);
    double d = clamped / 100.0;
    m_store->setValue(QStringLiteral("appearance.effects.opacityInactive"), d);
    sendHyprlandEval(QStringLiteral("hl.config({ decoration = { inactive_opacity = %1 } })")
                     .arg(QString::number(d, 'f', 2)));
    emit inactiveOpacityChanged();
    persistEffectsToLua();
}

QString HyprlandEffectsModel::animationPreset() const
{
    if (!m_store)
        return QStringLiteral("smooth");
    QString preset = m_store->value(QStringLiteral("windowManager.animations.preset")).toString();
    if (preset.isEmpty()) {
        QString legacyCurve = m_store->value(QStringLiteral("windowManager.animations.curve")).toString();
        if (legacyCurve == QLatin1String("gaming") || legacyCurve == QLatin1String("snappy"))
            preset = QStringLiteral("snappy");
        else if (legacyCurve == QLatin1String("spring") || legacyCurve == QLatin1String("bouncy"))
            preset = QStringLiteral("spring");
        else if (legacyCurve == QLatin1String("standard"))
            preset = QStringLiteral("minimal");
        else
            preset = QStringLiteral("smooth");
    }
    return preset;
}

void HyprlandEffectsModel::setAnimationPreset(const QString &preset)
{
    if (!m_store)
        return;

    ScopedGuard guard(m_inInternalUpdate);
    m_store->setValue(QStringLiteral("windowManager.animations.preset"), preset);
    PresetDetails p = getPresetDetails(preset);
    m_store->setValue(QStringLiteral("windowManager.animations.curve"), p.fallbackCurve);

    QString lua = buildAnimationLua(preset, animationSpeed());
    sendHyprlandEval(lua);

    emit animationPresetChanged();
    emit animationCurveChanged();
    persistEffectsToLua();
}

QStringList HyprlandEffectsModel::animationPresets() const
{
    return {
        QStringLiteral("Snappy"),
        QStringLiteral("Fluid"),
        QStringLiteral("Spring"),
        QStringLiteral("Minimal")
    };
}

QString HyprlandEffectsModel::animationCurve() const
{
    if (!m_store)
        return QStringLiteral("fluent");
    QString curve = m_store->value(QStringLiteral("windowManager.animations.curve")).toString();
    if (curve.isEmpty())
        curve = QStringLiteral("fluent");
    return curve;
}

void HyprlandEffectsModel::setAnimationCurve(const QString &curve)
{
    if (!m_store || animationCurve() == curve)
        return;

    ScopedGuard guard(m_inInternalUpdate);
    m_store->setValue(QStringLiteral("windowManager.animations.curve"), curve);
    if (curve == QLatin1String("gaming") || curve == QLatin1String("snappy"))
        m_store->setValue(QStringLiteral("windowManager.animations.preset"), QStringLiteral("snappy"));
    else if (curve == QLatin1String("spring") || curve == QLatin1String("bouncy"))
        m_store->setValue(QStringLiteral("windowManager.animations.preset"), QStringLiteral("spring"));
    else if (curve == QLatin1String("standard"))
        m_store->setValue(QStringLiteral("windowManager.animations.preset"), QStringLiteral("minimal"));
    else
        m_store->setValue(QStringLiteral("windowManager.animations.preset"), QStringLiteral("smooth"));

    QString lua = buildAnimationLua(animationPreset(), animationSpeed());
    sendHyprlandEval(lua);
    emit animationCurveChanged();
    emit animationPresetChanged();
    persistEffectsToLua();
}

double HyprlandEffectsModel::animationSpeed() const
{
    if (!m_store)
        return 1.0;
    if (m_store->value(QStringLiteral("windowManager.animations.speedMultiplier")).isValid()) {
        double s = m_store->value(QStringLiteral("windowManager.animations.speedMultiplier")).toDouble();
        if (s > 0.0)
            return qBound(0.1, s, 3.0);
    }
    return 1.0;
}

void HyprlandEffectsModel::setAnimationSpeed(double speed)
{
    double clamped = qBound(0.1, speed, 3.0);
    if (!m_store || qFuzzyCompare(animationSpeed(), clamped))
        return;

    ScopedGuard guard(m_inInternalUpdate);
    m_store->setValue(QStringLiteral("windowManager.animations.speedMultiplier"), clamped);

    QString lua = buildAnimationLua(animationPreset(), clamped);
    sendHyprlandEval(lua);
    emit animationSpeedChanged();
    persistEffectsToLua();
}

QStringList HyprlandEffectsModel::curves() const
{
    return {
        QStringLiteral("Emphasized Fluent (0.05, 0.9, 0.1, 1.05)"),
        QStringLiteral("Smooth Apple iOS (0.25, 1.0, 0.5, 1.0)"),
        QStringLiteral("Snappy Gaming (0.1, 0.9, 0.2, 1.0)"),
        QStringLiteral("Bouncy Spring (0.34, 1.56, 0.64, 1.0)")
    };
}

void HyprlandEffectsModel::testAnimation()
{
    emit animationTested();
}

void HyprlandEffectsModel::resetToDefaults()
{
    setCornerRadius(12);
    setGapsInner(6);
    setGapsOuter(12);
    setBlurEnabled(true);
    setBlurPasses(3);
    setActiveOpacity(100);
    setInactiveOpacity(94);
    setAnimationPreset(QStringLiteral("smooth"));
    setAnimationSpeed(1.0);
}

void HyprlandEffectsModel::persistEffectsToLua()
{
    // Write persistent Lua config to ~/.config/hypr/custom/quasar-effects.lua
    // This file is sourced by hyprland.lua via the quasar hook we added.
    const QString luaPath = QDir::homePath()
        + QStringLiteral("/.config/hypr/custom/quasar-effects.lua");

    QString out;
    QTextStream s(&out);

    s << "-- Quasar Control Center — generated effects config\n"
      << "-- Do not edit manually; changes will be overwritten.\n\n";

    // Decoration + blur
    const bool isLiquidGlass = m_store && m_store->value(QStringLiteral("appearance.theme")).toString() == QLatin1String("liquid-glass");
    double activeOp = activeOpacity() / 100.0;
    double inactiveOp = inactiveOpacity() / 100.0;
    const QString blurSize       = isLiquidGlass ? QStringLiteral("8") : QStringLiteral("10");
    const QString blurBrightness = isLiquidGlass ? QStringLiteral("0.90") : QStringLiteral("0.75");
    const QString blurContrast   = isLiquidGlass ? QStringLiteral("1.05") : QStringLiteral("1.15");
    const QString blurVibrancy   = isLiquidGlass ? QStringLiteral("0.35") : QStringLiteral("0.25");
    const QString blurNoise      = isLiquidGlass ? QStringLiteral("0.01") : QStringLiteral("0.02");
    s << "hl.config({\n"
      << "    decoration = {\n"
      << "        rounding = " << cornerRadius() << ",\n"
      << "        active_opacity = " << QString::number(activeOp, 'f', 2) << ",\n"
      << "        inactive_opacity = " << QString::number(inactiveOp, 'f', 2) << ",\n"
      << "        blur = {\n"
      << "            enabled = " << (blurEnabled() ? "true" : "false") << ",\n"
      << "            size = " << blurSize << ",\n"
      << "            passes = " << blurPasses() << ",\n"
      << "            brightness = " << blurBrightness << ",\n"
      << "            contrast = " << blurContrast << ",\n"
      << "            vibrancy = " << blurVibrancy << ",\n"
      << "            new_optimizations = true,\n";
    if (isLiquidGlass) {
        s << "            vibrancy_darkness = 0.0,\n";
    }
    s << "            noise = " << blurNoise << ",\n"
      << "            ignore_opacity = true,\n"
      << "            popups = true,\n"
      << "            popups_ignorealpha = 0.05,\n"
      << "            xray = false,\n"
      << "        },\n"
      << "    },\n"
      << "    general = {\n"
      << "        gaps_in = " << gapsInner() << ",\n"
      << "        gaps_out = " << gapsOuter() << ",\n"
      << "    },\n"
      << "})\n\n";

    // Animation preset, curve + speed
    const PresetDetails p = getPresetDetails(animationPreset());
    const double sm = animationSpeed();

    s << "hl.curve(\"gfCustom\", { type = \"bezier\", points = " << p.points << " })\n"
      << "hl.animation({ leaf = \"windows\", enabled = true, speed = "
      << QString::number(p.windowsInSpeed * sm, 'f', 1) << ", bezier = \"gfCustom\" })\n"
      << "hl.animation({ leaf = \"windowsIn\", enabled = true, speed = "
      << QString::number(p.windowsInSpeed * sm, 'f', 1) << ", bezier = \"gfCustom\", style = \""
      << p.windowsInStyle << "\" })\n"
      << "hl.animation({ leaf = \"windowsOut\", enabled = true, speed = "
      << QString::number(p.windowsOutSpeed * sm, 'f', 1) << ", bezier = \"gfCustom\", style = \""
      << p.windowsOutStyle << "\" })\n";

    if (p.windowsMoveEnabled) {
        s << "hl.animation({ leaf = \"windowsMove\", enabled = true, speed = "
          << QString::number(p.windowsMoveSpeed * sm, 'f', 1) << ", bezier = \"gfCustom\", style = \""
          << p.windowsMoveStyle << "\" })\n";
    } else {
        s << "hl.animation({ leaf = \"windowsMove\", enabled = false })\n";
    }

    s << "hl.animation({ leaf = \"workspaces\", enabled = true, speed = "
      << QString::number(p.workspacesSpeed * sm, 'f', 1) << ", bezier = \"gfCustom\", style = \""
      << p.workspacesStyle << "\" })\n";

    QSaveFile file(luaPath);
    if (file.open(QIODevice::WriteOnly | QIODevice::Text)) {
        QTextStream(&file) << out;
        file.commit();
    }
}

void HyprlandEffectsModel::applyAllToHyprland()
{
    if (!m_store)
        return;

    const int rounding = cornerRadius();
    const int gapsIn = gapsInner();
    const int gapsOut = gapsOuter();
    const bool blur = blurEnabled();
    const int passes = blurPasses();
    const double actOp = activeOpacity() / 100.0;
    const double inactOp = inactiveOpacity() / 100.0;

    QString actBorder = m_store->value(QStringLiteral("windowManager.borderColorActive")).toString();
    if (actBorder.isEmpty())
        actBorder = m_store->value(QStringLiteral("appearance.accentColor")).toString();
    if (actBorder.isEmpty())
        actBorder = QStringLiteral("#7CD9A2");

    QString inactBorder = m_store->value(QStringLiteral("windowManager.borderColorInactive")).toString();
    if (inactBorder.isEmpty())
        inactBorder = QStringLiteral("#565f89");

    const bool isLiquidGlass = m_store->value(QStringLiteral("appearance.theme")).toString() == QLatin1String("liquid-glass");

    int borderSize = m_store->value(QStringLiteral("windowManager.borderSize")).toInt();
    if (borderSize <= 0)
        borderSize = 0;

    const QString activeBorderColor = (isLiquidGlass && borderSize > 0)
        ? QStringLiteral("rgba(ffffff48)")
        : toHyprColor(actBorder);
    const QString inactiveBorderColor = (isLiquidGlass && borderSize > 0)
        ? QStringLiteral("rgba(ffffff1c)")
        : toHyprColor(inactBorder, 80);

    const QString blurExtra = isLiquidGlass
        ? QStringLiteral(
            "            size = 8,\n"
            "            brightness = 0.90,\n"
            "            contrast = 1.05,\n"
            "            vibrancy = 0.35,\n"
            "            vibrancy_darkness = 0.0,\n"
            "            noise = 0.01,\n"
            "            new_optimizations = true,\n")
        : QStringLiteral(
            "            size = 10,\n"
            "            brightness = 0.75,\n"
            "            contrast = 1.15,\n"
            "            vibrancy = 0.25,\n"
            "            noise = 0.02,\n"
            "            new_optimizations = true,\n");

    QString lua = QStringLiteral(
        "hl.config({\n"
        "    general = {\n"
        "        gaps_in = %1,\n"
        "        gaps_out = %2,\n"
        "        border_size = %3,\n"
        "        col = {\n"
        "            active_border = \"%4\",\n"
        "            inactive_border = \"%5\"\n"
        "        }\n"
        "    },\n"
        "    decoration = {\n"
        "        rounding = %6,\n"
        "        active_opacity = %7,\n"
        "        inactive_opacity = %8,\n"
        "        blur = {\n"
        "            enabled = %9,\n"
        "            passes = %10,\n"
        "%11"
        "            ignore_opacity = true,\n"
        "            popups = true,\n"
        "            popups_ignorealpha = 0.05,\n"
        "            xray = false\n"
        "        }\n"
        "    }\n"
        "})")
        .arg(QString::number(gapsIn))
        .arg(QString::number(gapsOut))
        .arg(QString::number(borderSize))
        .arg(activeBorderColor)
        .arg(inactiveBorderColor)
        .arg(QString::number(rounding))
        .arg(QString::number(actOp, 'f', 2))
        .arg(QString::number(inactOp, 'f', 2))
        .arg(blur ? QStringLiteral("true") : QStringLiteral("false"))
        .arg(QString::number(passes))
        .arg(blurExtra);

    sendHyprlandEval(lua);

    // Apply animation preset & speed
    QString animLua = buildAnimationLua(animationPreset(), animationSpeed());
    sendHyprlandEval(animLua);

    persistEffectsToLua();
}

void HyprlandEffectsModel::sendBorderColor(const QString &hex)
{
    QString rgba = toHyprColor(hex);
    sendHyprlandEval(QStringLiteral("hl.config({ general = { col = { active_border = \"%1\" } } })").arg(rgba));
    persistEffectsToLua();
}

void HyprlandEffectsModel::reloadFromStore()
{
    if (m_inInternalUpdate)
        return;
    emit cornerRadiusChanged();
    emit gapsInnerChanged();
    emit gapsOuterChanged();
    emit blurEnabledChanged();
    emit blurPassesChanged();
    emit activeOpacityChanged();
    emit inactiveOpacityChanged();
    emit animationPresetChanged();
    emit animationCurveChanged();
    emit animationSpeedChanged();
}

} // namespace gf
