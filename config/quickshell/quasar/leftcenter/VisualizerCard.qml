pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../services"
import "../widgets"
import "../visualizer" as VisualizerModule

/**
 * VisualizerCard.qml — Monolithic Audio Spectrum Card for LeftCenter Home Tab
 *
 * Matches the exact styling and color tokens of WeatherCard, MediaCard, AgendaCard.
 * Embeds the live 60 FPS Kurve visualizer directly into the sidebar with:
 * - One-click mode switcher (6 styles).
 * - Palette switcher (rainbow, sunset, ice).
 * - Pop-out button to summon/hide the floating desktop window.
 */
ColumnLayout {
    id: root

    Layout.fillWidth: true
    spacing: 8

    property bool collapsed: false

    // ── Внешний заголовок секции (как в Web) ──────────────────────────────
    RowLayout {
        Layout.fillWidth: true

        Item {
            Layout.fillWidth: true
            implicitHeight: 24

            RowLayout {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                MaterialSymbol {
                    text: root.collapsed ? "chevron_right" : "expand_more"
                    iconSize: 16
                    color: AppearanceService.colOnSurfaceVariant
                }

                Text {
                    text: "Audio Visualizer"
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: AppearanceService.colOnSurface
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.collapsed = !root.collapsed
            }
        }

        // Mode indicator pill
        Rectangle {
            implicitHeight: 20
            implicitWidth: modeLabel.implicitWidth + 12
            radius: 10
            color: modeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)

            Text {
                id: modeLabel
                anchors.centerIn: parent
                text: CavaService.modeNames[CavaService.mode]
                font.family: AppearanceService.fontFamily
                font.pixelSize: 10
                font.weight: Font.DemiBold
                color: AppearanceService.colPrimary
            }

            MouseArea {
                id: modeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: CavaService.nextMode()
            }
        }

        // Palette indicator pill
        Rectangle {
            implicitHeight: 20
            implicitWidth: palLabel.implicitWidth + 12
            radius: 10
            color: palMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)

            Text {
                id: palLabel
                anchors.centerIn: parent
                text: CavaService.palette.toUpperCase()
                font.family: AppearanceService.fontFamily
                font.pixelSize: 9
                font.weight: Font.Bold
                color: AppearanceService.colOnSurfaceVariant
            }

            MouseArea {
                id: palMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: CavaService.nextPalette()
            }
        }

        // Pop-out floating window button
        Rectangle {
            implicitWidth: 20
            implicitHeight: 20
            radius: 5
            color: popMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)

            MaterialSymbol {
                anchors.centerIn: parent
                text: CavaService.widgetVisible ? "close_fullscreen" : "open_in_new"
                iconSize: 12
                color: CavaService.widgetVisible ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
            }

            MouseArea {
                id: popMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: CavaService.toggleVisible()
            }
        }
    }

    // ── Тело карточки (без внутреннего заголовка) ─────────────────────────
    Rectangle {
        Layout.fillWidth: true
        visible: !root.collapsed
        implicitHeight: 64
        radius: AppearanceService.isLiquidGlass ? 20 : 16
        color: AppearanceService.isLiquidGlass ? AppearanceService.glassCardFill : AppearanceService.colSurfaceContainerHigh
        border.width: 1
        border.color: AppearanceService.isLiquidGlass ? AppearanceService.glassRimSoft : Qt.rgba(1, 1, 1, 0.06)
        clip: true

        LiquidGlassOverlay {
            radius: parent.radius
            sheenOpacity: 0.12
            showBorder: false
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: 12
            color: Qt.alpha(AppearanceService.colSurfaceContainerLowest, 0.5)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.04)
            clip: true

            VisualizerModule.KurveCanvas {
                id: liveCanvas
                anchors.fill: parent
                anchors.margins: 8
                anchors.topMargin: 10
                mode: CavaService.mode
                palette: CavaService.palette
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: CavaService.nextMode()
            }
        }
    }
}
