import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    // Shared state for every taskbar sub-page: the bindings, the derived values
    // and the live preview live here once, so the sub-pages only carry the rows
    // that belong to them.

    // ---- settings bindings -------------------------------------------------
    SettingsValue { id: barPositionVal; path: "appearance.sidebar.position" }
    SettingsValue { id: barAutohideVal; path: "appearance.sidebar.autohide" }
    SettingsValue { id: barHeightVal; path: "appearance.sidebar.height" }
    SettingsValue { id: sidebarColorMode; path: "appearance.sidebar.colorMode" }
    SettingsValue { id: sidebarCustomColor; path: "appearance.sidebar.customColor" }
    SettingsValue { id: sidebarWidgetColorMode; path: "appearance.sidebar.widgetColorMode" }
    SettingsValue { id: sidebarWidgetColor; path: "appearance.sidebar.widgetColor" }
    SettingsValue { id: sidebarOpacity; path: "appearance.sidebar.opacity" }
    SettingsValue { id: sidebarBorder; path: "appearance.sidebar.border" }
    SettingsValue { id: sidebarWidgetFrames; path: "appearance.sidebar.widgetFrames" }
    SettingsValue { id: sidebarWidgetRadius; path: "appearance.sidebar.widgetRadius" }
    SettingsValue { id: sidebarDockRoundIcons; path: "appearance.sidebar.dockRoundIcons" }
    SettingsValue { id: sidebarTextColorMode; path: "appearance.sidebar.textColorMode" }
    SettingsValue { id: sidebarTextColor; path: "appearance.sidebar.textColor" }
    SettingsValue { id: barModulesVal; path: "appearance.sidebar.modules" }
    SettingsValue { id: barPinnedAppsVal; path: "appearance.sidebar.pinnedApps" }
    SettingsValue { id: barWorkspacesCountVal; path: "appearance.sidebar.workspacesCount" }
    SettingsValue { id: barTelemetryModulesVal; path: "appearance.sidebar.telemetryModules" }
    SettingsValue { id: barShowDividersVal; path: "appearance.sidebar.showDividers" }
    SettingsValue { id: barShowWindowContentVal; path: "appearance.sidebar.showWindowContent" }
    SettingsValue { id: barWindowTitleWidthVal; path: "appearance.sidebar.windowTitleWidth" }
    SettingsValue { id: barShowTaskViewVal; path: "appearance.sidebar.showTaskView" }
    SettingsValue { id: barShowRunningAppsVal; path: "appearance.sidebar.showRunningApps" }
    SettingsValue { id: barShowPinnedAppsVal; path: "appearance.sidebar.showPinnedApps" }
    SettingsValue { id: barBackgroundModeVal; path: "appearance.sidebar.backgroundMode" }

    readonly property string currentPosition: barPositionVal.value || "top"
    readonly property string currentAutohide: barAutohideVal.value || "none"
    readonly property int currentHeight: (barHeightVal.value !== undefined && barHeightVal.value !== null) ? barHeightVal.value : 36
    readonly property string currentBackgroundMode: barBackgroundModeVal.value || "glass"
    readonly property string currentColorMode: sidebarColorMode.value || "default"
    readonly property string currentCustomColor: sidebarCustomColor.value || "#0a130c"
    readonly property color previewBgColor: {
        if (currentColorMode === "accent") return Theme.primaryContainer
        if (currentColorMode === "custom") return currentCustomColor
        return "#0a130c"
    }
    readonly property string currentWidgetColorMode: sidebarWidgetColorMode.value || "default"
    readonly property string currentWidgetColor: sidebarWidgetColor.value || "#8da877"
    readonly property color previewWidgetColor: {
        if (currentWidgetColorMode === "accent") return Theme.primary
        if (currentWidgetColorMode === "custom") return currentWidgetColor
        return "#8da877"
    }
    readonly property int currentOpacity: (sidebarOpacity.value !== undefined) ? sidebarOpacity.value : 100
    readonly property bool currentBorder: (sidebarBorder.value !== undefined) ? sidebarBorder.value : true
    readonly property bool currentWidgetFrames: (sidebarWidgetFrames.value !== undefined) ? sidebarWidgetFrames.value : true
    readonly property int currentWidgetRadius: (sidebarWidgetRadius.value !== undefined && sidebarWidgetRadius.value !== null) ? sidebarWidgetRadius.value : 4
    readonly property bool currentDockRoundIcons: Boolean(sidebarDockRoundIcons.value)
    readonly property string currentTextColorMode: sidebarTextColorMode.value || "auto"
    readonly property string currentTextColor: sidebarTextColor.value || "#ffffff"
    readonly property var defaultModules: ["workspaces", "menus", "audiobook", "windowTitle", "media", "telemetry", "pinnedApps", "launcher"]
    readonly property var currentModules: (barModulesVal.value !== undefined && barModulesVal.value !== null) ? barModulesVal.value : defaultModules
    readonly property var defaultPinnedApps: ["kitty", "zen-browser", "dolphin", "telegram-desktop"]
    readonly property var currentPinnedApps: (barPinnedAppsVal.value !== undefined && barPinnedAppsVal.value !== null) ? barPinnedAppsVal.value : defaultPinnedApps
    readonly property int currentWorkspacesCount: (barWorkspacesCountVal.value !== undefined && barWorkspacesCountVal.value !== null) ? Math.max(1, Math.min(9, barWorkspacesCountVal.value)) : 5
    readonly property var defaultTelemetryModules: ["cpu", "temp", "ram", "swap", "volume", "network", "brightness", "battery", "clock"]
    readonly property var currentTelemetryModules: (barTelemetryModulesVal.value !== undefined && barTelemetryModulesVal.value !== null) ? barTelemetryModulesVal.value : defaultTelemetryModules
    readonly property bool currentShowDividers: (barShowDividersVal.value !== undefined && barShowDividersVal.value !== null) ? barShowDividersVal.value : true
    readonly property bool currentShowWindowContent: (barShowWindowContentVal.value !== undefined && barShowWindowContentVal.value !== null) ? barShowWindowContentVal.value : true
    readonly property int currentWindowTitleWidth: (barWindowTitleWidthVal.value !== undefined && barWindowTitleWidthVal.value !== null) ? Math.max(80, Math.min(1600, barWindowTitleWidthVal.value)) : 280
    readonly property bool currentShowTaskView: (barShowTaskViewVal.value !== undefined && barShowTaskViewVal.value !== null) ? barShowTaskViewVal.value : true
    readonly property bool currentShowRunningApps: (barShowRunningAppsVal.value !== undefined && barShowRunningAppsVal.value !== null) ? barShowRunningAppsVal.value : true
    readonly property bool currentShowPinnedApps: (barShowPinnedAppsVal.value !== undefined && barShowPinnedAppsVal.value !== null) ? barShowPinnedAppsVal.value : true

    function isTelemetryActive(modId) {
        if (!currentTelemetryModules) return true;
        return currentTelemetryModules.indexOf(modId) !== -1;
    }

    function toggleTelemetryModule(modId, enabled) {
        let list = currentTelemetryModules ? Array.from(currentTelemetryModules) : defaultTelemetryModules.slice();
        let idx = list.indexOf(modId);
        let wantEnable = (enabled !== undefined) ? enabled : (idx === -1);
        if (wantEnable && idx === -1) {
            let defaultIdx = defaultTelemetryModules.indexOf(modId);
            if (defaultIdx !== -1) {
                let insertAt = list.length;
                for (let i = 0; i < list.length; i++) {
                    if (defaultTelemetryModules.indexOf(list[i]) > defaultIdx) {
                        insertAt = i;
                        break;
                    }
                }
                list.splice(insertAt, 0, modId);
            } else {
                list.push(modId);
            }
        } else if (!wantEnable && idx !== -1) {
            list.splice(idx, 1);
        }
        Settings.setValue("appearance.sidebar.telemetryModules", list);
    }

    function isModuleActive(modId) {
        if (!currentModules) return true;
        return currentModules.indexOf(modId) !== -1;
    }

    function toggleModule(modId, enabled) {
        let list = currentModules ? Array.from(currentModules) : defaultModules.slice();
        let idx = list.indexOf(modId);
        let wantEnable = (enabled !== undefined) ? enabled : (idx === -1);
        if (wantEnable && idx === -1) {
            let defaultIdx = defaultModules.indexOf(modId);
            if (defaultIdx !== -1) {
                let insertAt = list.length;
                for (let i = 0; i < list.length; i++) {
                    if (defaultModules.indexOf(list[i]) > defaultIdx) {
                        insertAt = i;
                        break;
                    }
                }
                list.splice(insertAt, 0, modId);
            } else {
                list.push(modId);
            }
        } else if (!wantEnable && idx !== -1) {
            list.splice(idx, 1);
        }
        Settings.setValue("appearance.sidebar.modules", list);
    }

    function togglePinnedApp(appId, enabled) {
        let list = currentPinnedApps ? Array.from(currentPinnedApps) : defaultPinnedApps.slice();
        let idx = list.indexOf(appId);
        let wantEnable = (enabled !== undefined) ? enabled : (idx === -1);
        if (wantEnable && idx === -1) {
            let defaultIdx = defaultPinnedApps.indexOf(appId);
            if (defaultIdx !== -1) {
                let insertAt = list.length;
                for (let i = 0; i < list.length; i++) {
                    if (defaultPinnedApps.indexOf(list[i]) > defaultIdx) {
                        insertAt = i;
                        break;
                    }
                }
                list.splice(insertAt, 0, appId);
            } else {
                list.push(appId);
            }
        } else if (!wantEnable && idx !== -1) {
            list.splice(idx, 1);
        }
        Settings.setValue("appearance.sidebar.pinnedApps", list);
    }

    function isAppPinned(appId) {
        return currentPinnedApps && currentPinnedApps.indexOf(appId) !== -1;
    }

    // =========================================================================
    // Live Interactive Desktop / Taskbar Preview
    // =========================================================================
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 180
        radius: Theme.radiusCard
        color: Theme.surfaceContainerLow
        border.width: 1
        border.color: Theme.outlineVariant
        clip: true

        Item {
            anchors.fill: parent
            anchors.margins: 14

            // Simulated Screen Canvas
            Rectangle {
                anchors.fill: parent
                radius: 8
                color: "#121915"
                border.width: 1
                border.color: Theme.outlineVariant
                clip: true

                // Window placeholder inside desktop
                Rectangle {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: currentPosition === "top" ? 10 : (currentPosition === "bottom" ? -10 : 0)
                    anchors.horizontalCenterOffset: currentPosition === "left" ? 12 : (currentPosition === "right" ? -12 : 0)
                    width: parent.width * 0.55
                    height: parent.height * 0.55
                    radius: 6
                    color: Theme.surfaceContainerHigh
                    border.width: 1
                    border.color: Theme.outlineVariant

                    RowLayout {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 20
                        anchors.margins: 6
                        spacing: 4

                        Rectangle { width: 8; height: 8; radius: 4; color: "#ff5f56" }
                        Rectangle { width: 8; height: 8; radius: 4; color: "#ffbd2e" }
                        Rectangle { width: 8; height: 8; radius: 4; color: "#27c93f" }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "Active Window"
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: 8
                            font.weight: Font.DemiBold
                        }
                        Item { Layout.fillWidth: true }
                    }
                }

                // Mini Primary Taskbar / Sidebar
                Rectangle {
                    id: miniDesktopBar
                    readonly property bool isVert: currentPosition === "left" || currentPosition === "right"
                    
                    anchors.top: currentPosition === "bottom" ? undefined : parent.top
                    anchors.bottom: currentPosition === "top" ? undefined : parent.bottom
                    anchors.left: currentPosition === "right" ? undefined : parent.left
                    anchors.right: currentPosition === "left" ? undefined : parent.right
                    anchors.margins: 4

                    height: isVert ? undefined : 26
                    width: isVert ? 34 : undefined

                    radius: 5
                    color: {
                        if (currentBackgroundMode === "transparent") return "transparent"
                        if (currentBackgroundMode === "solid") return page.previewBgColor
                        return Qt.alpha(page.previewBgColor, currentOpacity / 100.0)
                    }
                    border.width: (currentBackgroundMode === "transparent" || !currentBorder) ? 0 : 1
                    border.color: {
                        if (currentBackgroundMode === "transparent") return "transparent"
                        if (currentColorMode === "accent") return Theme.primary
                        if (currentColorMode === "custom") return Qt.lighter(currentCustomColor, 1.4)
                        return "#5b7754"
                    }
                    Behavior on color { ColorAnimation { duration: 180 } }
                    Behavior on border.color { ColorAnimation { duration: 180 } }

                    Behavior on anchors.margins { NumberAnimation { duration: 180 } }

                    RowLayout {
                        visible: !miniDesktopBar.isVert
                        anchors.fill: parent
                        anchors.leftMargin: 6
                        anchors.rightMargin: 6
                        spacing: 6

                        // Workspaces
                        Row {
                            visible: page.isModuleActive("workspaces")
                            spacing: 2
                            Layout.alignment: Qt.AlignVCenter
                            Repeater {
                                model: page.currentWorkspacesCount
                                delegate: Rectangle {
                                    required property int index
                                    width: 9
                                    height: 9
                                    radius: 2
                                    color: index === 0 ? page.previewWidgetColor : "#243427"
                                }
                            }
                        }

                        // Menus
                        Row {
                            visible: page.isModuleActive("menus")
                            spacing: 3
                            Layout.alignment: Qt.AlignVCenter
                            Rectangle { width: 22; height: 12; radius: 2; color: page.previewWidgetColor }
                            Rectangle { width: 26; height: 12; radius: 2; color: page.previewWidgetColor }
                        }

                        // Title
                        Text {
                            visible: page.isModuleActive("windowTitle")
                            text: "kitty[~]"
                            color: page.previewWidgetColor
                            font.pixelSize: 8
                            font.weight: Font.DemiBold
                            Layout.alignment: Qt.AlignVCenter
                        }

                        // Pinned Apps
                        Row {
                            visible: page.isModuleActive("pinnedApps")
                            spacing: 3
                            Layout.alignment: Qt.AlignVCenter
                            Rectangle { width: 12; height: 12; radius: 2; color: "#27382b" }
                            Rectangle { width: 12; height: 12; radius: 2; color: "#27382b" }
                            Rectangle { width: 12; height: 12; radius: 2; color: "#27382b" }
                        }

                        Item { Layout.fillWidth: true }

                        // Media
                        Rectangle {
                            visible: page.isModuleActive("media")
                            width: 38; height: 12; radius: 2; color: page.previewWidgetColor
                            Layout.alignment: Qt.AlignVCenter
                        }

                        // Telemetry capsules
                        Row {
                            visible: page.isModuleActive("telemetry")
                            spacing: 3
                            Layout.alignment: Qt.AlignVCenter
                            Rectangle { width: 26; height: 12; radius: 2; color: Qt.darker(page.previewWidgetColor, 1.15) }
                            Rectangle { width: 22; height: 12; radius: 2; color: page.previewWidgetColor }
                        }

                        // Launcher
                        Rectangle {
                            visible: page.isModuleActive("launcher")
                            width: 12; height: 12; radius: 2; color: Qt.lighter(page.previewWidgetColor, 1.15)
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }

                    // Vertical layout preview for left / right position
                    ColumnLayout {
                        visible: miniDesktopBar.isVert
                        anchors.fill: parent
                        anchors.topMargin: 6
                        anchors.bottomMargin: 6
                        spacing: 6

                        Rectangle {
                            visible: page.isModuleActive("workspaces")
                            width: 14; height: 14; radius: 3; color: page.previewWidgetColor
                            Layout.alignment: Qt.AlignHCenter
                        }
                        Rectangle {
                            visible: page.isModuleActive("pinnedApps")
                            width: 14; height: 14; radius: 3; color: "#27382b"
                            Layout.alignment: Qt.AlignHCenter
                        }
                        Item { Layout.fillHeight: true }
                        Rectangle {
                            visible: page.isModuleActive("telemetry")
                            width: 14; height: 14; radius: 3; color: page.previewWidgetColor
                            Layout.alignment: Qt.AlignHCenter
                        }
                        Rectangle {
                            visible: page.isModuleActive("launcher")
                            width: 14; height: 14; radius: 3; color: Qt.lighter(page.previewWidgetColor, 1.15)
                            Layout.alignment: Qt.AlignHCenter
                        }
                    }
                }
            }
        }
    }

}
