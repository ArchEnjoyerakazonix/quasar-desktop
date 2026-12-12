#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

class SettingsStore;

struct ReduceMotionPolicy {
    bool enableUiAnimations = true;
    bool enableWindowAnimations = true;
    bool enableWorkspaceAnimations = true;
    bool enableDecorativeEffects = true;
    double animationSpeed = 1.0;
};

class AccessibilityModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    // Text & scaling
    Q_PROPERTY(double fontScale READ fontScale WRITE setFontScale NOTIFY fontScaleChanged)
    Q_PROPERTY(bool highContrast READ highContrast WRITE setHighContrast NOTIFY highContrastChanged)
    Q_PROPERTY(bool largeText READ largeText WRITE setLargeText NOTIFY largeTextChanged)

    // Motion. Animation speed and easing belong to HyprlandEffectsModel; this
    // model only owns the accessibility switch that turns motion off.
    Q_PROPERTY(bool reduceMotion READ reduceMotion WRITE setReduceMotion NOTIFY motionPolicyChanged)
    Q_PROPERTY(bool windowAnimations READ windowAnimations WRITE setWindowAnimations NOTIFY motionPolicyChanged)

    // Cursor
    Q_PROPERTY(int cursorSize READ cursorSize WRITE setCursorSize NOTIFY cursorSizeChanged)
    Q_PROPERTY(int cursorTimeout READ cursorTimeout WRITE setCursorTimeout NOTIFY cursorTimeoutChanged)
    Q_PROPERTY(bool supportsShakeToFind READ supportsShakeToFind CONSTANT)

public:
    explicit AccessibilityModel(QObject *parent = nullptr);

    static AccessibilityModel *create(QQmlEngine *, QJSEngine *);
    static AccessibilityModel *global();

    double fontScale() const { return m_fontScale; }
    void setFontScale(double scale);

    bool highContrast() const { return m_highContrast; }
    void setHighContrast(bool hc);

    bool largeText() const { return m_largeText; }
    void setLargeText(bool lt);

    bool reduceMotion() const { return m_reduceMotion; }
    void setReduceMotion(bool rm);

    bool windowAnimations() const { return m_motionPolicy.enableWindowAnimations; }
    void setWindowAnimations(bool enable);

    int cursorSize() const { return m_cursorSize; }
    void setCursorSize(int sz);

    int cursorTimeout() const { return m_cursorTimeout; }
    void setCursorTimeout(int sec);

    bool supportsShakeToFind() const { return false; } // Wayland compositor lacks protocol for pointer magnification

    Q_INVOKABLE void refresh();

signals:
    void fontScaleChanged();
    void highContrastChanged();
    void largeTextChanged();
    void motionPolicyChanged();
    void cursorSizeChanged();
    void cursorTimeoutChanged();

private:
    void loadFromStore();
    void syncGsettingsFontScale(double scale);
    void syncGsettingsCursorSize(int size);
    void applyMotionPolicyToCompositor();

    double m_fontScale = 1.0;
    bool m_highContrast = false;
    bool m_largeText = false;
    bool m_reduceMotion = false;
    int m_cursorSize = 24;
    int m_cursorTimeout = 0;

    ReduceMotionPolicy m_motionPolicy;

    SettingsStore *m_store = nullptr;
};

} // namespace gf
