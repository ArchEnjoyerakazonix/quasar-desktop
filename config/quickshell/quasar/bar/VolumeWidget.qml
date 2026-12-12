pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../services"
import "../widgets"

RippleButton {
    id: root

    required property string screenName
    readonly property string menuId: "volume"
    readonly property bool menuOpen: MenuBarService.isOpen(root.menuId, root.screenName)

    readonly property real volume: (typeof AudioService !== "undefined") ? AudioService.volume : 0.5
    readonly property bool muted: (typeof AudioService !== "undefined") ? AudioService.muted : false
    function applyVolume(v) { if (typeof AudioService !== "undefined") AudioService.setVolume(v); }
    function toggleMute() { if (typeof AudioService !== "undefined") AudioService.toggleMute(); }

    readonly property int volumePercent: Math.round(root.volume * 100)

    implicitHeight: 22
    implicitWidth: 22
    buttonRadius: 7
    colBackground: root.menuOpen
        ? Qt.alpha(AppearanceService.colPrimary, 0.18)
        : (root.containsMouse ? Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.55) : "transparent")
    colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.55)

    Behavior on colBackground { ColorAnimation { duration: AppearanceService.anim.fast } }
    onClicked: MenuBarService.toggle(root.menuId, root.screenName)


    onWheelScrolled: (wheel) => {
        if (typeof AudioService === "undefined") return;
        if (wheel.angleDelta.y > 0) AudioService.incrementVolume(0.02);
        else if (wheel.angleDelta.y < 0) AudioService.decrementVolume(0.02);
    }

    MaterialSymbol {
        anchors.centerIn: parent
        text: root.muted ? "volume_off" : (root.volumePercent < 34 ? "volume_down" : "volume_up")
        iconSize: 15
        color: (root.containsMouse || root.menuOpen) ? AppearanceService.colPrimary : AppearanceService.colOnSurface
        Behavior on color { ColorAnimation { duration: AppearanceService.anim.normal } }
    }

    PopupCard {
        anchorItem: root
        weldable: true
        open: root.menuOpen
        cardWidth: 296
        cardPadding: 12
        contentSpacing: 10
        onDismissed: MenuBarService.close(root.menuId, root.screenName)

        content: [
            PopupHeader {
                icon: "graphic_eq"
                title: "Sound"
                onCloseRequested: MenuBarService.closeAll()
            },

            // ── Hero slider card ──────────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 88
                radius: 14
                color: Qt.alpha(AppearanceService.colSurfaceContainerLow, 0.60)
                border.width: 1
                border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.18)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    anchors.topMargin: 12
                    anchors.bottomMargin: 10
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        // Mute toggle — accent disc
                        RippleButton {
                            id: muteBtn
                            Layout.preferredWidth: 44
                            Layout.preferredHeight: 44
                            buttonRadius: 22

                            gradient: Gradient {
                                orientation: Gradient.Vertical
                                GradientStop {
                                    position: 0.0
                                    color: root.muted ? AppearanceService.colErrorContainer : Qt.lighter(AppearanceService.colPrimary, 1.12)
                                }
                                GradientStop {
                                    position: 1.0
                                    color: root.muted ? AppearanceService.colErrorContainer : AppearanceService.colPrimary
                                }
                            }

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: root.muted ? "volume_off" : "volume_up"
                                iconSize: 20
                                color: root.muted ? AppearanceService.colOnError : AppearanceService.colOnPrimary
                            }

                            onClicked: root.toggleMute()
                        }

                        // Custom flat slider with a large mono readout
                        Item {
                            id: bigSlider
                            Layout.fillWidth: true
                            implicitHeight: 44

                            readonly property real pos: root.muted ? 0 : Math.max(0, Math.min(1, root.volume / 2.0))

                            Rectangle {
                                id: track
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 14
                                radius: 7
                                color: Qt.alpha(AppearanceService.colSurfaceContainerLowest, 0.85)
                                border.width: 1
                                border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.28)

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    radius: 5
                                    width: Math.max(10, bigSlider.pos * (track.width - 4))
                                    gradient: Gradient {
                                        orientation: Gradient.Vertical
                                        GradientStop {
                                            position: 0.0
                                            color: root.muted ? Qt.lighter(AppearanceService.colError, 1.15) : Qt.lighter(AppearanceService.colPrimary, 1.18)
                                        }
                                        GradientStop {
                                            position: 1.0
                                            color: root.muted ? AppearanceService.colError : AppearanceService.colPrimary
                                        }
                                    }
                                    Behavior on width { NumberAnimation { duration: 40 } }
                                }

                                Rectangle {
                                    id: handle
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: 2 + bigSlider.pos * (track.width - 4) - width / 2
                                    width: 18
                                    height: 18
                                    radius: 9
                                    color: "#FFFFFF"
                                    border.width: 2
                                    border.color: root.muted ? AppearanceService.colError : AppearanceService.colPrimary

                                    Behavior on x { NumberAnimation { duration: 40 } }
                                    Behavior on border.color { ColorAnimation { duration: AppearanceService.anim.fast } }
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -6
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor

                                function apply(x: real): void {
                                    const ratio = Math.max(0, Math.min(1, (x - 9) / (track.width - 18))) * 2.0;
                                    root.applyVolume(ratio);
                                    if (root.muted) root.toggleMute();
                                }

                                onPressed: (mouse) => apply(mouse.x)
                                onPositionChanged: (mouse) => {
                                    if (pressed) apply(mouse.x);
                                }
                            }
                        }

                        // Large mono readout
                        StyledText {
                            text: root.muted ? "—" : `${root.volumePercent}`
                            font.family: AppearanceService.fontFamilyMono
                            font.pixelSize: 24
                            font.weight: Font.Bold
                            color: root.muted ? AppearanceService.colError : AppearanceService.colOnSurface
                        }

                        StyledText {
                            Layout.alignment: Qt.AlignBottom
                            Layout.bottomMargin: 4
                            text: "%"
                            font.family: AppearanceService.fontFamilyMono
                            font.pixelSize: 11
                            color: root.muted ? AppearanceService.colError : AppearanceService.colOnSurfaceVariant
                        }
                    }

                    // Output device caption
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5

                        MaterialSymbol {
                            text: "speaker"
                            iconSize: 12
                            color: AppearanceService.colOnSurfaceVariant
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: (typeof AudioService !== "undefined" && AudioService.sinkName !== "") ? AudioService.sinkName : "Default Output"
                            font.pixelSize: AppearanceService.fontSize.tiny + 1
                            elide: Text.ElideRight
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }
                }
            },

            MenuSeparator {},

            MenuItemRow {
                icon: root.muted ? "volume_up" : "volume_off"
                label: root.muted ? "Unmute Audio" : "Mute Audio"
                sequence: "SUPER+M"
                onTriggered: root.toggleMute()
            },

            MenuItemRow {
                icon: "tune"
                label: "Sound Settings (Pavucontrol)"
                onTriggered: {
                    MenuBarService.closeAll();
                    Quickshell.execDetached(["pavucontrol"]);
                }
            }
        ]
    }
}
