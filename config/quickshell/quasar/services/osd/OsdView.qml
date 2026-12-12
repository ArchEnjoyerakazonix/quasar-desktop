pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"
import "../../widgets"

/**
 * OsdView.qml — Aurora Glass OSD Visual Component (Standalone)
 *
 * Pure UI — binds exclusively to OsdManager properties.
 * No Process spawning, no subprocess management, no service calls.
 *
 * Design:
 * - Floating glass pill (vertical gradient fill, 1px top specular highlight,
 *   hairline outline) with a real blurred drop shadow via StyledShadow
 * - Left: Material Symbols icon whose size breathes with the value
 * - Right: label, mono percentage, gradient progress rail
 * - Smooth enter/exit transitions via opacity + Y-axis slide
 */
Item {
    id: root

    required property var manager

    // =========================================================================
    // Design Tokens — mapped from AppearanceService (Aurora Glass)
    // =========================================================================
    readonly property color fgColor: AppearanceService.colOnSurface
    readonly property color secondaryColor: AppearanceService.colOnSurfaceVariant
    readonly property color accentColor: AppearanceService.colPrimary
    readonly property color trackColor: Qt.alpha(AppearanceService.colSurfaceContainerLowest, 0.85)
    readonly property color trackBorder: Qt.alpha(AppearanceService.colOutlineVariant, 0.30)
    readonly property int pillRadius: 9999
    readonly property real osdWidth: 220
    readonly property real elevationMargin: 14

    // =========================================================================
    // Geometry
    // =========================================================================
    implicitWidth: osdWidth + 2 * elevationMargin
    implicitHeight: osdPill.height + 2 * elevationMargin

    // =========================================================================
    // Enter/Exit Animation
    // =========================================================================
    opacity: root.manager.visible ? 1.0 : 0.0
    transform: Translate { y: root.manager.visible ? 0 : -14 }

    Behavior on opacity {
        NumberAnimation {
            duration: AppearanceService.anim.slow
            easing.type: Easing.Bezier
            easing.bezierCurve: AppearanceService.anim.emphasizedCurve
        }
    }

    // =========================================================================
    // Main Pill Container
    // =========================================================================
    Rectangle {
        id: osdPill
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: elevationMargin
        }
        height: contentRow.implicitHeight + 18
        radius: pillRadius

        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.97) }
            GradientStop { position: 0.5; color: Qt.alpha(AppearanceService.colSurfaceContainer, 0.97) }
            GradientStop { position: 1.0; color: Qt.alpha(AppearanceService.colSurfaceContainerLow, 0.98) }
        }

        border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.16)
        border.width: 1

        RowLayout {
            id: contentRow
            anchors {
                fill: parent
                leftMargin: 14
                rightMargin: 20
                topMargin: 9
                bottomMargin: 9
            }
            spacing: 12

            // =================================================================
            // Icon — size breathes with the value
            // =================================================================
            Text {
                id: iconText
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter

                font.family: AppearanceService.iconFontFamily
                font.pixelSize: 22 + (root.manager.muted ? 0 : 4 * Math.min(root.manager.value, 1.0))
                renderType: Text.NativeRendering
                color: root.manager.muted ? root.secondaryColor : root.accentColor
                text: root.manager.icon

                Behavior on font.pixelSize {
                    NumberAnimation {
                        duration: AppearanceService.anim.emphasized
                        easing.type: Easing.Bezier
                        easing.bezierCurve: AppearanceService.anim.springCurve
                    }
                }
                Behavior on color {
                    ColorAnimation { duration: AppearanceService.anim.fast }
                }
            }

            // =================================================================
            // Label + Value + Progress Bar
            // =================================================================
            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        Layout.fillWidth: true
                        color: root.fgColor
                        font.pixelSize: 13
                        font.family: AppearanceService.fontFamily
                        text: root.manager.label
                    }

                    Text {
                        color: root.fgColor
                        font.pixelSize: 13
                        font.family: AppearanceService.fontFamilyMono
                        font.weight: Font.DemiBold
                        text: root.manager.displayPercent
                    }
                }

                // Progress rail (inset glass track + accent gradient fill)
                Item {
                    id: progressBarContainer
                    Layout.fillWidth: true
                    Layout.preferredHeight: 6

                    Rectangle {
                        id: progressBarBg
                        anchors.fill: parent
                        radius: 3
                        color: root.trackColor
                        border.width: 1
                        border.color: root.trackBorder
                    }

                    Rectangle {
                        id: progressBarFill
                        anchors {
                            left: parent.left
                            top: parent.top
                            bottom: parent.bottom
                            margins: 1
                        }
                        radius: 2

                        gradient: Gradient {
                            orientation: Gradient.Vertical
                            GradientStop { position: 0.0; color: Qt.lighter(root.accentColor, 1.15) }
                            GradientStop { position: 1.0; color: root.accentColor }
                        }

                        property real maxValue: root.manager.osdType === "volume" ? 2.0 : 1.0
                        width: Math.max(4, (parent.width - 2) * Math.min(root.manager.value / maxValue, 1.0))

                        Behavior on width {
                            NumberAnimation {
                                duration: AppearanceService.anim.emphasized
                                easing.type: Easing.Bezier
                                easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                            }
                        }
                    }
                }
            }
        }
    }

    // Real blurred drop shadow behind the pill
    StyledShadow {
        target: osdPill
        blur: 0.6
        shadowOpacity: 0.5
        verticalOffset: 6
    }

    // =========================================================================
    // Hover-to-dismiss interaction
    // =========================================================================
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onEntered: root.manager.dismiss()
    }
}
