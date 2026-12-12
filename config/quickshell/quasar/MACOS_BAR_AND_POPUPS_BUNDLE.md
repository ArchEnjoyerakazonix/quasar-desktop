# Quasar Top Bar & macOS Popups Bundle

This document contains the prompt, design reference, architecture notes, and complete source code for the Quasar Quickshell top status bar, text menus, and interactive popups.

---

## 📋 Task & Briefing for Opus / AI Model

```markdown
# TASK: Polish macOS-Style Top Status Bar & Interactive Dropdown Popups

## 1. Context & Architecture
- **Framework**: Quickshell (Qt 6 QML + Wayland LayerShell).
- **Environment**: Hyprland (Wayland compositor) on Arch Linux.
- **Design Philosophy**: Pure macOS (Monterey/Sonoma/Sequoia) Top Menu Bar aesthetics.
  - **Left Section**: Brand logo + Workspaces indicator + **Plain Text Application Menus** (`Files`, `Window`, `Shortcuts`, `Info`). No icons in navigation text buttons.
  - **Right Section**: Dedicated individual status widgets with clean icons (`Battery`, `Volume`, `Wi-Fi`, `Control Center`, `Clock`).
- **Surface Sizing Rule (CRITICAL)**: Every `PopupWindow` must define explicit `implicitWidth` and `implicitHeight` on the root `PopupWindow` item to avoid Wayland LayerShell clipping.

## 2. Multi-Monitor / Bar Setup Note
- User has dual monitors (`eDP-1` at -1920,0 and `DP-2` at 0,0). `Variants { model: Quickshell.screens }` creates one top bar per monitor. Ensure no duplicate instances of `qs` are running in background (`pkill -x qs`).

## 3. Scope of Work
1. **Visual & Layout Consistency**:
   - Align all popup cards (`FilesMenu`, `WindowMenu`, `ShortcutsMenu`, `InfoMenu`, `BatteryWidget`, `VolumeWidget`, `NetworkWidget`) to a unified, polished macOS card style:
     - Radius: `12`–`14px`, M3/macOS border, subtle backdrop/surface color (`AppearanceService.colSurfaceContainer`), clean drop shadows/margins.
     - Spacing, padding, font weights, and shortcut badges (`SUPER+Z`, `SUPER+Q`, etc.) styled consistently.
2. **Do NOT break functional backend logic**:
   - Keep `AudioService` (PipeWire volume/mute), `NetworkService` (NetworkManager scan/connect), `SystemMonitorService` (CPU/RAM/Swap), and `powerprofilesctl` integration intact.
```

---

## 📁 Source Code Bundle

### 1. `bar/StatusBar.qml`
```qml
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../services"
import "../widgets"
import "."

Scope {
    id: root

    Variants {
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: barWindow
                required property var modelData

                screen: modelData
                color: "transparent"

                WlrLayershell.namespace: "quickshell:statusbar"
                WlrLayershell.layer: WlrLayer.Top
                exclusiveZone: 26

                anchors {
                    top: true
                    left: true
                    right: true
                    bottom: false
                }

                implicitHeight: 26
                visible: AppearanceService.ready

                Rectangle {
                    id: flatBackground
                    anchors.fill: parent
                    color: AppearanceService.colSurfaceContainerLowest
                    border.width: 0
                }

                DotGridTexture {
                    anchors.fill: parent
                    dotSpacing: 18
                    dotOpacity: 0.02
                }

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: 1
                    color: AppearanceService.colOutlineVariant
                    opacity: 0.35
                }

                RowLayout {
                    id: barContent
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 4

                    // 1. Hermes Brand Logo / App Menu
                    HermesTrigger {
                        id: hermesTrigger
                        Layout.alignment: Qt.AlignVCenter
                    }

                    // 2. Workspaces Text Indicator
                    WorkspacesWidget {
                        id: workspacesWidget
                        Layout.alignment: Qt.AlignVCenter
                    }

                    // 3. macOS-style Global Text Menus
                    RowLayout {
                        id: menuCluster
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 2

                        FilesMenu {
                            id: filesMenu
                            Layout.alignment: Qt.AlignVCenter
                        }

                        WindowMenu {
                            id: windowMenu
                            Layout.alignment: Qt.AlignVCenter
                        }

                        ShortcutsMenu {
                            id: shortcutsMenu
                            Layout.alignment: Qt.AlignVCenter
                        }

                        InfoMenu {
                            id: infoMenu
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }

                    // 4. Flexible Center Spacer
                    Item {
                        Layout.fillWidth: true
                    }

                    // 5. Right Status Cluster
                    RowLayout {
                        id: rightCluster
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        spacing: 6

                        SystemTrayWidget {
                            id: systemTrayWidget
                            Layout.alignment: Qt.AlignVCenter
                        }

                        BatteryWidget {
                            id: batteryWidget
                            Layout.alignment: Qt.AlignVCenter
                        }

                        VolumeWidget {
                            id: volumeWidget
                            Layout.alignment: Qt.AlignVCenter
                        }

                        NetworkWidget {
                            id: networkWidget
                            Layout.alignment: Qt.AlignVCenter
                        }

                        ControlCenterWidget {
                            id: controlCenterWidget
                            Layout.alignment: Qt.AlignVCenter
                        }

                        ClockWidget {
                            id: clockWidget
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }
                }
            }
        }
    }
}
```

