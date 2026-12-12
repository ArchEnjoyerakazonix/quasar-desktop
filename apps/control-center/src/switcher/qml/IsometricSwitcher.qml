import QtQuick

// 3D Isometric: the workspace platforms, as the shell actually draws them.
//
// This used to be a tilted arc of window cards -- a nice picture of something
// that does not exist. The real isometric overview lays the workspaces out as a
// 3 x 3 field of diamonds with the windows standing on them, so the preview
// does that, using the shell's own numbers:
//
//     side  = min(w * 0.12, h * 0.21)      rotate 45 deg, then y-scale 0.54
//     basis = (side * sqrt2) * 0.55        origin at the centre of the view
//
// Keeping those constants in step is the whole point: a preview drawn from
// different geometry is a lie the settings page tells about the desktop.
Item {
    id: view

    property var config: null
    property var model: null
    property int currentIndex: 0

    signal requestIndex(int index)
    signal requestActivate(int index)

    /// Workspace of the selected window; the delegates claim it in turn.
    property int activeWorkspace: 1

    readonly property int slotCount: 9

    readonly property real cardSide: Math.min(width * 0.12, height * 0.21)
    readonly property real diamondW: cardSide * Math.SQRT2
    readonly property real diamondH: diamondW * 0.54
    readonly property real basisX: diamondW * 0.55
    readonly property real basisY: diamondH * 0.55

    function slotX(row, col) { return width / 2 + (col - row) * basisX }
    function slotY(row, col) { return height / 2 + (row + col - 2) * basisY }

    Item {
        id: field
        anchors.fill: parent

        Repeater {
            model: view.slotCount

            delegate: Item {
                id: platform

                required property int index

                readonly property int row: Math.floor(platform.index / 3)
                readonly property int col: platform.index % 3
                readonly property int workspaceId: platform.index + 1
                readonly property bool isActive: platform.workspaceId === view.activeWorkspace

                width: view.cardSide
                height: view.cardSide
                x: view.slotX(platform.row, platform.col) - width / 2
                y: view.slotY(platform.row, platform.col) - height / 2
                z: platform.isActive ? 100 : platform.row + platform.col

                // Rotate into the diamond, then squash: the two together are
                // what make a square read as a platform seen from above.
                transform: [
                    Rotation {
                        origin.x: platform.width / 2
                        origin.y: platform.height / 2
                        axis { x: 0; y: 0; z: 1 }
                        angle: 45
                    },
                    Scale {
                        origin.x: platform.width / 2
                        origin.y: platform.height / 2
                        xScale: 1.0
                        yScale: 0.54
                    }
                ]

                // Counted here so an empty platform can be drawn as an empty
                // platform: outlined rather than filled, exactly like the shell.
                property int windowCount: 0

                readonly property int margin: Math.max(4, platform.width * 0.07)
                readonly property int cellGap: Math.max(3, platform.width * 0.05)

                Rectangle {
                    anchors.fill: parent
                    radius: 12
                    color: platform.isActive ? Qt.rgba(0.08, 0.06, 0.14, 0.55)
                                             : Qt.rgba(0.04, 0.04, 0.08, 0.38)
                    border.width: 1
                    border.color: platform.windowCount > 0
                                  ? "transparent"
                                  : (platform.isActive ? (view.config ? view.config.accent : "#7CD9A2")
                                                       : Qt.rgba(1, 1, 1, 0.35))

                    Behavior on color {
                        ColorAnimation { duration: view.config ? view.config.durShort : 120 }
                    }
                    Behavior on border.color {
                        ColorAnimation { duration: view.config ? view.config.durShort : 120 }
                    }
                }

                // The windows standing on this platform. A positioner skips
                // hidden children, so filtering by workspace is just `visible`
                // -- and that works whatever kind of model the host passes in.
                Grid {
                    anchors.fill: parent
                    anchors.margins: platform.margin
                    columns: 2
                    spacing: platform.cellGap

                    Repeater {
                        model: view.model

                        delegate: Item {
                            id: miniWindow

                            required property int index
                            required property string appId
                            required property int workspace
                            required property bool minimized

                            readonly property bool onThisPlatform: miniWindow.workspace === platform.workspaceId
                            readonly property bool selected: miniWindow.index === view.currentIndex

                            visible: miniWindow.onThisPlatform
                            width: (platform.width - platform.margin * 2 - platform.cellGap) / 2
                            height: width * 0.72

                            // The deterministic per-app tint WindowCard uses, so
                            // a window is the same colour wherever it is drawn.
                            readonly property color tint: {
                                let hash = 0
                                for (let i = 0; i < miniWindow.appId.length; ++i)
                                    hash = (hash * 31 + miniWindow.appId.charCodeAt(i)) % 360
                                return Qt.hsla(hash / 360, 0.35, 0.42, 1.0)
                            }

                            // The selected window decides which platform is lit.
                            Binding {
                                target: view
                                property: "activeWorkspace"
                                value: miniWindow.workspace
                                when: miniWindow.selected
                                restoreMode: Binding.RestoreNone
                            }

                            Component.onCompleted: if (miniWindow.onThisPlatform) platform.windowCount++
                            Component.onDestruction: if (miniWindow.onThisPlatform) platform.windowCount--

                            Rectangle {
                                anchors.fill: parent
                                radius: 3
                                color: Qt.darker(miniWindow.tint, 2.2)
                                border.width: miniWindow.selected ? 2 : 1
                                border.color: miniWindow.selected
                                              ? (view.config ? view.config.accent : "#7CD9A2")
                                              : Qt.rgba(1, 1, 1, 0.55)
                                opacity: miniWindow.minimized && !miniWindow.selected ? 0.5 : 1.0
                                clip: true

                                Rectangle {
                                    width: parent.width
                                    height: Math.max(2, parent.height * 0.22)
                                    color: miniWindow.tint
                                }

                                HoverHandler {
                                    onHoveredChanged: if (hovered && !miniWindow.selected)
                                                          view.requestIndex(miniWindow.index)
                                }

                                TapHandler {
                                    onTapped: view.requestActivate(miniWindow.index)
                                }
                            }
                        }
                    }
                }
            }
        }

        // The numbers live outside the rotated items, or they would be sheared
        // along with the platform they label.
        Repeater {
            model: view.slotCount

            delegate: Text {
                id: label

                required property int index

                readonly property int row: Math.floor(label.index / 3)
                readonly property int col: label.index % 3
                readonly property bool isActive: (label.index + 1) === view.activeWorkspace

                x: view.slotX(label.row, label.col) - width / 2
                y: view.slotY(label.row, label.col) - view.diamondH / 2 - height * 0.9
                z: 50

                text: label.index + 1
                color: label.isActive ? "#ffffff" : "#88ffffff"
                opacity: label.isActive ? 1.0 : 0.45
                font.pixelSize: Math.max(9, view.diamondH * 0.26)
                font.weight: Font.Bold
            }
        }
    }
}
