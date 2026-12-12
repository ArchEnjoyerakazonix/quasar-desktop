pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * CustomizeSubpage.qml — which quick toggles the panel shows.
 *
 * Two groups, and the split is the point. Wi-Fi and Bluetooth are always on
 * and cannot be turned off: a control centre whose radios can be hidden is one
 * you cannot fix the radios from, and that is exactly the state you are in when
 * you go looking for them. Everything else is yours to add or drop.
 *
 * The choice is written to settings.json, so it survives a restart and can be
 * edited by hand like everything else in this shell.
 */
Rectangle {
    id: root

    signal backRequested()

    color: "transparent"

    // Everything the panel knows how to show. Each entry says what it is and
    // why you might want it -- a list of bare names tells you nothing about
    // what "Keep awake" would do to your machine.
    readonly property var catalogue: [
        { id: "wifi",       icon: "wifi",                label: "Wi-Fi",        hint: "Networks and connection",      fixed: true },
        { id: "bluetooth",  icon: "bluetooth",           label: "Bluetooth",    hint: "Devices and pairing",          fixed: true },
        { id: "performance",icon: "speed",               label: "Performance",  hint: "Power profile: saver to turbo", fixed: false },
        { id: "dnd",        icon: "do_not_disturb_on",   label: "Do Not Disturb", hint: "Holds notifications back",   fixed: false },
        { id: "nightlight", icon: "nightlight",          label: "Night light",  hint: "Warms the screen to 4000K",    fixed: false },
        { id: "keepawake",  icon: "coffee",              label: "Keep awake",   hint: "Pauses the idle timer",        fixed: false },
        { id: "mic",        icon: "mic",                 label: "Microphone",   hint: "Mute every input at once",     fixed: false },
        { id: "airplane",   icon: "airplanemode_active", label: "Airplane",     hint: "Blocks every radio via rfkill", fixed: false },
        { id: "record",     icon: "videocam",            label: "Record",       hint: "Screen capture to ~/Videos",   fixed: false },
        { id: "theme",      icon: "dark_mode",           label: "Theme",        hint: "Switch light and dark",        fixed: false },
        { id: "wallpaper",  icon: "wallpaper",           label: "Wallpapers",   hint: "Opens the picker",             fixed: false },
        { id: "tasks",      icon: "checklist",           label: "Tasks",        hint: "Opens the planner",            fixed: false },
        { id: "lock",       icon: "lock",                label: "Lock",         hint: "Locks the screen",             fixed: false }
    ]

    function toggle(id: string): void {
        const list = (AppearanceService.quickTiles || []).slice();
        const at = list.indexOf(id);
        if (at === -1) list.push(id);
        else list.splice(at, 1);
        AppearanceService.setQuickTiles(list);
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // ---- header ---------------------------------------------------------
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            RippleButton {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                buttonRadius: 16
                colBackground: "transparent"
                colBackgroundHover: Qt.alpha(AppearanceService.colOnSurface, 0.10)
                onClicked: root.backRequested()

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "arrow_back"
                    iconSize: 18
                    color: AppearanceService.colOnSurface
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    text: LocaleService.t("quick.customize", "Customize")
                    font.pixelSize: AppearanceService.fontSize.medium
                    font.weight: AppearanceService.fontWeight.sectionTitle
                    color: AppearanceService.colOnSurface
                }

                StyledText {
                    text: LocaleService.t("quick.customize_shown", "%1 of %2 shown")
                        .replace("%1", AppearanceService.quickTiles.length + 2)
                        .replace("%2", root.catalogue.length)
                    font.pixelSize: AppearanceService.fontSize.tiny
                    color: AppearanceService.colOnSurfaceVariant
                }
            }
        }

        // ---- the list -------------------------------------------------------
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: listCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: listCol
                width: parent.width
                spacing: 4

                Repeater {
                    model: root.catalogue

                    delegate: Rectangle {
                        id: row

                        required property var modelData
                        readonly property bool on: AppearanceService.isTileOn(row.modelData.id)

                        Layout.fillWidth: true
                        implicitHeight: 46
                        radius: AppearanceService.rounding.medium
                        color: rowHover.hovered && !row.modelData.fixed
                            ? Qt.alpha(AppearanceService.colOnSurface, 0.08)
                            : Qt.alpha(AppearanceService.colOnSurface, 0.035)
                        Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 11

                            MaterialSymbol {
                                text: row.modelData.icon
                                iconSize: 18
                                color: row.on ? AppearanceService.colPrimary
                                              : AppearanceService.colOnSurfaceVariant
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                StyledText {
                                    text: LocaleService.t("quick." + row.modelData.id, row.modelData.label)
                                    font.pixelSize: AppearanceService.fontSize.small
                                    font.weight: AppearanceService.fontWeight.itemStrong
                                    color: AppearanceService.colOnSurface
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: LocaleService.t("customize.hint." + row.modelData.id, row.modelData.hint)
                                    font.pixelSize: AppearanceService.fontSize.tiny
                                    color: AppearanceService.colOnSurfaceVariant
                                    elide: Text.ElideRight
                                }
                            }

                            // A lock, not a disabled switch: a switch you cannot
                            // move reads as broken, a lock reads as decided.
                            MaterialSymbol {
                                visible: row.modelData.fixed
                                text: "lock"
                                iconSize: 15
                                color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.6)
                            }

                            CCSwitch {
                                visible: !row.modelData.fixed
                                checked: row.on
                                onToggled: root.toggle(row.modelData.id)
                            }
                        }

                        HoverHandler { id: rowHover }
                        TapHandler {
                            enabled: !row.modelData.fixed
                            onTapped: root.toggle(row.modelData.id)
                        }
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    Layout.leftMargin: 4
                    text: LocaleService.t("customize.fixed_note", "Wi-Fi and Bluetooth stay: they are what you come here to fix.")
                    font.pixelSize: AppearanceService.fontSize.tiny
                    color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.7)
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
}
