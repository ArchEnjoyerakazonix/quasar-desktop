#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QStringList>

namespace gf {

class SettingsStore;

/**
 * HyprlandEffectsModel manages desktop decoration physics, window gaps,
 * GPU Kawase blur, active/inactive window opacity, and animation curves.
 *
 * Provides instant live IPC updates to Hyprland UNIX domain socket on property changes
 * and writes persistent settings to ~/.config/hypr/quasar-generated.conf.
 */
class HyprlandEffectsModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(int cornerRadius READ cornerRadius WRITE setCornerRadius NOTIFY cornerRadiusChanged)
    Q_PROPERTY(int gapsInner READ gapsInner WRITE setGapsInner NOTIFY gapsInnerChanged)
    Q_PROPERTY(int gapsOuter READ gapsOuter WRITE setGapsOuter NOTIFY gapsOuterChanged)
    Q_PROPERTY(bool blurEnabled READ blurEnabled WRITE setBlurEnabled NOTIFY blurEnabledChanged)
    Q_PROPERTY(int blurPasses READ blurPasses WRITE setBlurPasses NOTIFY blurPassesChanged)
    Q_PROPERTY(int activeOpacity READ activeOpacity WRITE setActiveOpacity NOTIFY activeOpacityChanged)
    Q_PROPERTY(int inactiveOpacity READ inactiveOpacity WRITE setInactiveOpacity NOTIFY inactiveOpacityChanged)
    Q_PROPERTY(QString animationPreset READ animationPreset WRITE setAnimationPreset NOTIFY animationPresetChanged)
    Q_PROPERTY(QStringList animationPresets READ animationPresets CONSTANT)
    Q_PROPERTY(QString animationCurve READ animationCurve WRITE setAnimationCurve NOTIFY animationCurveChanged)
    Q_PROPERTY(double animationSpeed READ animationSpeed WRITE setAnimationSpeed NOTIFY animationSpeedChanged)
    Q_PROPERTY(QStringList curves READ curves CONSTANT)

public:
    explicit HyprlandEffectsModel(QObject *parent = nullptr);

    static HyprlandEffectsModel *create(QQmlEngine *, QJSEngine *);
    static HyprlandEffectsModel *global();

    int cornerRadius() const;
    Q_INVOKABLE void setCornerRadius(int radius);

    int gapsInner() const;
    void setGapsInner(int gaps);

    int gapsOuter() const;
    void setGapsOuter(int gaps);

    bool blurEnabled() const;
    Q_INVOKABLE void setBlurEnabled(bool enabled);

    int blurPasses() const;
    Q_INVOKABLE void setBlurPasses(int passes);

    int activeOpacity() const;
    Q_INVOKABLE void setActiveOpacity(int opacity);

    int inactiveOpacity() const;
    Q_INVOKABLE void setInactiveOpacity(int opacity);

    QString animationPreset() const;
    Q_INVOKABLE void setAnimationPreset(const QString &preset);

    QStringList animationPresets() const;

    QString animationCurve() const;
    Q_INVOKABLE void setAnimationCurve(const QString &curve);

    double animationSpeed() const;
    Q_INVOKABLE void setAnimationSpeed(double speed);

    QStringList curves() const;

    // Сеттеры помечены Q_INVOKABLE намеренно. Они и так объявлены в WRITE у
    // Q_PROPERTY, но этого хватает только для присваивания свойства. Страница
    // эффектов зовёт их методами — HyprlandEffectsModel.setBlurPasses(3), — а
    // невызываемый метод QML не находит и тихо роняет обработчик в стороне от
    // глаз. Вся страница из семи органов управления не работала именно так:
    // ползунки ездили, ничего не менялось.
    Q_INVOKABLE void testAnimation();
    Q_INVOKABLE void resetToDefaults();
    Q_INVOKABLE void applyAllToHyprland();
    Q_INVOKABLE void sendBorderColor(const QString &hex);

signals:
    void cornerRadiusChanged();
    void gapsInnerChanged();
    void gapsOuterChanged();
    void blurEnabledChanged();
    void blurPassesChanged();
    void activeOpacityChanged();
    void inactiveOpacityChanged();
    void animationPresetChanged();
    void animationCurveChanged();
    void animationSpeedChanged();
    void animationTested();

private:
    void reloadFromStore();
    void persistEffectsToLua();
    SettingsStore *m_store = nullptr;
    bool m_inInternalUpdate = false;
};

} // namespace gf
