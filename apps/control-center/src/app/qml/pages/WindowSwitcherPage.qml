import QtQuick
import QtQuick.Layouts
import Quasar.App
import Quasar.Core
import Quasar.Switcher

// Every control on this page is bound to a real key in settings.json.
// Writes are instant in memory, debounced 400 ms on disk and undoable.
PageScaffold {
    id: page

    SettingsValue {
        id: switcherStyle
        path: "windowManager.switcher.style"
        label: qsTr("Switcher style changed")
        // The live preview above answers the click already; a toast on top of
        // it only covers the page while the style is being tried out.
        silent: true
    }

    readonly property string style: switcherStyle.value ?? "isometric3d"

    // ---- live preview (P4) ------------------------------------------------
    SwitcherConfig {
        id: previewConfig

        // Only the style is a real setting now. The rest of this object keeps
        // its own defaults: the three layouts are distinct arrangements, not one
        // grid with knobs, so there is nothing left to tune from here.
        style: page.style

        accent: Theme.primary
        surfaceColor: Theme.surface
        textColor: Theme.onSurfaceColor
        radius: Theme.radiusCard
        reduceMotion: Theme.reduceMotion
    }

    DummyWindowModel { id: previewWindows }

    SettingsGroup {
        title: qsTr("Live preview")

        PreviewSurface {
            // Without this the surface has no width inside the group's layout,
            // and the preview collapses to nothing -- which is what it has been
            // doing on this page all along.
            Layout.fillWidth: true
            aspect: 16 / 9
            // Capped so the three style tiles sit fully on screen underneath:
            // the preview is here to be compared against them, not scrolled past.
            maxHeight: 320
            caption: qsTr("Synthetic windows — the real switcher components running live")
            live: true

            SwitcherView {
                anchors.fill: parent
                preview: true
                config: previewConfig
                model: previewWindows
            }
        }
    }

    SettingsGroup {
        title: qsTr("Switcher style")

        Flow {
            Layout.fillWidth: true
            spacing: 12

            StyleTile {
                label: qsTr("3D Isometric")
                caption: qsTr("Tilted stack with depth and reflections")
                selected: page.style === "isometric3d"
                onClicked: switcherStyle.value = "isometric3d"

                // The same diamond field the shell draws, in miniature: the
                // tile is the first thing the eye compares against the desktop.
                Item {
                    anchors.centerIn: parent
                    width: 160
                    height: 90

                    Repeater {
                        model: 9

                        Rectangle {
                            readonly property int row: Math.floor(index / 3)
                            readonly property int col: index % 3
                            readonly property bool occupied: index === 4 || index === 1 || index === 5

                            width: 30
                            height: 30
                            radius: 4
                            x: 80 + (col - row) * 23 - 15
                            y: 45 + (row + col - 2) * 12.5 - 15
                            z: index === 4 ? 10 : row + col

                            color: index === 4 ? Theme.primary
                                               : (occupied ? Theme.surfaceContainerHighest : "transparent")
                            border.width: 1
                            border.color: occupied ? "transparent" : Theme.outlineVariant

                            transform: [
                                Rotation { origin.x: 15; origin.y: 15; angle: 45 },
                                Scale { origin.x: 15; origin.y: 15; yScale: 0.54 }
                            ]
                        }
                    }
                }
            }

            StyleTile {
                label: qsTr("Activities Overview")
                caption: qsTr("Workspace strip above, windows below")
                selected: page.style === "gnome"
                onClicked: switcherStyle.value = "gnome"

                // Three bands, the way GNOME stacks them: search, the strip of
                // workspaces, then the windows of the chosen one.
                Column {
                    anchors.centerIn: parent
                    spacing: 6

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 70; height: 10; radius: 5
                        color: Theme.surfaceContainerHighest
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 5
                        Repeater {
                            model: 3
                            Rectangle {
                                width: 34; height: 20; radius: 3
                                color: index === 1 ? Theme.primary : Theme.surfaceContainerHighest
                            }
                        }
                    }

                    Grid {
                        anchors.horizontalCenter: parent.horizontalCenter
                        columns: 2
                        spacing: 6
                        Repeater {
                            model: 4
                            Rectangle {
                                width: 52; height: 24; radius: 3
                                color: Theme.surface
                                border.width: index === 0 ? 1 : 0
                                border.color: Theme.primary
                            }
                        }
                    }
                }
            }

            StyleTile {
                label: qsTr("Windows Switcher")
                caption: qsTr("Centred panel, thumbnails in a grid")
                selected: page.style === "windows"
                onClicked: switcherStyle.value = "windows"

                // The panel-inside-the-screen shape and the icon-and-title line
                // above each thumbnail are what tell this style apart at a glance.
                Rectangle {
                    anchors.centerIn: parent
                    width: 158
                    height: 84
                    radius: 8
                    color: Theme.surfaceContainerHighest
                    border.width: 1
                    border.color: Theme.outlineVariant

                    Grid {
                        anchors.centerIn: parent
                        columns: 3
                        spacing: 8

                        Repeater {
                            model: 6

                            Column {
                                spacing: 2

                                Row {
                                    spacing: 3
                                    Rectangle {
                                        width: 4; height: 4; radius: 1
                                        color: index === 0 ? Theme.primary : Theme.outlineVariant
                                    }
                                    Rectangle {
                                        width: 24; height: 3; radius: 1.5
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: Theme.outlineVariant
                                    }
                                }

                                Rectangle {
                                    width: 40; height: 22; radius: 3
                                    color: Theme.surface
                                    border.width: index === 0 ? 1 : 0
                                    border.color: Theme.primary
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
