pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../services"
import "../widgets"

/**
 * WorkspacesWidget.qml — Aurora Glass workspace switcher.
 *
 * The glass housing is provided by the parent BarIsland; this widget renders
 * only the pills. The focused workspace morphs into a colPrimary pill with an
 * animated width; inactive ones stay as quiet numerals. Scroll flips through
 * workspaces, click focuses a specific one.
 */
Item {
    id: root

    implicitHeight: 20
    implicitWidth: workspaceRow.implicitWidth

    // Scroll navigation across the entire workspaces widget
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true

        onWheel: (wheel) => {
            if (wheel.angleDelta.y > 0) {
                Hyprland.dispatch("hl.dsp.focus({ workspace = 'e-1' })");
            } else if (wheel.angleDelta.y < 0) {
                Hyprland.dispatch("hl.dsp.focus({ workspace = 'e+1' })");
            }
        }
    }

    Row {
        id: workspaceRow
        anchors.centerIn: parent
        spacing: 2

        Repeater {
            model: (typeof Hyprland !== "undefined" && Hyprland.workspaces && Hyprland.workspaces.length > 0)
                   ? Hyprland.workspaces
                   : [1, 2, 3, 4, 5]

            delegate: Item {
                id: wsDelegate
                required property var modelData
                required property int index

                readonly property int wsId: (modelData && modelData.id !== undefined) ? modelData.id : (typeof modelData === "number" ? modelData : index + 1)
                readonly property string wsName: (modelData && modelData.name) ? modelData.name : String(wsId)
                readonly property bool isFocused: {
                    if (modelData && modelData.focused !== undefined) return modelData.focused;
                    if (typeof Hyprland !== "undefined" && Hyprland.focusedWorkspace) return Hyprland.focusedWorkspace.id === wsId;
                    return wsId === 1;
                }
                readonly property bool isActive: (modelData && modelData.active !== undefined) ? modelData.active : isFocused
                readonly property bool isUrgent: (modelData && modelData.urgent !== undefined) ? modelData.urgent : false

                implicitWidth: wsDelegate.isActive ? 24 : 20
                implicitHeight: 20

                Behavior on implicitWidth {
                    NumberAnimation {
                        duration: AppearanceService.anim.normal
                        easing.type: Easing.OutCubic
                    }
                }

                Rectangle {
                    id: wsPill
                    anchors.fill: parent
                    radius: 7
                    color: wsDelegate.isActive
                        ? AppearanceService.colPrimary
                        : (wsMouseArea.containsMouse
                            ? Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.85)
                            : "transparent")

                    Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                    // Urgent hint: a small accent dot riding the inactive pill
                    Rectangle {
                        visible: wsDelegate.isUrgent && !wsDelegate.isActive
                        anchors { top: parent.top; right: parent.right; topMargin: 3; rightMargin: 3 }
                        width: 4
                        height: 4
                        radius: 2
                        color: AppearanceService.colError
                    }

                    StyledText {
                        anchors.centerIn: parent
                        text: wsDelegate.wsName
                        font.pixelSize: 11
                        font.weight: wsDelegate.isActive ? Font.Bold : Font.DemiBold
                        color: wsDelegate.isActive
                            ? AppearanceService.colOnPrimary
                            : (wsMouseArea.containsMouse ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant)

                        Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                    }
                }

                MouseArea {
                    id: wsMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor

                    onClicked: {
                        if (wsDelegate.modelData && typeof wsDelegate.modelData.activate === "function") {
                            wsDelegate.modelData.activate();
                        } else {
                            Hyprland.dispatch("hl.dsp.focus({ workspace = " + wsDelegate.wsId + " })");
                        }
                    }
                }
            }
        }
    }
}
