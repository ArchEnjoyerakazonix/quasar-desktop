#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>

namespace gf {

class SettingsStore;

/**
 * HyprlandDesktopModel — C++ QML Singleton managing:
 * 1. Workspaces (dynamic vs fixed, per-monitor mapping, scratchpad)
 * 2. Tiling & layout (dwindle/master, gaps, borders, follow-mouse)
 * 3. Window rules (windowrulev2 AST, active window picker, safe isolated persistence)
 * 4. Gestures (touchpad workspace swipe, pinch to overview)
 */
class HyprlandDesktopModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    // --- Workspaces ---
    Q_PROPERTY(QString workspaceMode READ workspaceMode WRITE setWorkspaceMode NOTIFY workspaceModeChanged)
    Q_PROPERTY(int workspaceCount READ workspaceCount WRITE setWorkspaceCount NOTIFY workspaceCountChanged)
    Q_PROPERTY(bool perMonitorWorkspaces READ perMonitorWorkspaces WRITE setPerMonitorWorkspaces NOTIFY perMonitorWorkspacesChanged)
    Q_PROPERTY(bool scratchpadEnabled READ scratchpadEnabled WRITE setScratchpadEnabled NOTIFY scratchpadEnabledChanged)
    Q_PROPERTY(bool cycleWorkspaces READ cycleWorkspaces WRITE setCycleWorkspaces NOTIFY cycleWorkspacesChanged)
    Q_PROPERTY(QStringList availableMonitors READ availableMonitors NOTIFY availableMonitorsChanged)

    // --- Tiling & Layout ---
    Q_PROPERTY(QString layout READ layout WRITE setLayout NOTIFY layoutChanged)
    Q_PROPERTY(int gapsIn READ gapsIn WRITE setGapsIn NOTIFY gapsInChanged)
    Q_PROPERTY(int gapsOut READ gapsOut WRITE setGapsOut NOTIFY gapsOutChanged)
    Q_PROPERTY(int borderSize READ borderSize WRITE setBorderSize NOTIFY borderSizeChanged)
    Q_PROPERTY(int followMouse READ followMouse WRITE setFollowMouse NOTIFY followMouseChanged)
    Q_PROPERTY(bool preserveSplit READ preserveSplit WRITE setPreserveSplit NOTIFY preserveSplitChanged)
    Q_PROPERTY(bool smartSplit READ smartSplit WRITE setSmartSplit NOTIFY smartSplitChanged)
    Q_PROPERTY(bool floatOnTop READ floatOnTop WRITE setFloatOnTop NOTIFY floatOnTopChanged)

    // --- Window Rules ---
    Q_PROPERTY(QVariantList rules READ rules NOTIFY rulesChanged)

    // --- Gestures ---
    Q_PROPERTY(bool workspaceSwipe READ workspaceSwipe WRITE setWorkspaceSwipe NOTIFY workspaceSwipeChanged)
    Q_PROPERTY(int swipeFingers READ swipeFingers WRITE setSwipeFingers NOTIFY swipeFingersChanged)
    Q_PROPERTY(int swipeDistance READ swipeDistance WRITE setSwipeDistance NOTIFY swipeDistanceChanged)
    Q_PROPERTY(bool swipeInvert READ swipeInvert WRITE setSwipeInvert NOTIFY swipeInvertChanged)
    Q_PROPERTY(bool pinchOverview READ pinchOverview WRITE setPinchOverview NOTIFY pinchOverviewChanged)

public:
    explicit HyprlandDesktopModel(QObject *parent = nullptr);

    static HyprlandDesktopModel *create(QQmlEngine *, QJSEngine *);
    static HyprlandDesktopModel *global();

    // Workspaces
    QString workspaceMode() const;
    void setWorkspaceMode(const QString &mode);

    int workspaceCount() const;
    void setWorkspaceCount(int count);

    bool perMonitorWorkspaces() const;
    void setPerMonitorWorkspaces(bool enabled);

    bool scratchpadEnabled() const;
    void setScratchpadEnabled(bool enabled);

    bool cycleWorkspaces() const;
    void setCycleWorkspaces(bool enabled);

    QStringList availableMonitors() const;

    // Tiling
    QString layout() const;
    void setLayout(const QString &l);

    int gapsIn() const;
    void setGapsIn(int gaps);

    int gapsOut() const;
    void setGapsOut(int gaps);

    int borderSize() const;
    void setBorderSize(int size);

    int followMouse() const;
    void setFollowMouse(int mode);

    bool preserveSplit() const;
    void setPreserveSplit(bool preserve);

    bool smartSplit() const;
    void setSmartSplit(bool smart);

    bool floatOnTop() const;
    void setFloatOnTop(bool onTop);

    // Rules
    QVariantList rules() const;
    Q_INVOKABLE void addRule(const QString &action, const QString &criteria, const QString &value = QString());
    Q_INVOKABLE void removeRule(int index);
    Q_INVOKABLE QVariantMap inspectActiveWindow();
    Q_INVOKABLE QVariantList activeClients();

    // Gestures
    bool workspaceSwipe() const;
    void setWorkspaceSwipe(bool enabled);

    int swipeFingers() const;
    void setSwipeFingers(int fingers);

    int swipeDistance() const;
    void setSwipeDistance(int distance);

    bool swipeInvert() const;
    void setSwipeInvert(bool invert);

    bool pinchOverview() const;
    void setPinchOverview(bool pinch);

    void persistGesturesToLua();

    Q_INVOKABLE void resetToDefaults();

signals:
    void workspaceModeChanged();
    void workspaceCountChanged();
    void perMonitorWorkspacesChanged();
    void scratchpadEnabledChanged();
    void cycleWorkspacesChanged();
    void availableMonitorsChanged();

    void layoutChanged();
    void gapsInChanged();
    void gapsOutChanged();
    void borderSizeChanged();
    void followMouseChanged();
    void preserveSplitChanged();
    void smartSplitChanged();
    void floatOnTopChanged();

    void rulesChanged();

    void workspaceSwipeChanged();
    void swipeFingersChanged();
    void swipeDistanceChanged();
    void swipeInvertChanged();
    void pinchOverviewChanged();

private:
    void loadFromStore();
    void sendKeyword(const QString &key, const QString &val);

    SettingsStore *m_store = nullptr;
};

} // namespace gf
