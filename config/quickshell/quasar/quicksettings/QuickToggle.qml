pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * QuickToggle.qml — Aurora Glass bento toggle tile.
 *
 * Inactive: quiet glass fill with hairline. Active: vertical accent gradient
 * with accent hairline and accent-tinted icon chip. Icon is a Material
 * Symbols ligature rendered via MaterialSymbol.
 */
Item {
    id: root

    property string icon: ""
    property string label: ""
    property string subLabel: ""
    property bool active: false
    property bool hasSubpage: false
    property bool showChevron: root.hasSubpage
    property int iconSize: 17

    signal toggled()
    signal subpageRequested()

    implicitWidth: 142
    implicitHeight: 52

    scale: mouseArea.pressed ? 0.96 : (mouseArea.containsMouse ? 1.01 : 1.0)
    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

    Rectangle {
        id: bg
        anchors.fill: parent
        radius: AppearanceService.isLiquidGlass ? 22 : 14
        antialiasing: true
        clip: true

        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop {
                position: 0.0
                color: root.active
                    ? Qt.lighter(CCTheme.accent, 1.08)
                    : (mouseArea.containsMouse ? CCTheme.cardBgHover : CCTheme.cardBg)
                Behavior on color { ColorAnimation { duration: CCTheme.durFast } }
            }
            GradientStop {
                position: 1.0
                color: root.active
                    ? CCTheme.accent
                    : (mouseArea.containsMouse ? CCTheme.cardBgHover : Qt.darker(CCTheme.cardBg, 1.05))
                Behavior on color { ColorAnimation { duration: CCTheme.durFast } }
            }
        }

        border.width: 1
        border.color: AppearanceService.isLiquidGlass
            ? (root.active ? Qt.rgba(1, 1, 1, 0.50) : AppearanceService.glassRimSoft)
            : (root.active ? Qt.rgba(1, 1, 1, 0.15) : (mouseArea.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : (AppearanceService.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06))))
        Behavior on border.color { ColorAnimation { duration: CCTheme.durFast } }

        LiquidGlassOverlay {
            radius: bg.radius
            sheenOpacity: root.active ? 0.22 : 0.12
            showBorder: false
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (root.hasSubpage && chevronArea.containsMouse) {
                    root.subpageRequested();
                } else {
                    root.toggled();
                }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            spacing: 8

            // Circular icon chip
            Rectangle {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                Layout.alignment: Qt.AlignVCenter
                radius: 16
                color: root.active ? Qt.rgba(1, 1, 1, 0.22) : CCTheme.controlOff
                border.width: 1
                border.color: root.active ? Qt.rgba(1, 1, 1, 0.25) : (AppearanceService.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05))

                Behavior on color { ColorAnimation { duration: CCTheme.durFast } }

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: root.icon
                    iconSize: root.iconSize
                    color: root.active ? CCTheme.onAccent : CCTheme.textSecondary
                    Behavior on color { ColorAnimation { duration: CCTheme.durFast } }
                }
            }

            // Labels
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 1

                StyledText {
                    Layout.fillWidth: true
                    text: root.label
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    color: root.active ? CCTheme.onAccent : CCTheme.textPrimary
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.subLabel
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    color: root.active ? CCTheme.onAccent : CCTheme.textSecondary
                    opacity: root.active ? 0.85 : 1.0
                }
            }

            // Subpage Chevron Arrow
            Rectangle {
                id: chevronButton
                visible: root.showChevron
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
                radius: 10
                color: chevronArea.containsMouse ? CCTheme.hoverStrong : "transparent"

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "chevron_right"
                    iconSize: 16
                    color: root.active ? CCTheme.onAccent : CCTheme.textSecondary
                }

                MouseArea {
                    id: chevronArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.subpageRequested()
                }
            }
        }
    }
}
