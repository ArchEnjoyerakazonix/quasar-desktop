#include "AccessibilityModel.h"
#include "HyprlandRuntime.h"
#include "SettingsController.h"
#include "SettingsStore.h"

#include <QLoggingCategory>
#include <QProcess>


Q_LOGGING_CATEGORY(lcA11y, "quasar.accessibility")

namespace gf {

static AccessibilityModel *s_a11yInstance = nullptr;

AccessibilityModel::AccessibilityModel(QObject *parent)
    : QObject(parent)
    , m_store(SettingsStore::instance())
{
    s_a11yInstance = this;
    loadFromStore();
}

AccessibilityModel *AccessibilityModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

AccessibilityModel *AccessibilityModel::global()
{
    if (!s_a11yInstance)
        s_a11yInstance = new AccessibilityModel();
    return s_a11yInstance;
}

void AccessibilityModel::loadFromStore()
{
    if (!m_store)
        return;

    m_fontScale = m_store->value(QStringLiteral("accessibility.textScale")).toDouble();
    if (m_fontScale < 0.5 || m_fontScale > 3.0)
        m_fontScale = 1.0;

    m_largeText = m_store->value(QStringLiteral("accessibility.largeText")).toBool();
    m_highContrast = (m_store->value(QStringLiteral("appearance.contrast")).toString() == QLatin1String("high"));

    m_reduceMotion = m_store->value(QStringLiteral("appearance.reduceMotion")).toBool();
    m_motionPolicy.enableWindowAnimations = m_store->value(QStringLiteral("windowManager.animations.enabled")).toBool();
    m_motionPolicy.enableWorkspaceAnimations = m_motionPolicy.enableWindowAnimations;
    m_motionPolicy.enableUiAnimations = !m_reduceMotion;

    const int sz = m_store->value(QStringLiteral("appearance.cursorSize")).toInt();
    if (sz >= 16 && sz <= 128)
        m_cursorSize = sz;

    m_cursorTimeout = m_store->value(QStringLiteral("accessibility.cursorTimeout")).toInt();
}

void AccessibilityModel::refresh()
{
    loadFromStore();
    emit fontScaleChanged();
    emit largeTextChanged();
    emit highContrastChanged();
    emit motionPolicyChanged();
    emit cursorSizeChanged();
    emit cursorTimeoutChanged();
}

void AccessibilityModel::setFontScale(double scale)
{
    if (qAbs(m_fontScale - scale) <= 0.001)
        return;

    m_fontScale = scale;
    if (m_store)
        m_store->setValue(QStringLiteral("accessibility.textScale"), scale);
    emit fontScaleChanged();
    syncGsettingsFontScale(scale);
}

void AccessibilityModel::setHighContrast(bool hc)
{
    if (m_highContrast == hc)
        return;

    m_highContrast = hc;
    if (m_store) {
        m_store->setValue(QStringLiteral("appearance.contrast"),
                          hc ? QStringLiteral("high") : QStringLiteral("standard"));
    }
    emit highContrastChanged();
}

void AccessibilityModel::setLargeText(bool lt)
{
    if (m_largeText == lt)
        return;

    m_largeText = lt;
    if (m_store)
        m_store->setValue(QStringLiteral("accessibility.largeText"), lt);
    emit largeTextChanged();

    // "Large text" is a preset on top of the fine-grained scale, not a second
    // source of truth: it just moves the same value.
    setFontScale(lt ? 1.25 : 1.0);
}

void AccessibilityModel::setReduceMotion(bool rm)
{
    if (m_reduceMotion == rm)
        return;

    m_reduceMotion = rm;
    m_motionPolicy.enableUiAnimations = !rm;
    m_motionPolicy.enableWorkspaceAnimations = !rm;
    if (m_store)
        m_store->setValue(QStringLiteral("appearance.reduceMotion"), rm);
    emit motionPolicyChanged();
    applyMotionPolicyToCompositor();
}

void AccessibilityModel::setWindowAnimations(bool enable)
{
    if (m_motionPolicy.enableWindowAnimations == enable)
        return;

    m_motionPolicy.enableWindowAnimations = enable;
    if (m_store)
        m_store->setValue(QStringLiteral("windowManager.animations.enabled"), enable);
    emit motionPolicyChanged();
    applyMotionPolicyToCompositor();
}

void AccessibilityModel::setCursorSize(int sz)
{
    if (m_cursorSize == sz)
        return;

    const int previous = m_cursorSize;
    m_cursorSize = sz;

    QString theme;
    if (m_store) {
        // `appearance.cursorSize` is the single owner of this value; the icons &
        // cursors page reads and writes the very same key.
        m_store->setValue(QStringLiteral("appearance.cursorSize"), sz);
        theme = m_store->value(QStringLiteral("appearance.cursorTheme")).toString();
    }
    emit cursorSizeChanged();
    syncGsettingsCursorSize(sz);

    if (theme.isEmpty())
        return;   // no theme selected yet: nothing to hand to the compositor

    HyprlandRuntime::run(this, {QStringLiteral("setcursor"), theme, QString::number(sz)},
               [this, previous] {
                   m_cursorSize = previous;
                   if (m_store)
                       m_store->setValue(QStringLiteral("appearance.cursorSize"), previous);
                   emit cursorSizeChanged();
               });
}

void AccessibilityModel::setCursorTimeout(int sec)
{
    if (m_cursorTimeout == sec)
        return;

    const int previous = m_cursorTimeout;
    m_cursorTimeout = sec;
    if (m_store)
        m_store->setValue(QStringLiteral("accessibility.cursorTimeout"), sec);
    emit cursorTimeoutChanged();

    HyprlandRuntime::applyOption(this, QStringLiteral("cursor"), QStringLiteral("inactive_timeout"), sec,
                                 [this, previous] {
                                     m_cursorTimeout = previous;
                                     if (m_store)
                                         m_store->setValue(QStringLiteral("accessibility.cursorTimeout"), previous);
                                     emit cursorTimeoutChanged();
                                 });
}

void AccessibilityModel::syncGsettingsFontScale(double scale)
{
    QProcess::startDetached(QStringLiteral("gsettings"),
        {QStringLiteral("set"), QStringLiteral("org.gnome.desktop.interface"),
         QStringLiteral("text-scaling-factor"), QString::number(scale, 'f', 2)});
}

void AccessibilityModel::syncGsettingsCursorSize(int size)
{
    QProcess::startDetached(QStringLiteral("gsettings"),
        {QStringLiteral("set"), QStringLiteral("org.gnome.desktop.interface"),
         QStringLiteral("cursor-size"), QString::number(size)});
}

void AccessibilityModel::applyMotionPolicyToCompositor()
{
    const bool enabled = (!m_reduceMotion && m_motionPolicy.enableWindowAnimations);
    HyprlandRuntime::applyOption(this, QStringLiteral("animations"), QStringLiteral("enabled"), enabled);
}

} // namespace gf