---

### 2. `bar/FilesMenu.qml`
```qml
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import "../services"
import "../widgets"

RippleButton {
    id: root

    implicitHeight: 22
    implicitWidth: label.implicitWidth + 14
    buttonRadius: AppearanceService.rounding.small
    colBackground: popup.visible ? AppearanceService.colSurfaceContainerHigh : "transparent"
    colBackgroundHover: AppearanceService.colSurfaceContainerHigh

    StyledText {
        id: label
        anchors.centerIn: parent
        text: "Files"
        font.pixelSize: AppearanceService.fontSize.small + 1
        font.weight: Font.Medium
        color: (root.containsMouse || popup.visible) ? AppearanceService.colPrimary : AppearanceService.colOnSurface
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    onClicked: {
        popup.visible = !popup.visible;
    }

    PopupWindow {
        id: popup
        visible: false
        color: "transparent"

        implicitWidth: 220
        implicitHeight: card.implicitHeight

        anchor {
            item: root
            gravity: Edges.Bottom
            edges: Edges.Bottom
            adjustment: PopupAdjustment.Slide
        }

        Rectangle {
            id: card
            anchors.fill: parent
            implicitHeight: contentCol.implicitHeight + 16
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.width: 1
            border.color: AppearanceService.colOutlineVariant
            clip: true

            DotGridTexture {
                anchors.fill: parent
                dotSpacing: 16
                dotOpacity: 0.03
            }

            ColumnLayout {
                id: contentCol
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 8
                }
                spacing: 2

                // Dolphin
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 6
                    color: item1Hover.hovered ? AppearanceService.colSurfaceContainerHigh : "transparent"
                    HoverHandler { id: item1Hover }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        MaterialSymbol {
                            text: "folder_open"
                            iconSize: 14
                            color: AppearanceService.colPrimary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: "Open Dolphin"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: AppearanceService.colOnSurface
                        }

                        StyledText {
                            text: "SUPER+E"
                            font.pixelSize: 9
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            popup.visible = false;
                            Quickshell.execDetached(["dolphin"]);
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: AppearanceService.colOutlineVariant
                    opacity: 0.5
                }

                // Home
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 6
                    color: item2Hover.hovered ? AppearanceService.colSurfaceContainerHigh : "transparent"
                    HoverHandler { id: item2Hover }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        MaterialSymbol {
                            text: "home"
                            iconSize: 14
                            color: AppearanceService.colSecondary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: "Home Folder (~)"
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurface
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            popup.visible = false;
                            Quickshell.execDetached(["dolphin", "/home/example"]);
                        }
                    }
                }

                // Downloads
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 6
                    color: item3Hover.hovered ? AppearanceService.colSurfaceContainerHigh : "transparent"
                    HoverHandler { id: item3Hover }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        MaterialSymbol {
                            text: "download"
                            iconSize: 14
                            color: AppearanceService.colTertiary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: "Downloads"
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurface
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            popup.visible = false;
                            Quickshell.execDetached(["dolphin", "/home/example/Downloads"]);
                        }
                    }
                }
            }
        }
    }
}
```

