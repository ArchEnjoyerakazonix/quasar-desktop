pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../services"
import "../widgets"

BarTextButton {
    id: root

    required property string screenName
    readonly property string menuId: "shortcuts"
    readonly property bool menuOpen: root.visible && MenuBarService.isOpen(root.menuId, root.screenName)

    title: LocaleService.t("bar.shortcuts", "Shortcuts")
    icon: "keyboard"
    widgetKey: "menu_shortcuts"
    active: root.menuOpen

    onClicked: MenuBarService.click(root.menuId, root.screenName)
    onContainsMouseChanged: {
        if (root.containsMouse)
            MenuBarService.hoverSwitch(root.menuId, root.screenName);
    }

    function exec(cmd) {
        MenuBarService.closeAll();
        Quickshell.execDetached(cmd);
    }

    PopupCard {
        anchorItem: root
        weldable: true
        open: root.menuOpen
        cardWidth: 284
        onDismissed: MenuBarService.close(root.menuId, root.screenName)

        content: [
            MenuItemRow {
                icon: "search"
                label: LocaleService.t("bar.shortcuts.launcher", "Launcher")
                sequence: "SUPER+SPACE"
                strong: true
                onTriggered: root.exec([(Quickshell.env("HOME") + "/.local/bin/launch_quasar.sh")])
            },
            MenuItemRow {
                icon: "content_paste"
                label: LocaleService.t("bar.shortcuts.clipboard", "Clipboard History")
                sequence: "SUPER+V"
                accent: AppearanceService.colSecondary
                onTriggered: root.exec([(Quickshell.env("HOME") + "/.local/bin/launch_quasar_clipboard.sh")])

            },
            MenuItemRow {
                icon: "screenshot_region"
                label: LocaleService.t("bar.shortcuts.screenshot", "Region Screenshot")
                sequence: "SUPER+SHIFT+S"
                accent: AppearanceService.colTertiary
                onTriggered: {
                    ScreenshotManager.captureRegion();
                }
            },
            MenuSeparator {},
            MenuItemRow {
                icon: "grid_view"
                label: LocaleService.t("bar.shortcuts.switcher", "Window Switcher")
                sequence: "SUPER"
                onTriggered: {
                    MenuBarService.closeAll();
                    GlobalService.toggleOverview();
                }
            },
            MenuItemRow {
                icon: "settings"
                label: LocaleService.t("bar.shortcuts.settings", "Settings Hub")
                sequence: "SUPER+I"
                accent: AppearanceService.colPrimary
                onTriggered: {
                    MenuBarService.closeAll();
                    GlobalService.openSettingsHub();
                }
            },
            MenuSeparator {},
            MenuItemRow {
                icon: "tune"
                label: LocaleService.t("bar.shortcuts.manage", "Manage Shortcuts...")
                strong: true
                onTriggered: {
                    MenuBarService.closeAll();
                    GlobalService.openSettingsHub("quasar-settings://input/shortcuts");
                }
            }
        ]
    }
}
