import QtQuick

// Activities Overview: the search field, the strip of workspaces, and the
// chosen workspace drawn large with its neighbours peeking in at the edges.
//
// The shell draws each workspace as a *desktop* -- the wallpaper with the
// windows where they actually are. A preview has no compositor geometry to
// work from, so it lays the synthetic windows out in the same proportions the
// real one would produce: a large one and its smaller companions, never a grid
// of equal cards. Getting that wrong is what made the first version of the real
// overview look like a different style altogether.
Item {
    id: view

    property var config: null
    property var model: null
    property int currentIndex: 0

    signal requestIndex(int index)
    signal requestActivate(int index)

    readonly property int itemCount: model ? (model.count !== undefined ? model.count : 0) : 0
    readonly property color accent: config ? config.accent : "#7CD9A2"
    readonly property color ink: config ? config.textColor : "#FFFFFF"

    // Workspaces come from the model's own workspace column, plus the spare one
    // the overview always keeps at the end.
    property var workspaceIds: [1, 2, 3]
    property int shownWorkspace: 1

    readonly property real aspect: 16 / 10
    readonly property int pad: Math.max(8, Math.round(height * 0.035))
    readonly property int stripH: Math.round(height * 0.13)
    readonly property int searchH: Math.max(16, Math.round(height * 0.075))

    // ---- search -----------------------------------------------------------
    Rectangle {
        id: search

        anchors.horizontalCenter: parent.horizontalCenter
        y: view.pad
        width: Math.min(parent.width * 0.34, 190)
        height: view.searchH
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.08)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.12)

        Row {
            anchors.centerIn: parent
            spacing: 5

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 7; height: 7; radius: 3.5
                color: "transparent"
                border.width: 1.4
                border.color: Qt.rgba(1, 1, 1, 0.5)
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Type to search")
                color: Qt.rgba(1, 1, 1, 0.5)
                font.pixelSize: Math.max(7, view.searchH * 0.42)
            }
        }
    }

    // ---- workspace strip ---------------------------------------------------
    Row {
        id: strip

        anchors.horizontalCenter: parent.horizontalCenter
        y: search.y + view.searchH + view.pad * 0.8
        height: view.stripH
        spacing: 6

        Repeater {
            model: view.workspaceIds

            delegate: Rectangle {
                id: wsCard

                required property int modelData
                readonly property bool current: wsCard.modelData === view.shownWorkspace

                height: view.stripH
                width: Math.round(view.stripH * view.aspect)
                radius: 4
                color: Qt.rgba(0.04, 0.05, 0.06, 1)
                border.width: wsCard.current ? 1.6 : 1
                border.color: wsCard.current ? view.accent : Qt.rgba(1, 1, 1, 0.12)
                clip: true

                Behavior on border.color { ColorAnimation { duration: 140 } }

                // A couple of window shapes, so a used workspace looks used.
                Repeater {
                    model: wsCard.modelData === 3 ? 0 : (wsCard.modelData === 2 ? 1 : 2)

                    Rectangle {
                        required property int index
                        x: 3 + index * (wsCard.width * 0.34)
                        y: wsCard.height * 0.22
                        width: wsCard.width * 0.42
                        height: wsCard.height * 0.5
                        radius: 2
                        color: Qt.rgba(0.09, 0.10, 0.12, 0.95)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.12)
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: view.shownWorkspace = wsCard.modelData
                }
            }
        }
    }

    // ---- the chosen workspace, large --------------------------------------
    Item {
        id: stage

        anchors.horizontalCenter: parent.horizontalCenter
        y: strip.y + view.stripH + view.pad
        width: parent.width
        height: parent.height - stage.y - view.pad

        readonly property real canvasW: Math.min(view.width * 0.54, stage.height * view.aspect)
        readonly property real canvasH: stage.canvasW / view.aspect
        readonly property int at: Math.max(0, view.workspaceIds.indexOf(view.shownWorkspace))

        Row {
            spacing: Math.round(stage.canvasW * 0.06)
            y: (stage.height - stage.canvasH) / 2
            x: stage.width / 2 - stage.canvasW / 2
               - stage.at * (stage.canvasW + Math.round(stage.canvasW * 0.06))

            Behavior on x {
                NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
            }

            Repeater {
                model: view.workspaceIds

                delegate: Rectangle {
                    id: canvas

                    required property int modelData
                    readonly property bool current: canvas.modelData === view.shownWorkspace

                    width: stage.canvasW
                    height: stage.canvasH
                    radius: 8
                    color: Qt.rgba(0.04, 0.05, 0.06, 1)
                    clip: true

                    // No frame here either: brightness says which one is chosen.
                    opacity: canvas.current ? 1.0 : 0.45
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    // The windows of this workspace, in the uneven arrangement a
                    // real desktop has.
                    Repeater {
                        model: view.model

                        delegate: Item {
                            id: slot

                            required property int index
                            required property string appId
                            required property string title
                            required property bool minimized
                            required property string thumbnail
                            required property int workspace

                            visible: slot.workspace === canvas.modelData
                            readonly property bool selected: slot.index === view.currentIndex

                            // Two layouts only: the first window of a workspace
                            // takes the middle, the rest tuck to the right.
                            readonly property bool primary: {
                                let first = -1;
                                for (let i = 0; i < view.itemCount; i++) {
                                    if (i === slot.index) break;
                                    first = i;
                                }
                                return slot.index === 0 || first < 0;
                            }

                            x: slot.primary ? canvas.width * 0.08 : canvas.width * 0.56
                            y: slot.primary ? canvas.height * 0.14
                                            : canvas.height * (0.12 + (slot.index % 3) * 0.3)
                            width: slot.primary ? canvas.width * 0.5 : canvas.width * 0.36
                            height: slot.primary ? canvas.height * 0.66 : canvas.height * 0.26

                            WindowCard {
                                anchors.fill: parent
                                config: view.config
                                appId: slot.appId
                                title: slot.title
                                thumbnail: (view.config && view.config.liveThumbnails) ? slot.thumbnail : ""
                                minimized: slot.minimized
                                selected: slot.selected
                                showTitle: false

                                scale: slot.selected ? 1.04 : 1.0
                                Behavior on scale {
                                    NumberAnimation { duration: 130; easing.type: Easing.OutCubic }
                                }

                                HoverHandler {
                                    onHoveredChanged: if (hovered && !slot.selected)
                                                          view.requestIndex(slot.index)
                                }

                                TapHandler {
                                    onTapped: view.requestActivate(slot.index)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