---

### 3. `bar/WindowMenu.qml`
```qml
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"
import "../widgets"

RippleButton {
    id: root

    implicitHeight: 22
    implicitWidth: label.implicitWidth + 14
    buttonRadius: AppearanceService.rounding.small
    colBackground: popup.visible ? AppearanceService.colSurfaceContainerHigh : "transparent"
    colBackgroundHover: AppearanceService.colSurfaceContainerHigh

    StyledText {
        id: label
        anchors.centerIn: parent
        text: "Window"
        font.pixelSize: AppearanceService.fontSize.small + 1
        font.weight: Font.Medium
        color: (root.containsMouse || popup.visible) ? AppearanceService.colPrimary : AppearanceService.colOnSurface
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    onClicked: {
        popup.visible = !popup.visible;
    }

    PopupWindow {
        id: popup
        visible: false
        color: "transparent"

        implicitWidth: 220
        implicitHeight: card.implicitHeight

        anchor {
            item: root
            gravity: Edges.Bottom
            edges: Edges.Bottom
            adjustment: PopupAdjustment.Slide
        }

        Rectangle {
            id: card
            anchors.fill: parent
            implicitHeight: contentCol.implicitHeight + 16
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.width: 1
            border.color: AppearanceService.colOutlineVariant
            clip: true

            DotGridTexture {
                anchors.fill: parent
                dotSpacing: 16
                dotOpacity: 0.03
            }

            ColumnLayout {
                id: contentCol
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 8
                }
                spacing: 2

                // Fullscreen
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 6
                    color: item1Hover.hovered ? AppearanceService.colSurfaceContainerHigh : "transparent"
                    HoverHandler { id: item1Hover }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        MaterialSymbol {
                            text: "fullscreen"
                            iconSize: 14
                            color: AppearanceService.colPrimary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: "Toggle Fullscreen"
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurface
                        }

                        StyledText {
                            text: "SUPER+Z"
                            font.pixelSize: 9
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            popup.visible = false;
                            Hyprland.dispatch("fullscreen 0");
                        }
                    }
                }

                // Float / Tile
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 6
                    color: item2Hover.hovered ? AppearanceService.colSurfaceContainerHigh : "transparent"
                    HoverHandler { id: item2Hover }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        MaterialSymbol {
                            text: "picture_in_picture_alt"
                            iconSize: 14
                            color: AppearanceService.colSecondary
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: "Float / Tile"
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurface
                        }

                        StyledText {
                            text: "SUPER+ALT+Space"
                            font.pixelSize: 9
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            popup.visible = false;
                            Hyprland.dispatch("togglefloating");
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: AppearanceService.colOutlineVariant
                    opacity: 0.5
                }

                // Close
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 6
                    color: item5Hover.hovered ? AppearanceService.colErrorContainer : "transparent"
                    HoverHandler { id: item5Hover }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        MaterialSymbol {
                            text: "close"
                            iconSize: 14
                            color: item5Hover.hovered ? AppearanceService.colOnErrorContainer : AppearanceService.colError
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: "Close Active Window"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: item5Hover.hovered ? AppearanceService.colOnErrorContainer : AppearanceService.colError
                        }

                        StyledText {
                            text: "SUPER+Q"
                            font.pixelSize: 9
                            color: item5Hover.hovered ? AppearanceService.colOnErrorContainer : AppearanceService.colError
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            popup.visible = false;
                            Hyprland.dispatch("killactive");
                        }
                    }
                }
            }
        }
    }
}
```

---

