#include "InputDeviceModel.h"
#include "HyprlandBackend.h"
#include "HyprlandRuntime.h"
#include "SettingsStore.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QProcess>

Q_LOGGING_CATEGORY(lcInputDevice, "quasar.inputdevice")

namespace gf {

static InputDeviceModel *s_inputInstance = nullptr;

InputDeviceModel::InputDeviceModel(QObject *parent)
    : QObject(parent)
    , m_store(SettingsStore::instance())
{
    s_inputInstance = this;
    loadFromStore();

    if (m_store) {
        connect(m_store, &SettingsStore::changed, this, [this](const QString &path) {
            if (path.startsWith(QLatin1String("input.mouse.")) ||
                path.startsWith(QLatin1String("input.touchpad."))) {
                loadFromStore();
            }
        });
    }
}

InputDeviceModel *InputDeviceModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

InputDeviceModel *InputDeviceModel::global()
{
    if (!s_inputInstance)
        s_inputInstance = new InputDeviceModel();
    return s_inputInstance;
}

void InputDeviceModel::loadFromStore()
{
    emit mouseSensitivityChanged();
    emit mouseAccelProfileChanged();
    emit mouseScrollFactorChanged();
    emit mouseLeftHandedChanged();
    emit mouseMiddleEmulationChanged();

    emit touchpadTapToClickChanged();
    emit touchpadNaturalScrollChanged();
    emit touchpadDwtChanged();
    emit touchpadTapAndDragChanged();
    emit touchpadClickfingerChanged();
    emit touchpadScrollFactorChanged();
    emit touchpadSensitivityChanged();
}

void InputDeviceModel::sendKeyword(const QString &key, const QString &val)
{
    HyprlandBackend::sendKeyword(key, val);
}

QStringList InputDeviceModel::devicesMatching(const QString &category) const
{
    // `hyprctl devices -j` groups by kind; touchpads live among the mice and are
    // told apart by their name, exactly as libinput reports them.
    QProcess proc;
    proc.start(QStringLiteral("hyprctl"), {QStringLiteral("devices"), QStringLiteral("-j")});
    if (!proc.waitForFinished(1000))
        return {};

    const QJsonDocument doc = QJsonDocument::fromJson(proc.readAllStandardOutput());
    if (!doc.isObject())
        return {};

    QStringList names;
    const QJsonArray mice = doc.object().value(QStringLiteral("mice")).toArray();
    for (const QJsonValue &v : mice) {
        const QString name = v.toObject().value(QStringLiteral("name")).toString();
        const bool isTouchpad = name.contains(QLatin1String("touchpad"), Qt::CaseInsensitive)
                                || name.contains(QLatin1String("trackpad"), Qt::CaseInsensitive);
        if ((category == QLatin1String("touchpad")) == isTouchpad)
            names << name;
    }
    return names;
}

void InputDeviceModel::applyToDevices(const QString &category, const QString &key,
                                      const QVariant &value)
{
    const QStringList names = devicesMatching(category);
    if (names.isEmpty()) {
        qCWarning(lcInputDevice) << "no" << category << "device to apply" << key << "to";
        return;
    }
    for (const QString &name : names)
        HyprlandRuntime::applyDeviceOption(this, name, key, value);
}

// --- Mouse ---
double InputDeviceModel::mouseSensitivity() const
{
    return m_store ? m_store->value(QStringLiteral("input.mouse.sensitivity")).toDouble() : 0.0;
}

void InputDeviceModel::setMouseSensitivity(double s)
{
    if (mouseSensitivity() != s && m_store) {
        m_store->setValue(QStringLiteral("input.mouse.sensitivity"), s);
        sendKeyword(QStringLiteral("input:sensitivity"), QString::number(s, 'f', 2));
        emit mouseSensitivityChanged();
    }
}

QString InputDeviceModel::mouseAccelProfile() const
{
    return m_store ? m_store->value(QStringLiteral("input.mouse.accelProfile")).toString() : QStringLiteral("adaptive");
}

void InputDeviceModel::setMouseAccelProfile(const QString &profile)
{
    if (mouseAccelProfile() != profile && m_store) {
        m_store->setValue(QStringLiteral("input.mouse.accelProfile"), profile);
        sendKeyword(QStringLiteral("input:accel_profile"), profile);
        emit mouseAccelProfileChanged();
    }
}

double InputDeviceModel::mouseScrollFactor() const
{
    return m_store ? m_store->value(QStringLiteral("input.mouse.scrollFactor")).toDouble() : 1.0;
}

void InputDeviceModel::setMouseScrollFactor(double factor)
{
    if (mouseScrollFactor() != factor && m_store) {
        m_store->setValue(QStringLiteral("input.mouse.scrollFactor"), factor);
        sendKeyword(QStringLiteral("input:scroll_factor"), QString::number(factor, 'f', 2));
        emit mouseScrollFactorChanged();
    }
}

bool InputDeviceModel::mouseLeftHanded() const
{
    return m_store ? m_store->value(QStringLiteral("input.mouse.leftHanded")).toBool() : false;
}

void InputDeviceModel::setMouseLeftHanded(bool left)
{
    if (mouseLeftHanded() != left && m_store) {
        m_store->setValue(QStringLiteral("input.mouse.leftHanded"), left);
        sendKeyword(QStringLiteral("input:left_handed"), left ? QStringLiteral("true") : QStringLiteral("false"));
        emit mouseLeftHandedChanged();
    }
}

bool InputDeviceModel::mouseMiddleEmulation() const
{
    return m_store ? m_store->value(QStringLiteral("input.mouse.middleEmulation")).toBool() : false;
}

void InputDeviceModel::setMouseMiddleEmulation(bool emul)
{
    if (mouseMiddleEmulation() != emul && m_store) {
        m_store->setValue(QStringLiteral("input.mouse.middleEmulation"), emul);
        // Hyprland exposes middle-button emulation per device only.
        applyToDevices(QStringLiteral("mouse"), QStringLiteral("middle_button_emulation"), emul);
        emit mouseMiddleEmulationChanged();
    }
}

// --- Touchpad ---
bool InputDeviceModel::touchpadTapToClick() const
{
    return m_store ? m_store->value(QStringLiteral("input.touchpad.tapToClick")).toBool() : true;
}

void InputDeviceModel::setTouchpadTapToClick(bool tap)
{
    if (touchpadTapToClick() != tap && m_store) {
        m_store->setValue(QStringLiteral("input.touchpad.tapToClick"), tap);
        sendKeyword(QStringLiteral("input:touchpad:tap-to-click"), tap ? QStringLiteral("true") : QStringLiteral("false"));
        emit touchpadTapToClickChanged();
    }
}

bool InputDeviceModel::touchpadNaturalScroll() const
{
    return m_store ? m_store->value(QStringLiteral("input.touchpad.naturalScroll")).toBool() : true;
}

void InputDeviceModel::setTouchpadNaturalScroll(bool nat)
{
    if (touchpadNaturalScroll() != nat && m_store) {
        m_store->setValue(QStringLiteral("input.touchpad.naturalScroll"), nat);
        sendKeyword(QStringLiteral("input:touchpad:natural_scroll"), nat ? QStringLiteral("true") : QStringLiteral("false"));
        emit touchpadNaturalScrollChanged();
    }
}

bool InputDeviceModel::touchpadDwt() const
{
    return m_store ? m_store->value(QStringLiteral("input.touchpad.disableWhileTyping")).toBool() : true;
}

void InputDeviceModel::setTouchpadDwt(bool dwt)
{
    if (touchpadDwt() != dwt && m_store) {
        m_store->setValue(QStringLiteral("input.touchpad.disableWhileTyping"), dwt);
        sendKeyword(QStringLiteral("input:touchpad:dwt"), dwt ? QStringLiteral("true") : QStringLiteral("false"));
        emit touchpadDwtChanged();
    }
}

bool InputDeviceModel::touchpadTapAndDrag() const
{
    return m_store ? m_store->value(QStringLiteral("input.touchpad.tapAndDrag")).toBool() : true;
}

void InputDeviceModel::setTouchpadTapAndDrag(bool drag)
{
    if (touchpadTapAndDrag() != drag && m_store) {
        m_store->setValue(QStringLiteral("input.touchpad.tapAndDrag"), drag);
        sendKeyword(QStringLiteral("input:touchpad:tap-and-drag"), drag ? QStringLiteral("true") : QStringLiteral("false"));
        emit touchpadTapAndDragChanged();
    }
}

bool InputDeviceModel::touchpadClickfinger() const
{
    return m_store ? m_store->value(QStringLiteral("input.touchpad.clickfinger")).toBool() : true;
}

void InputDeviceModel::setTouchpadClickfinger(bool cf)
{
    if (touchpadClickfinger() != cf && m_store) {
        m_store->setValue(QStringLiteral("input.touchpad.clickfinger"), cf);
        sendKeyword(QStringLiteral("input:touchpad:clickfinger_behavior"), cf ? QStringLiteral("true") : QStringLiteral("false"));
        emit touchpadClickfingerChanged();
    }
}

double InputDeviceModel::touchpadScrollFactor() const
{
    return m_store ? m_store->value(QStringLiteral("input.touchpad.scrollFactor")).toDouble() : 1.0;
}

void InputDeviceModel::setTouchpadScrollFactor(double factor)
{
    if (touchpadScrollFactor() != factor && m_store) {
        m_store->setValue(QStringLiteral("input.touchpad.scrollFactor"), factor);
        sendKeyword(QStringLiteral("input:touchpad:scroll_factor"), QString::number(factor, 'f', 2));
        emit touchpadScrollFactorChanged();
    }
}

double InputDeviceModel::touchpadSensitivity() const
{
    return m_store ? m_store->value(QStringLiteral("input.touchpad.sensitivity")).toDouble() : 0.0;
}

void InputDeviceModel::setTouchpadSensitivity(double s)
{
    if (touchpadSensitivity() != s && m_store) {
        m_store->setValue(QStringLiteral("input.touchpad.sensitivity"), s);
        // There is no input:touchpad:sensitivity -- pointer speed is a device
        // property, so it has to be addressed by device name.
        applyToDevices(QStringLiteral("touchpad"), QStringLiteral("sensitivity"), s);
        emit touchpadSensitivityChanged();
    }
}

void InputDeviceModel::resetMouseDefaults()
{
    setMouseSensitivity(0.0);
    setMouseAccelProfile(QStringLiteral("adaptive"));
    setMouseScrollFactor(1.0);
    setMouseLeftHanded(false);
    setMouseMiddleEmulation(false);
}

void InputDeviceModel::resetTouchpadDefaults()
{
    setTouchpadTapToClick(true);
    setTouchpadNaturalScroll(true);
    setTouchpadDwt(true);
    setTouchpadTapAndDrag(true);
    setTouchpadClickfinger(true);
    setTouchpadScrollFactor(1.0);
    setTouchpadSensitivity(0.0);
}

} // namespace gf
