pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../widgets"

/**
 * BrightnessPopover.qml — the screen, and the keys if they light up.
 *
 * Dragging happens here rather than only on the bar, because a two-pixel-tall
 * capsule is not a control anyone wants to aim at.
 */
ReadoutPopover {
    id: root

    symbol: "brightness_6"
    title: LocaleService.t("popover.brightness.title", "Brightness")
    level: BrightnessService.screenBrightness
    accent: AppearanceService.colTertiary
    caption: ""
    headline: Math.round(BrightnessService.screenBrightness * 100) + "%"

    PopoverSlider {
        Layout.fillWidth: true
        label: LocaleService.t("popover.brightness.screen", "Screen")
        symbol: "light_mode"
        value: BrightnessService.screenBrightness
        onMoved: (v) => BrightnessService.setScreenBrightness(v)
    }

    PopoverSlider {
        Layout.fillWidth: true
        visible: BrightnessService.hasKeyboardBacklight
        label: LocaleService.t("popover.brightness.keyboard", "Keyboard")
        symbol: "keyboard"
        value: BrightnessService.kbdMax > 0 ? BrightnessService.kbdRaw / BrightnessService.kbdMax : 0
        onMoved: (v) => BrightnessService.setKbdBrightness(v)
    }

    // Compact Night Light Row
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 32
        radius: 8
        color: DesktopToggles.nightLight ? Qt.alpha(AppearanceService.colPrimary, 0.16)
             : (nlHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.08) : Qt.alpha(AppearanceService.colOnSurface, 0.04))
        border.width: 1
        border.color: DesktopToggles.nightLight ? AppearanceService.colPrimary : Qt.alpha(AppearanceService.colOutlineVariant, 0.4)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8

            MaterialSymbol {
                text: DesktopToggles.nightLight ? "nightlight" : "wb_sunny"
                iconSize: 16
                color: DesktopToggles.nightLight ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
            }

            StyledText {
                text: LocaleService.t("quick.nightlight", "Night light")
                font.pixelSize: AppearanceService.fontSize.body
                font.weight: Font.Medium
                color: AppearanceService.colOnSurface
            }

            Item { Layout.fillWidth: true }

            StyledText {
                text: DesktopToggles.nightLight ? "4000K" : LocaleService.t("quick.off", "Off")
                font.pixelSize: AppearanceService.fontSize.tiny
                color: AppearanceService.colOnSurfaceVariant
            }
        }

        HoverHandler { id: nlHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: DesktopToggles.toggleNightLight() }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: AppearanceService.colOutlineVariant
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 6

        Repeater {
            model: [10, 25, 50, 75, 100]

            Rectangle {
                required property int modelData
                readonly property bool isCurrent:
                    Math.abs(BrightnessService.screenBrightness * 100 - modelData) < 3

                Layout.fillWidth: true
                implicitHeight: 26
                radius: 8
                color: isCurrent ? Qt.alpha(AppearanceService.colPrimary, 0.20)
                     : presetHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.10)
                     : "transparent"
                border.width: 1
                border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.7)
                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                StyledText {
                    anchors.centerIn: parent
                    text: modelData + "%"
                    font.family: AppearanceService.fontFamilyMono
                    font.pixelSize: AppearanceService.fontSize.tiny
                    color: parent.isCurrent ? AppearanceService.colPrimary
                                            : AppearanceService.colOnSurfaceVariant
                }

                HoverHandler { id: presetHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: BrightnessService.setScreenBrightness(modelData / 100) }
            }
        }
    }
}