### 4. `bar/BatteryWidget.qml`
```qml
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.UPower
import "../services"
import "../widgets"

RippleButton {
    id: root

    readonly property bool hasBattery: (typeof UPower !== "undefined" && UPower.displayDevice && UPower.displayDevice.isLaptopBattery)
    readonly property real batteryPct: (hasBattery && UPower.displayDevice.percentage !== undefined) ? UPower.displayDevice.percentage : 1.0
    readonly property int batteryPercent: Math.round(batteryPct * 100)
    readonly property bool isCharging: (hasBattery && (UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.PendingCharge))

    property string currentPowerProfile: "balanced"

    Process {
        id: profileReader
        command: ["powerprofilesctl", "get"]
        stdout: SplitParser {
            onRead: data => {
                const trimmed = data.trim();
                if (trimmed.length > 0) root.currentPowerProfile = trimmed;
            }
        }
    }

    Component.onCompleted: profileReader.running = true

    visible: hasBattery
    implicitHeight: 22
    implicitWidth: contentRow.implicitWidth + 8
    buttonRadius: AppearanceService.rounding.small
    colBackground: popup.visible ? AppearanceService.colSurfaceContainerHigh : "transparent"
    colBackgroundHover: AppearanceService.colSurfaceContainerHigh

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 4

        MaterialSymbol {
            text: {
                if (root.isCharging) return "battery_charging_full";
                const p = root.batteryPercent;
                if (p <= 15) return "battery_alert";
                if (p <= 30) return "battery_2_bar";
                if (p <= 50) return "battery_3_bar";
                if (p <= 70) return "battery_4_bar";
                if (p <= 85) return "battery_5_bar";
                if (p <= 95) return "battery_6_bar";
                return "battery_full";
            }
            iconSize: 15
            color: {
                if (root.isCharging) return AppearanceService.colPrimary;
                if (root.batteryPercent <= 15) return AppearanceService.colError;
                return (root.containsMouse || popup.visible) ? AppearanceService.colPrimary : AppearanceService.colOnSurface;
            }
            Behavior on color { ColorAnimation { duration: 150 } }
        }

        StyledText {
            text: `${root.batteryPercent}%`
            font.pixelSize: 11
            font.weight: Font.Medium
            color: {
                if (root.isCharging) return AppearanceService.colPrimary;
                if (root.batteryPercent <= 15) return AppearanceService.colError;
                return (root.containsMouse || popup.visible) ? AppearanceService.colPrimary : AppearanceService.colOnSurface;
            }
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }

    onClicked: {
        popup.visible = !popup.visible;
        if (popup.visible) profileReader.running = true;
    }

    PopupWindow {
        id: popup
        visible: false
        color: "transparent"

        implicitWidth: 260
        implicitHeight: card.implicitHeight

        anchor {
            item: root
            gravity: Edges.Bottom
            edges: Edges.Bottom
            adjustment: PopupAdjustment.Slide
        }

        Rectangle {
            id: card
            anchors.fill: parent
            implicitHeight: contentCol.implicitHeight + 24
            radius: 16
            color: AppearanceService.colSurfaceContainer
            border.width: 1
            border.color: AppearanceService.colOutlineVariant
            clip: true

            DotGridTexture {
                anchors.fill: parent
                dotSpacing: 16
                dotOpacity: 0.03
            }

            ColumnLayout {
                id: contentCol
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 12
                }
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    MaterialSymbol {
                        text: "battery_std"
                        iconSize: 16
                        color: AppearanceService.colPrimary
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: "Battery"
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        color: AppearanceService.colOnSurface
                    }

                    RippleButton {
                        implicitWidth: 20
                        implicitHeight: 20
                        buttonRadius: AppearanceService.rounding.full
                        colBackground: "transparent"
                        colBackgroundHover: AppearanceService.colSurfaceContainerHighest
                        onClicked: popup.visible = false

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "close"
                            iconSize: 14
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 64
                    radius: 12
                    color: AppearanceService.colSurfaceContainerLowest

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 10

                        MaterialSymbol {
                            text: root.isCharging ? "battery_charging_full" : "battery_full"
                            iconSize: 32
                            color: root.isCharging ? AppearanceService.colPrimary : (root.batteryPercent <= 15 ? AppearanceService.colError : AppearanceService.colPrimary)
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            StyledText {
                                text: `${root.batteryPercent}% Charged`
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                color: AppearanceService.colOnSurface
                            }

                            StyledText {
                                text: root.isCharging ? "Connected to Power Adapter" : "Running on Battery"
                                font.pixelSize: 10
                                color: AppearanceService.colOnSurfaceVariant
                                elide: Text.ElideRight
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    StyledText {
                        text: "Power Profile"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: AppearanceService.colOnSurface
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        // Saver
                        RippleButton {
                            Layout.fillWidth: true
                            implicitHeight: 28
                            buttonRadius: AppearanceService.rounding.small
                            colBackground: (root.currentPowerProfile === "power-saver") ? AppearanceService.colPrimaryContainer : AppearanceService.colSurfaceContainerHigh
                            colBackgroundHover: AppearanceService.colSurfaceContainerHighest
                            onClicked: {
                                Quickshell.execDetached(["powerprofilesctl", "set", "power-saver"]);
                                root.currentPowerProfile = "power-saver";
                            }

                            StyledText {
                                anchors.centerIn: parent
                                text: "Saver"
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                color: (root.currentPowerProfile === "power-saver") ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                            }
                        }

                        // Balanced
                        RippleButton {
                            Layout.fillWidth: true
                            implicitHeight: 28
                            buttonRadius: AppearanceService.rounding.small
                            colBackground: (root.currentPowerProfile === "balanced") ? AppearanceService.colPrimaryContainer : AppearanceService.colSurfaceContainerHigh
                            colBackgroundHover: AppearanceService.colSurfaceContainerHighest
                            onClicked: {
                                Quickshell.execDetached(["powerprofilesctl", "set", "balanced"]);
                                root.currentPowerProfile = "balanced";
                            }

                            StyledText {
                                anchors.centerIn: parent
                                text: "Balanced"
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                color: (root.currentPowerProfile === "balanced") ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                            }
                        }

                        // Performance
                        RippleButton {
                            Layout.fillWidth: true
                            implicitHeight: 28
                            buttonRadius: AppearanceService.rounding.small
                            colBackground: (root.currentPowerProfile === "performance") ? AppearanceService.colPrimaryContainer : AppearanceService.colSurfaceContainerHigh
                            colBackgroundHover: AppearanceService.colSurfaceContainerHighest
                            onClicked: {
                                Quickshell.execDetached(["powerprofilesctl", "set", "performance"]);
                                root.currentPowerProfile = "performance";
                            }

                            StyledText {
                                anchors.centerIn: parent
                                text: "Performance"
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                color: (root.currentPowerProfile === "performance") ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                            }
                        }
                    }
                }
            }
        }
    }
}
```

