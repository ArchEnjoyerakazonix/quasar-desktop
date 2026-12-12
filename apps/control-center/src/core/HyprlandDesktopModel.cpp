#include "HyprlandDesktopModel.h"
#include "SettingsStore.h"
#include "HyprlandBackend.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QDir>
#include <QFile>
#include <QSaveFile>
#include <QTextStream>
#include <QLoggingCategory>

Q_LOGGING_CATEGORY(lcHyprDesktop, "quasar.hyprland.desktop")

namespace gf {

static HyprlandDesktopModel *s_instance = nullptr;

HyprlandDesktopModel::HyprlandDesktopModel(QObject *parent)
    : QObject(parent)
    , m_store(SettingsStore::instance())
{
    s_instance = this;
    loadFromStore();

    if (m_store) {
        connect(m_store, &SettingsStore::changed, this, [this](const QString &path) {
            if (path.startsWith(QLatin1String("desktop.workspaces.")) ||
                path.startsWith(QLatin1String("windowManager.")) ||
                path.startsWith(QLatin1String("desktop.rules.")) ||
                path.startsWith(QLatin1String("desktop.gestures."))) {
                loadFromStore();
            }
        });
    }
}

HyprlandDesktopModel *HyprlandDesktopModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

HyprlandDesktopModel *HyprlandDesktopModel::global()
{
    if (!s_instance)
        s_instance = new HyprlandDesktopModel();
    return s_instance;
}

void HyprlandDesktopModel::loadFromStore()
{
    emit workspaceModeChanged();
    emit workspaceCountChanged();
    emit perMonitorWorkspacesChanged();
    emit scratchpadEnabledChanged();
    emit cycleWorkspacesChanged();
    emit availableMonitorsChanged();

    emit layoutChanged();
    emit gapsInChanged();
    emit gapsOutChanged();
    emit borderSizeChanged();
    emit followMouseChanged();
    emit preserveSplitChanged();
    emit smartSplitChanged();
    emit floatOnTopChanged();

    emit rulesChanged();

    emit workspaceSwipeChanged();
    emit swipeFingersChanged();
    emit swipeDistanceChanged();
    emit swipeInvertChanged();
    emit pinchOverviewChanged();
}

void HyprlandDesktopModel::sendKeyword(const QString &key, const QString &val)
{
    HyprlandBackend::sendKeyword(key, val);
}

// --- Workspaces ---
QString HyprlandDesktopModel::workspaceMode() const
{
    return m_store ? m_store->value(QStringLiteral("desktop.workspaces.mode")).toString() : QStringLiteral("dynamic");
}

void HyprlandDesktopModel::setWorkspaceMode(const QString &mode)
{
    if (workspaceMode() != mode && m_store) {
        m_store->setValue(QStringLiteral("desktop.workspaces.mode"), mode);
        emit workspaceModeChanged();
    }
}

int HyprlandDesktopModel::workspaceCount() const
{
    return m_store ? m_store->value(QStringLiteral("desktop.workspaces.count")).toInt() : 5;
}

void HyprlandDesktopModel::setWorkspaceCount(int count)
{
    if (workspaceCount() != count && m_store) {
        const int bounded = qBound(1, count, 10);
        m_store->setValue(QStringLiteral("desktop.workspaces.count"), bounded);
        // The bar draws the workspace pills, and it reads its own key. Without
        // this mirror the count was stored and nothing on screen changed.
        m_store->setValue(QStringLiteral("appearance.sidebar.workspacesCount"), bounded);
        emit workspaceCountChanged();
    }
}

bool HyprlandDesktopModel::perMonitorWorkspaces() const
{
    return m_store ? m_store->value(QStringLiteral("desktop.workspaces.perMonitor")).toBool() : false;
}

void HyprlandDesktopModel::setPerMonitorWorkspaces(bool enabled)
{
    if (perMonitorWorkspaces() != enabled && m_store) {
        m_store->setValue(QStringLiteral("desktop.workspaces.perMonitor"), enabled);
        emit perMonitorWorkspacesChanged();
    }
}

bool HyprlandDesktopModel::scratchpadEnabled() const
{
    return m_store ? m_store->value(QStringLiteral("desktop.workspaces.scratchpad")).toBool() : true;
}

void HyprlandDesktopModel::setScratchpadEnabled(bool enabled)
{
    if (scratchpadEnabled() != enabled && m_store) {
        m_store->setValue(QStringLiteral("desktop.workspaces.scratchpad"), enabled);
        emit scratchpadEnabledChanged();
    }
}

bool HyprlandDesktopModel::cycleWorkspaces() const
{
    return m_store ? m_store->value(QStringLiteral("desktop.workspaces.cycle")).toBool() : true;
}

void HyprlandDesktopModel::setCycleWorkspaces(bool enabled)
{
    if (cycleWorkspaces() != enabled && m_store) {
        m_store->setValue(QStringLiteral("desktop.workspaces.cycle"), enabled);
        emit cycleWorkspacesChanged();
    }
}

QStringList HyprlandDesktopModel::availableMonitors() const
{
    return HyprlandBackend::monitors();
}

// --- Tiling & Layout ---
QString HyprlandDesktopModel::layout() const
{
    return m_store ? m_store->value(QStringLiteral("windowManager.layout")).toString() : QStringLiteral("dwindle");
}

void HyprlandDesktopModel::setLayout(const QString &l)
{
    if (layout() != l && m_store) {
        m_store->setValue(QStringLiteral("windowManager.layout"), l);
        sendKeyword(QStringLiteral("general:layout"), l);
        emit layoutChanged();
    }
}

int HyprlandDesktopModel::gapsIn() const
{
    return m_store ? m_store->value(QStringLiteral("windowManager.gapsIn")).toInt() : 6;
}

void HyprlandDesktopModel::setGapsIn(int gaps)
{
    if (gapsIn() != gaps && m_store) {
        m_store->setValue(QStringLiteral("windowManager.gapsIn"), gaps);
        sendKeyword(QStringLiteral("general:gaps_in"), QString::number(gaps));
        emit gapsInChanged();
    }
}

int HyprlandDesktopModel::gapsOut() const
{
    return m_store ? m_store->value(QStringLiteral("windowManager.gapsOut")).toInt() : 12;
}

void HyprlandDesktopModel::setGapsOut(int gaps)
{
    if (gapsOut() != gaps && m_store) {
        m_store->setValue(QStringLiteral("windowManager.gapsOut"), gaps);
        sendKeyword(QStringLiteral("general:gaps_out"), QString::number(gaps));
        emit gapsOutChanged();
    }
}

int HyprlandDesktopModel::borderSize() const
{
    return m_store ? m_store->value(QStringLiteral("windowManager.borderSize")).toInt() : 2;
}

void HyprlandDesktopModel::setBorderSize(int size)
{
    if (borderSize() != size && m_store) {
        m_store->setValue(QStringLiteral("windowManager.borderSize"), size);
        sendKeyword(QStringLiteral("general:border_size"), QString::number(size));
        emit borderSizeChanged();
    }
}

int HyprlandDesktopModel::followMouse() const
{
    return m_store ? m_store->value(QStringLiteral("windowManager.tiling.followMouse")).toInt() : 1;
}

void HyprlandDesktopModel::setFollowMouse(int mode)
{
    if (followMouse() != mode && m_store) {
        m_store->setValue(QStringLiteral("windowManager.tiling.followMouse"), mode);
        sendKeyword(QStringLiteral("input:follow_mouse"), QString::number(mode));
        emit followMouseChanged();
    }
}

bool HyprlandDesktopModel::preserveSplit() const
{
    return m_store ? m_store->value(QStringLiteral("windowManager.tiling.preserveSplit")).toBool() : true;
}

void HyprlandDesktopModel::setPreserveSplit(bool preserve)
{
    if (preserveSplit() != preserve && m_store) {
        m_store->setValue(QStringLiteral("windowManager.tiling.preserveSplit"), preserve);
        sendKeyword(QStringLiteral("dwindle:preserve_split"), preserve ? QStringLiteral("true") : QStringLiteral("false"));
        emit preserveSplitChanged();
    }
}

bool HyprlandDesktopModel::smartSplit() const
{
    return m_store ? m_store->value(QStringLiteral("windowManager.tiling.smartSplit")).toBool() : false;
}

void HyprlandDesktopModel::setSmartSplit(bool smart)
{
    if (smartSplit() != smart && m_store) {
        m_store->setValue(QStringLiteral("windowManager.tiling.smartSplit"), smart);
        sendKeyword(QStringLiteral("dwindle:smart_split"), smart ? QStringLiteral("true") : QStringLiteral("false"));
        emit smartSplitChanged();
    }
}

bool HyprlandDesktopModel::floatOnTop() const
{
    return m_store ? m_store->value(QStringLiteral("windowManager.tiling.floatOnTop")).toBool() : true;
}

void HyprlandDesktopModel::setFloatOnTop(bool onTop)
{
    if (floatOnTop() != onTop && m_store) {
        m_store->setValue(QStringLiteral("windowManager.tiling.floatOnTop"), onTop);
        emit floatOnTopChanged();
    }
}

// --- Rules ---
QVariantList HyprlandDesktopModel::rules() const
{
    if (!m_store) return {};
    QVariant val = m_store->value(QStringLiteral("desktop.rules.list"));
    if (val.canConvert<QVariantList>()) {
        return val.toList();
    }
    return {};
}

void HyprlandDesktopModel::addRule(const QString &action, const QString &criteria, const QString &value)
{
    if (!m_store) return;
    QVariantList current = rules();
    QVariantMap newRule;
    newRule[QStringLiteral("action")] = action;
    newRule[QStringLiteral("criteria")] = criteria;
    newRule[QStringLiteral("value")] = value;

    HyprlandBackend::sendWindowRule(action, criteria, value);

    current.append(newRule);
    m_store->setValue(QStringLiteral("desktop.rules.list"), current);
    emit rulesChanged();
}

void HyprlandDesktopModel::removeRule(int index)
{
    if (!m_store) return;
    QVariantList current = rules();
    if (index >= 0 && index < current.size()) {
        current.removeAt(index);
        m_store->setValue(QStringLiteral("desktop.rules.list"), current);
        emit rulesChanged();
    }
}

QVariantMap HyprlandDesktopModel::inspectActiveWindow()
{
    QProcess process;
    process.start(QStringLiteral("hyprctl"), {QStringLiteral("-j"), QStringLiteral("activewindow")});
    if (!process.waitForFinished(1000))
        return {};

    const QJsonObject obj = QJsonDocument::fromJson(process.readAllStandardOutput()).object();
    QVariantMap result;
    result[QStringLiteral("title")] = obj.value(QStringLiteral("title")).toString();
    result[QStringLiteral("class")] = obj.value(QStringLiteral("class")).toString();
    result[QStringLiteral("initialClass")] = obj.value(QStringLiteral("initialClass")).toString();
    result[QStringLiteral("initialTitle")] = obj.value(QStringLiteral("initialTitle")).toString();
    result[QStringLiteral("xwayland")] = obj.value(QStringLiteral("xwayland")).toBool();
    result[QStringLiteral("floating")] = obj.value(QStringLiteral("floating")).toBool();
    return result;
}

QVariantList HyprlandDesktopModel::activeClients()
{
    QProcess process;
    process.start(QStringLiteral("hyprctl"), {QStringLiteral("-j"), QStringLiteral("clients")});
    if (!process.waitForFinished(1000))
        return {};

    const QJsonArray arr = QJsonDocument::fromJson(process.readAllStandardOutput()).array();
    QVariantList list;
    for (const QJsonValue &v : arr) {
        const QJsonObject o = v.toObject();
        QVariantMap m;
        m[QStringLiteral("title")] = o.value(QStringLiteral("title")).toString();
        m[QStringLiteral("class")] = o.value(QStringLiteral("class")).toString();
        m[QStringLiteral("workspace")] = o.value(QStringLiteral("workspace")).toObject().value(QStringLiteral("name")).toString();
        list.append(m);
    }
    return list;
}

// --- Gestures ---
bool HyprlandDesktopModel::workspaceSwipe() const
{
    if (!m_store) return true;
    QVariant val = m_store->value(QStringLiteral("desktop.gestures.workspaceSwipe"));
    return val.isValid() ? val.toBool() : true;
}

void HyprlandDesktopModel::persistGesturesToLua()
{
    const QString home = QDir::homePath();
    const QString luaPath = home + QStringLiteral("/.config/hypr/custom/quasar-gestures.lua");

    const bool swipe = workspaceSwipe();
    const int fingers = swipeFingers();
    const int dist = swipeDistance();
    const bool invert = swipeInvert();
    const bool pinch = pinchOverview();

    QString out;
    QTextStream s(&out);
    s << "-- Quasar Control Center — generated gestures config\n"
      << "-- Do not edit manually; changes will be overwritten.\n\n"
      << "hl.config({\n"
      << "    gestures = {\n"
      << "        workspace_swipe_distance = " << (dist > 0 ? dist : 300) << ",\n"
      << "        workspace_swipe_invert = " << (invert ? "true" : "false") << ",\n"
      << "    },\n"
      << "})\n\n";

    if (swipe) {
        s << "hl.gesture({\n"
          << "    fingers = " << fingers << ",\n"
          << "    direction = \"horizontal\",\n"
          << "    action = \"workspace\",\n"
          << "})\n";
    }

    if (pinch) {
        s << "hl.gesture({\n"
          << "    fingers = 3,\n"
          << "    direction = \"pinchin\",\n"
          << "    action = function()\n"
          << "        hl.dispatch(hl.dsp.global(\"quickshell:overviewWorkspacesToggle\"))\n"
          << "    end,\n"
          << "})\n"
          << "hl.gesture({\n"
          << "    fingers = 4,\n"
          << "    direction = \"pinchin\",\n"
          << "    action = function()\n"
          << "        hl.dispatch(hl.dsp.global(\"quickshell:overviewWorkspacesToggle\"))\n"
          << "    end,\n"
          << "})\n";
    }

    QDir().mkpath(QFileInfo(luaPath).absolutePath());
    QSaveFile file(luaPath);
    if (file.open(QIODevice::WriteOnly | QIODevice::Text)) {
        QTextStream(&file) << out;
        file.commit();
    }

    // Dynamic runtime update via reload so gestures table is cleanly reconstructed
    QProcess::startDetached(QStringLiteral("hyprctl"), {QStringLiteral("reload")});
}

void HyprlandDesktopModel::setWorkspaceSwipe(bool enabled)
{
    if (workspaceSwipe() != enabled && m_store) {
        m_store->setValue(QStringLiteral("desktop.gestures.workspaceSwipe"), enabled);
        persistGesturesToLua();
        emit workspaceSwipeChanged();
    }
}

int HyprlandDesktopModel::swipeFingers() const
{
    if (!m_store) return 3;
    int val = m_store->value(QStringLiteral("desktop.gestures.swipeFingers")).toInt();
    return (val >= 3 && val <= 4) ? val : 3;
}

void HyprlandDesktopModel::setSwipeFingers(int fingers)
{
    if (swipeFingers() != fingers && m_store) {
        m_store->setValue(QStringLiteral("desktop.gestures.swipeFingers"), qBound(3, fingers, 4));
        persistGesturesToLua();
        emit swipeFingersChanged();
    }
}

int HyprlandDesktopModel::swipeDistance() const
{
    if (!m_store) return 300;
    int val = m_store->value(QStringLiteral("desktop.gestures.swipeDistance")).toInt();
    return val > 0 ? val : 300;
}

void HyprlandDesktopModel::setSwipeDistance(int distance)
{
    if (swipeDistance() != distance && m_store) {
        m_store->setValue(QStringLiteral("desktop.gestures.swipeDistance"), distance);
        persistGesturesToLua();
        emit swipeDistanceChanged();
    }
}

bool HyprlandDesktopModel::swipeInvert() const
{
    return m_store ? m_store->value(QStringLiteral("desktop.gestures.swipeInvert")).toBool() : false;
}

void HyprlandDesktopModel::setSwipeInvert(bool invert)
{
    if (swipeInvert() != invert && m_store) {
        m_store->setValue(QStringLiteral("desktop.gestures.swipeInvert"), invert);
        persistGesturesToLua();
        emit swipeInvertChanged();
    }
}

bool HyprlandDesktopModel::pinchOverview() const
{
    if (!m_store) return true;
    QVariant val = m_store->value(QStringLiteral("desktop.gestures.pinchOverview"));
    return val.isValid() ? val.toBool() : true;
}

void HyprlandDesktopModel::setPinchOverview(bool pinch)
{
    if (pinchOverview() != pinch && m_store) {
        m_store->setValue(QStringLiteral("desktop.gestures.pinchOverview"), pinch);
        persistGesturesToLua();
        emit pinchOverviewChanged();
    }
}

void HyprlandDesktopModel::resetToDefaults()
{
    setWorkspaceMode(QStringLiteral("dynamic"));
    setWorkspaceCount(5);
    setPerMonitorWorkspaces(false);
    setScratchpadEnabled(true);
    setCycleWorkspaces(true);

    setLayout(QStringLiteral("dwindle"));
    setGapsIn(6);
    setGapsOut(12);
    setBorderSize(2);
    setFollowMouse(1);
    setPreserveSplit(true);
    setSmartSplit(false);
    setFloatOnTop(true);

    setWorkspaceSwipe(true);
    setSwipeFingers(3);
    setSwipeDistance(300);
    setSwipeInvert(false);
    setPinchOverview(true);
}

} // namespace gf
