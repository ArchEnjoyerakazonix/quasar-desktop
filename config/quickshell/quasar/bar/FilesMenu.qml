pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../services"
import "../widgets"

BarTextButton {
    id: root

    required property string screenName
    readonly property string menuId: "files"
    readonly property bool menuOpen: root.visible && MenuBarService.isOpen(root.menuId, root.screenName)
    readonly property string home: Quickshell.env("HOME")

    title: LocaleService.t("bar.files", "Files")
    icon: "folder"
    widgetKey: "menu_files"
    active: root.menuOpen

    onClicked: MenuBarService.click(root.menuId, root.screenName)

    // macOS behaviour: with a menu already open, hovering a sibling switches to it
    onContainsMouseChanged: {
        if (root.containsMouse)
            MenuBarService.hoverSwitch(root.menuId, root.screenName);
    }

    PopupCard {
        anchorItem: root
        weldable: true
        open: root.menuOpen
        cardWidth: AppearanceService.popup.menuWidth
        onDismissed: MenuBarService.close(root.menuId, root.screenName)

        content: [
            MenuItemRow {
                icon: "folder_open"
                label: LocaleService.t("bar.files.open_dolphin", "Open Dolphin")
                sequence: "SUPER+E"
                strong: true
                onTriggered: {
                    MenuBarService.closeAll();
                    Quickshell.execDetached(["dolphin"]);
                }
            },
            MenuSeparator {},
            MenuItemRow {
                icon: "home"
                label: LocaleService.t("bar.files.home", "Home Folder (~)")
                accent: AppearanceService.colSecondary
                onTriggered: {
                    MenuBarService.closeAll();
                    Quickshell.execDetached(["dolphin", root.home]);
                }
            },
            MenuItemRow {
                icon: "download"
                label: LocaleService.t("bar.files.downloads", "Downloads")
                accent: AppearanceService.colTertiary
                onTriggered: {
                    MenuBarService.closeAll();
                    Quickshell.execDetached(["dolphin", `${root.home}/Downloads`]);
                }
            },
            MenuItemRow {
                icon: "description"
                label: LocaleService.t("bar.files.documents", "Documents")
                accent: AppearanceService.colTertiary
                onTriggered: {
                    MenuBarService.closeAll();
                    Quickshell.execDetached(["dolphin", `${root.home}/Documents`]);
                }
            },
            MenuSeparator {},
            MenuItemRow {
                icon: "terminal"
                label: LocaleService.t("bar.files.terminal", "Terminal Here")
                sequence: "SUPER+RETURN"
                onTriggered: {
                    MenuBarService.closeAll();
                    Quickshell.execDetached(["kitty", "--directory", root.home]);
                }
            }
        ]
    }
}