---

### 5. `services/AppearanceService.qml` (M3 / macOS Tokens)
```qml
pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool ready: true

    // Typography
    readonly property string fontFamily: "Inter, -apple-system, BlinkMacSystemFont, 'SF Pro Text', sans-serif"
    readonly property var fontSize: ({
        tiny: 9,
        small: 11,
        normal: 13,
        medium: 14,
        large: 16,
        huge: 22
    })

    // Spacing
    readonly property var spacing: ({
        tight: 4,
        normal: 8,
        relaxed: 12,
        spacious: 16
    })

    // Rounding
    readonly property var rounding: ({
        small: 6,
        medium: 10,
        large: 14,
        full: 999
    })

    // Dark/Light Theme Colors
    readonly property color colBackground: "#0d0f14"
    readonly property color colSurface: "#12151d"
    readonly property color colSurfaceContainerLowest: "#0a0c10"
    readonly property color colSurfaceContainerLow: "#151922"
    readonly property color colSurfaceContainer: "#191e2b"
    readonly property color colSurfaceContainerHigh: "#202636"
    readonly property color colSurfaceContainerHighest: "#293144"

    readonly property color colOnSurface: "#f0f2f8"
    readonly property color colOnSurfaceVariant: "#9ba3b8"
    readonly property color colOutline: "#565f76"
    readonly property color colOutlineVariant: "#333b4f"

    readonly property color colPrimary: "#7aa2f7"
    readonly property color colOnPrimary: "#0a1329"
    readonly property color colPrimaryContainer: "#1f3358"
    readonly property color colOnPrimaryContainer: "#c5d7fc"

    readonly property color colSecondary: "#bb9af7"
    readonly property color colTertiary: "#7dcfff"
    readonly property color colError: "#f7768e"
    readonly property color colErrorContainer: "#4c1d28"
    readonly property color colOnErrorContainer: "#ffccd5"
}
```
