pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Hyprland
import "../services"
import "../widgets"

BarTextButton {
    id: root

    required property string screenName
    readonly property string menuId: "window"
    readonly property bool menuOpen: root.visible && MenuBarService.isOpen(root.menuId, root.screenName)

    title: LocaleService.t("bar.window", "Window")
    icon: "space_dashboard"
    widgetKey: "menu_window"
    active: root.menuOpen

    onClicked: MenuBarService.click(root.menuId, root.screenName)
    onContainsMouseChanged: {
        if (root.containsMouse)
            MenuBarService.hoverSwitch(root.menuId, root.screenName);
    }

    function run(luaExpr) {
        MenuBarService.closeAll();
        Hyprland.dispatch(luaExpr);
    }

    PopupCard {
        anchorItem: root
        weldable: true
        open: root.menuOpen
        cardWidth: 284
        onDismissed: MenuBarService.close(root.menuId, root.screenName)

        content: [
            MenuItemRow {
                icon: "fullscreen"
                label: LocaleService.t("bar.window.fullscreen", "Toggle Fullscreen")
                sequence: "SUPER+Z"
                onTriggered: root.run("hl.dsp.window.fullscreen({ mode = 'fullscreen', action = 'toggle' })")
            },
            MenuItemRow {
                icon: "picture_in_picture_alt"
                label: LocaleService.t("bar.window.float_tile", "Float / Tile")
                sequence: "SUPER+ALT+Space"
                accent: AppearanceService.colSecondary
                onTriggered: root.run("hl.dsp.window.float({ action = 'toggle' })")
            },
            MenuItemRow {
                icon: "center_focus_weak"
                label: LocaleService.t("bar.window.center", "Center Window")
                accent: AppearanceService.colSecondary
                onTriggered: root.run("hl.dsp.window.center()")
            },
            MenuItemRow {
                icon: "push_pin"
                label: LocaleService.t("bar.window.pin", "Pin Window")
                accent: AppearanceService.colTertiary
                onTriggered: root.run("hl.dsp.window.pin()")
            },
            MenuSeparator {},
            MenuItemRow {
                icon: "close"
                label: LocaleService.t("bar.window.close", "Close Active Window")
                sequence: "SUPER+Q"
                strong: true
                danger: true
                onTriggered: root.run("hl.dsp.window.close()")
            }
        ]
    }
}
