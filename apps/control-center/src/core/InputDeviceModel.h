#pragma once

#include <QObject>
#include <QStringList>
#include <QVariant>
#include <QQmlEngine>
#include <QString>

namespace gf {

class SettingsStore;

/**
 * InputDeviceModel — C++ QML Singleton managing:
 * 1. Mouse speed, acceleration profile, left-handed mode, scroll speed
 * 2. Touchpad tap-to-click, natural scroll, disable-while-typing, drag, clickfinger
 */
class InputDeviceModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    // --- Mouse ---
    Q_PROPERTY(double mouseSensitivity READ mouseSensitivity WRITE setMouseSensitivity NOTIFY mouseSensitivityChanged)
    Q_PROPERTY(QString mouseAccelProfile READ mouseAccelProfile WRITE setMouseAccelProfile NOTIFY mouseAccelProfileChanged)
    Q_PROPERTY(double mouseScrollFactor READ mouseScrollFactor WRITE setMouseScrollFactor NOTIFY mouseScrollFactorChanged)
    Q_PROPERTY(bool mouseLeftHanded READ mouseLeftHanded WRITE setMouseLeftHanded NOTIFY mouseLeftHandedChanged)
    Q_PROPERTY(bool mouseMiddleEmulation READ mouseMiddleEmulation WRITE setMouseMiddleEmulation NOTIFY mouseMiddleEmulationChanged)

    // --- Touchpad ---
    Q_PROPERTY(bool touchpadTapToClick READ touchpadTapToClick WRITE setTouchpadTapToClick NOTIFY touchpadTapToClickChanged)
    Q_PROPERTY(bool touchpadNaturalScroll READ touchpadNaturalScroll WRITE setTouchpadNaturalScroll NOTIFY touchpadNaturalScrollChanged)
    Q_PROPERTY(bool touchpadDwt READ touchpadDwt WRITE setTouchpadDwt NOTIFY touchpadDwtChanged)
    Q_PROPERTY(bool touchpadTapAndDrag READ touchpadTapAndDrag WRITE setTouchpadTapAndDrag NOTIFY touchpadTapAndDragChanged)
    Q_PROPERTY(bool touchpadClickfinger READ touchpadClickfinger WRITE setTouchpadClickfinger NOTIFY touchpadClickfingerChanged)
    Q_PROPERTY(double touchpadScrollFactor READ touchpadScrollFactor WRITE setTouchpadScrollFactor NOTIFY touchpadScrollFactorChanged)
    Q_PROPERTY(double touchpadSensitivity READ touchpadSensitivity WRITE setTouchpadSensitivity NOTIFY touchpadSensitivityChanged)

public:
    explicit InputDeviceModel(QObject *parent = nullptr);

    static InputDeviceModel *create(QQmlEngine *, QJSEngine *);
    static InputDeviceModel *global();

    // Mouse
    double mouseSensitivity() const;
    void setMouseSensitivity(double s);

    QString mouseAccelProfile() const;
    void setMouseAccelProfile(const QString &profile);

    double mouseScrollFactor() const;
    void setMouseScrollFactor(double factor);

    bool mouseLeftHanded() const;
    void setMouseLeftHanded(bool left);

    bool mouseMiddleEmulation() const;
    void setMouseMiddleEmulation(bool emul);

    // Touchpad
    bool touchpadTapToClick() const;
    void setTouchpadTapToClick(bool tap);

    bool touchpadNaturalScroll() const;
    void setTouchpadNaturalScroll(bool nat);

    bool touchpadDwt() const;
    void setTouchpadDwt(bool dwt);

    bool touchpadTapAndDrag() const;
    void setTouchpadTapAndDrag(bool drag);

    bool touchpadClickfinger() const;
    void setTouchpadClickfinger(bool cf);

    double touchpadScrollFactor() const;
    void setTouchpadScrollFactor(double factor);

    double touchpadSensitivity() const;
    void setTouchpadSensitivity(double s);

    Q_INVOKABLE void resetMouseDefaults();
    Q_INVOKABLE void resetTouchpadDefaults();

signals:
    void mouseSensitivityChanged();
    void mouseAccelProfileChanged();
    void mouseScrollFactorChanged();
    void mouseLeftHandedChanged();
    void mouseMiddleEmulationChanged();

    void touchpadTapToClickChanged();
    void touchpadNaturalScrollChanged();
    void touchpadDwtChanged();
    void touchpadTapAndDragChanged();
    void touchpadClickfingerChanged();
    void touchpadScrollFactorChanged();
    void touchpadSensitivityChanged();

private:
    void loadFromStore();
    void sendKeyword(const QString &key, const QString &val);
    QStringList devicesMatching(const QString &category) const;
    void applyToDevices(const QString &category, const QString &key, const QVariant &value);

    SettingsStore *m_store = nullptr;
};

} // namespace gf
