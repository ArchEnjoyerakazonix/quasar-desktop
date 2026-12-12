pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../../services"
import "../../widgets"

/**
 * NetworkPopover.qml — the link, its throughput, and what else is in range.
 *
 * Signal is drawn as an arc rather than the usual four bars: four bars have
 * five states and a wireless link has rather more than five.
 */
ReadoutPopover {
    id: root

    symbol: NetworkService.isEthernetConnected ? "lan"
          : NetworkService.wifiEnabled ? "wifi" : "wifi_off"
    title: LocaleService.t("popover.net.title", "Network")
    level: NetworkService.isEthernetConnected ? 1 : NetworkService.activeSignal / 100
    accent: NetworkService.isEthernetConnected ? AppearanceService.colPrimary
          : NetworkService.activeSignal > 60 ? AppearanceService.colPrimary
          : NetworkService.activeSignal > 30 ? AppearanceService.colTertiary
          : AppearanceService.colError
    caption: NetworkService.isEthernetConnected ? LocaleService.t("popover.net.wired", "Wired")
           : (NetworkService.activeSsid !== "" ? NetworkService.activeSsid : LocaleService.t("popover.net.not_connected", "Not connected"))
    headline: NetworkService.isEthernetConnected ? "" : NetworkService.activeSignal + "%"

    onOpenChanged: if (open && typeof NetworkService.scan === "function") NetworkService.scan()

    RowLayout {
        Layout.fillWidth: true
        spacing: 14

        Item {
            Layout.preferredWidth: 84
            Layout.preferredHeight: 84

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: AppearanceService.colSurfaceContainerHighest
                    strokeWidth: 7
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: 42; centerY: 42; radiusX: 36; radiusY: 36
                        startAngle: 135; sweepAngle: 270
                    }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: NetworkService.activeSignal > 60 ? AppearanceService.colPrimary
                               : NetworkService.activeSignal > 30 ? AppearanceService.colTertiary
                               : AppearanceService.colError
                    strokeWidth: 7
                    capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: 42; centerY: 42; radiusX: 36; radiusY: 36
                        startAngle: 135
                        sweepAngle: 270 * Math.max(0, Math.min(1, NetworkService.activeSignal / 100))
                        Behavior on sweepAngle {
                            NumberAnimation {
                                duration: AppearanceService.anim.slow
                                easing.type: Easing.Bezier
                                easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                            }
                        }
                    }
                }
            }

            MaterialSymbol {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -3
                iconSize: 20
                text: root.symbol
                color: AppearanceService.colOnSurface
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 7

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                MaterialSymbol { iconSize: 13; text: "download"; color: AppearanceService.colPrimary }
                StyledText {
                    Layout.fillWidth: true
                    text: NetworkService.rxRateText
                    font.family: AppearanceService.fontFamilyMono
                    font.pixelSize: AppearanceService.fontSize.small
                    color: AppearanceService.colOnSurface
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                MaterialSymbol { iconSize: 13; text: "upload"; color: AppearanceService.colTertiary }
                StyledText {
                    Layout.fillWidth: true
                    text: NetworkService.txRateText
                    font.family: AppearanceService.fontFamilyMono
                    font.pixelSize: AppearanceService.fontSize.small
                    color: AppearanceService.colOnSurface
                }
            }

            StyledText {
                visible: NetworkService.primaryInterface !== ""
                text: NetworkService.primaryInterface
                font.pixelSize: AppearanceService.fontSize.tiny
                color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.75)
            }
        }
    }

    Sparkline {
        Layout.fillWidth: true
        Layout.preferredHeight: 30
        visible: NetworkService.rxHistory.length > 1
        values: NetworkService.rxHistory
        capacity: NetworkService.historyLength
        stroke: AppearanceService.colPrimary
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: AppearanceService.colOutlineVariant
        visible: !NetworkService.isEthernetConnected
    }

    StyledText {
        visible: !NetworkService.isEthernetConnected
        text: NetworkService.scanning ? LocaleService.t("popover.net.scanning", "Scanning…") : LocaleService.t("popover.net.in_range", "Networks in range")
        font.pixelSize: AppearanceService.fontSize.tiny
        color: AppearanceService.colOnSurfaceVariant
    }

    Repeater {
        model: NetworkService.isEthernetConnected ? [] : NetworkService.availableNetworks.slice(0, 5)

        Rectangle {
            required property var modelData
            readonly property bool isActive: String(modelData.ssid) === NetworkService.activeSsid

            Layout.fillWidth: true
            implicitHeight: 30
            radius: 8
            color: isActive ? Qt.alpha(AppearanceService.colPrimary, 0.16)
                 : apHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.08)
                 : "transparent"
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                spacing: 8

                MaterialSymbol {
                    iconSize: 13
                    text: modelData.secure === false ? "wifi_lock" : "wifi"
                    color: parent.parent.isActive ? AppearanceService.colPrimary
                                                  : AppearanceService.colOnSurfaceVariant
                }

                StyledText {
                    Layout.fillWidth: true
                    text: modelData.ssid
                    font.pixelSize: AppearanceService.fontSize.small
                    color: parent.parent.isActive ? AppearanceService.colOnSurface
                                                  : AppearanceService.colOnSurfaceVariant
                    elide: Text.ElideRight
                }

                StyledText {
                    text: (modelData.signal !== undefined ? modelData.signal : 0) + "%"
                    font.family: AppearanceService.fontFamilyMono
                    font.pixelSize: AppearanceService.fontSize.tiny
                    color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.8)
                }
            }

            HoverHandler { id: apHover; cursorShape: Qt.PointingHandCursor }
        }
    }
}
