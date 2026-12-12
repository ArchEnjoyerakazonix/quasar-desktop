import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    // Not readonly, and not a plain binding: Settings.value() is a call, so
    // this would never re-evaluate when the copy of this switch on the Home
    // page is flipped. Seeded once, then kept in step from the change signal.
    property bool syncEnabled: Settings.value("appearance.themeSync.enabled") !== false

    Connections {
        target: Settings
        function onValueChanged(path, value) {
            if (path === "appearance.themeSync.enabled")
                page.syncEnabled = (value !== false)
        }
    }

    /// A target follows unless it has been turned off, and never while the
    /// master is off.
    function _sync(target) {
        return page.syncEnabled && Settings.value("appearance.themeSync." + target) !== false
    }

    // Live Desktop Preview reflecting accent
    DesktopPreviewCard {
        accentColor: ColorPalette.accentColor || Theme.primary
    }

    // Color Source & Material You
    SettingsGroup {
        title: qsTr("Accent color source")

        ComboBoxRow {
            symbol: "sparkles"
            heading: qsTr("Color generation mode")
            subtitle: qsTr("How the desktop system palette is generated")
            model: ["Dynamic (Material You from Wallpaper)", "Curated Accent Palette", "Custom HEX Color"]
            currentIndex: ColorPalette.mode === "dynamic" ? 0 : (ColorPalette.mode === "curated" ? 1 : 2)
            onActivated: index => {
                if (index === 0)
                    ColorPalette.mode = "dynamic"
                else if (index === 1)
                    ColorPalette.mode = "curated"
                else if (index === 2)
                    ColorPalette.mode = "custom"
            }
        }

        ComboBoxRow {
            symbol: "sliders"
            heading: qsTr("Contrast level")
            subtitle: qsTr("Accessibility luminance contrast for UI elements")
            model: ["Standard Contrast", "Medium Contrast", "High Contrast"]
            currentIndex: ColorPalette.contrast === "medium" ? 1 : (ColorPalette.contrast === "high" ? 2 : 0)
            onActivated: index => {
                if (index === 0)
                    ColorPalette.contrast = "standard"
                else if (index === 1)
                    ColorPalette.contrast = "medium"
                else if (index === 2)
                    ColorPalette.contrast = "high"
            }
        }
    }

    // Curated Swatches
    SettingsGroup {
        title: qsTr("Curated accents")

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 90
            radius: Theme.radiusCard
            color: Theme.surfaceContainer

            RowLayout {
                anchors.centerIn: parent
                spacing: 12

                Repeater {
                    model: ColorPalette.curatedColors

                    delegate: AbstractButton {
                        implicitWidth: 40
                        implicitHeight: 40

                        readonly property bool isSelected: ColorPalette.accentColor.toUpperCase() === modelData.color.toUpperCase()

                        background: Rectangle {
                            radius: 20
                            color: modelData.color
                            border.width: isSelected ? 3 : (hovered ? 2 : 0)
                            border.color: isSelected ? Theme.onSurfaceColor : Theme.hoverLayer
                            scale: pressed ? 0.9 : (hovered ? 1.08 : 1.0)
                            Behavior on scale { NumberAnimation { duration: Theme.durShort } }
                        }

                        contentItem: GfIcon {
                            anchors.centerIn: parent
                            name: "sparkles"
                            size: 16
                            color: "#FFFFFF"
                            visible: isSelected
                        }

                        onClicked: {
                            ColorPalette.applyCuratedAccent(modelData.color)
                        }
                    }
                }
            }
        }

        SettingRow {
            symbol: "colors"
            heading: qsTr("Custom HEX accent")
            subtitle: ColorPalette.accentColor || qsTr("Choose custom color")

            Rectangle {
                width: 32
                height: 32
                radius: 16
                color: ColorPalette.accentColor || Theme.primary
                border.width: 1
                border.color: Theme.outline

                TapHandler {
                    onTapped: colorDialog.open()
                }
            }
        }
    }

    // ---- where the generated palette goes -----------------------------------
    //
    // One seed makes one palette, and each of these decides whether a given
    // part of the desktop wears it. The master switch is the honest place to
    // turn the whole idea off: with it off nothing is regenerated at all, so
    // every colour on the machine is the one it was last given.
    SettingsGroup {
        title: qsTr("Follow the wallpaper")

        SwitchRow {
            symbol: "sparkles"
            highlightKey: "appearance.themeSync.enabled"
            heading: qsTr("Dynamic colour")
            subtitle: qsTr("Regenerate the palette whenever the wallpaper changes. Off, nothing is regenerated and everything keeps the colours it has.")
            checked: page.syncEnabled
            onToggled: Settings.setValue("appearance.themeSync.enabled", checked)
        }

        SwitchRow {
            symbol: "sliders"
            highlightKey: "appearance.themeSync.shell"
            enabled: page.syncEnabled
            heading: qsTr("The shell")
            subtitle: qsTr("Bar, widgets, control centre and popups. Off, the colours picked by hand on the taskbar pages stand -- they are never overwritten, only overridden.")
            checked: page._sync("shell")
            onToggled: Settings.setValue("appearance.themeSync.shell", checked)
        }

        SwitchRow {
            symbol: "desktop"
            highlightKey: "appearance.themeSync.borders"
            enabled: page.syncEnabled
            heading: qsTr("Window borders")
            subtitle: qsTr("The focused window's border in Hyprland")
            checked: page._sync("borders")
            onToggled: {
                Settings.setValue("appearance.themeSync.borders", checked)
                ColorPalette.colorizeBorders = checked
            }
        }

        SwitchRow {
            symbol: "rocket"
            highlightKey: "appearance.themeSync.launcher"
            enabled: page.syncEnabled
            heading: qsTr("The launcher")
            subtitle: qsTr("Quasar's theme. Picking a preset in its theme selector overrides this until the palette changes again.")
            checked: page._sync("launcher")
            onToggled: Settings.setValue("appearance.themeSync.launcher", checked)
        }

        SwitchRow {
            symbol: "settings"
            highlightKey: "appearance.themeSync.settingsApp"
            enabled: page.syncEnabled
            heading: qsTr("This application")
            subtitle: qsTr("Settings wears the same palette as the desktop it configures")
            checked: page._sync("settingsApp")
            onToggled: Settings.setValue("appearance.themeSync.settingsApp", checked)
        }

        SwitchRow {
            symbol: "app-window"
            highlightKey: "appearance.themeSync.desktopApps"
            enabled: page.syncEnabled
            heading: qsTr("Other applications")
            subtitle: qsTr("GTK, kitty, rofi, mako, nvim and the keyboard's lighting, through the matugen templates configured for them")
            checked: page._sync("desktopApps")
            onToggled: Settings.setValue("appearance.themeSync.desktopApps", checked)
        }
    }

    ColorDialog {
        id: colorDialog
        title: qsTr("Choose accent color")
        selectedColor: ColorPalette.accentColor || Theme.primary
        onAccepted: {
            ColorPalette.applyCustomAccent(selectedColor.toString())
        }
    }
}
