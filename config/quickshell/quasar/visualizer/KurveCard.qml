pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "../services"

Rectangle {
    id: root

    radius: 16
    color: AppearanceService.colSurfaceContainerHigh
    border.color: mouseArea.containsMouse ? AppearanceService.colOutline : Qt.rgba(1, 1, 1, 0.08)
    border.width: 1

    visible: CavaService.widgetVisible

    layer.enabled: true

    // ── Canvas Visualizer ────────────────────────────────────────────────────
    KurveCanvas {
        id: visualizer
        anchors.fill: parent
        anchors.margins: 14
        anchors.topMargin: 24
        mode: CavaService.mode
        palette: CavaService.palette
    }

    // ── Top Header / Status bar (visible on hover) ───────────────────────────
    Rectangle {
        id: headerBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 24
        color: "transparent"
        opacity: mouseArea.containsMouse ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 180 }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 10
            spacing: 6

            // Mode indicator pill (clickable to cycle mode)
            Rectangle {
                implicitHeight: 18
                implicitWidth: modeText.implicitWidth + 12
                radius: 9
                color: Qt.rgba(1, 1, 1, 0.10)

                Text {
                    id: modeText
                    anchors.centerIn: parent
                    text: CavaService.modeNames[CavaService.mode]
                    color: "#D0E2F2"
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: CavaService.nextMode()
                }
            }

            // Pin / Floating indicator pill
            Rectangle {
                implicitHeight: 18
                implicitWidth: pinText.implicitWidth + 10
                radius: 9
                color: CavaService.pinOnTop ? Qt.rgba(64/255, 196/255, 255/255, 0.25) : Qt.rgba(1, 1, 1, 0.10)

                Text {
                    id: pinText
                    anchors.centerIn: parent
                    text: CavaService.pinOnTop ? "PIN" : "FLOAT"
                    color: CavaService.pinOnTop ? "#40C4FF" : "#A2C4E0"
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: CavaService.togglePin()
                }
            }

            Item { Layout.fillWidth: true }

            // Palette toggle pill
            Rectangle {
                implicitHeight: 18
                implicitWidth: palText.implicitWidth + 12
                radius: 9
                color: Qt.rgba(1, 1, 1, 0.10)

                Text {
                    id: palText
                    anchors.centerIn: parent
                    text: CavaService.palette.toUpperCase()
                    color: "#A2C4E0"
                    font.pixelSize: 9
                    font.weight: Font.DemiBold
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: CavaService.nextPalette()
                }
            }
        }
    }

    // ── Mouse Click Handling ─────────────────────────────────────────────────
    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor

        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                contextMenu.openAt(mouse.x, mouse.y);
            } else {
                CavaService.nextMode();
            }
        }
    }

    // ── Right-Click Context Menu ─────────────────────────────────────────────
    Popup {
        id: contextMenu
        width: 180
        height: menuCol.implicitHeight + 16
        padding: 8

        background: Rectangle {
            radius: 12
            color: AppearanceService.colSurfaceContainerHigh
            border.color: AppearanceService.colOutlineVariant
            border.width: 1
        }

        function openAt(mx, my) {
            x = Math.min(mx, root.width - width);
            y = Math.min(my, root.height - height);
            open();
        }

        ColumnLayout {
            id: menuCol
            anchors.fill: parent
            spacing: 2

            Repeater {
                model: CavaService.modeNames

                delegate: Rectangle {
                    required property string modelData
                    required property int index

                    Layout.fillWidth: true
                    implicitHeight: 24
                    radius: 6
                    color: itemMouse.containsMouse
                        ? Qt.rgba(1, 1, 1, 0.12)
                        : (CavaService.mode === index ? Qt.rgba(64/255, 196/255, 255/255, 0.20) : "transparent")

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData
                        color: CavaService.mode === index ? "#40C4FF" : "#E2EEF8"
                        font.pixelSize: 11
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            CavaService.setMode(index);
                            contextMenu.close();
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: "#2A3D52"
                Layout.topMargin: 4
                Layout.bottomMargin: 4
            }

            // Pin toggle item
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 24
                radius: 6
                color: pinMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: CavaService.pinOnTop ? "✓ Закрепить на всех экранах" : "  Обычное окно воркспейса"
                    color: CavaService.pinOnTop ? "#40C4FF" : "#D0E2F2"
                    font.pixelSize: 11
                }

                MouseArea {
                    id: pinMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        CavaService.togglePin();
                        contextMenu.close();
                    }
                }
            }

            // Palette switch item
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 24
                radius: 6
                color: palMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Палитра: " + CavaService.palette
                    color: "#A2C4E0"
                    font.pixelSize: 11
                }

                MouseArea {
                    id: palMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        CavaService.nextPalette();
                    }
                }
            }
        }
    }
}
