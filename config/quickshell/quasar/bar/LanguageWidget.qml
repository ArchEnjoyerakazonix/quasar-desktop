pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../services"
import "../widgets"

RippleButton {
    id: root

    required property string screenName
    readonly property string menuId: "language"
    readonly property bool menuOpen: MenuBarService.isOpen(root.menuId, root.screenName)

    // Current active layout code ("US", "RU", etc.)
    property string activeLayoutCode: "US"
    property int activeLayoutIndex: 0

    implicitHeight: 18
    implicitWidth: 26
    buttonRadius: 5
    colBackground: (root.menuOpen || root.containsMouse)
        ? Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.80)
        : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.45)
    colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.80)

    Behavior on colBackground { ColorAnimation { duration: 120 } }

    onClicked: MenuBarService.toggle(root.menuId, root.screenName)


    // Fetch active layout from hyprctl (single clean line)
    Process {
        id: layoutFetcher
        command: [
            "python3", "-c",
            "import json, subprocess\n" +
            "try:\n" +
            "    d = json.loads(subprocess.check_output(['hyprctl', 'devices', '-j']))\n" +
            "    km = next((k['active_keymap'] for k in d.get('keyboards', []) if k.get('main')), '')\n" +
            "    if not km and d.get('keyboards'): km = d['keyboards'][0].get('active_keymap', '')\n" +
            "    print('RU' if 'Russian' in km or 'ru' in km.lower() else 'US')\n" +
            "except Exception:\n" +
            "    print('US')\n"
        ]
        stdout: SplitParser {
            onRead: data => {
                const trimmed = data.trim();
                if (trimmed === "RU" || trimmed === "US") {
                    root.activeLayoutCode = trimmed;
                    root.activeLayoutIndex = (trimmed === "RU" ? 1 : 0);
                }
            }
        }
    }

    function refreshLayout(): void {
        if (!layoutFetcher.running) layoutFetcher.running = true;
    }

    // Switch layout function
    function switchLayout(idx: int): void {
        MenuBarService.closeAll();
        Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", idx.toString()]);
        root.activeLayoutIndex = idx;
        root.activeLayoutCode = (idx === 1) ? "RU" : "US";
        refreshLayout();
    }

    // Redirect to Quasar Settings -> Input/Layouts
    function openLanguageSettings(): void {
        MenuBarService.closeAll();
        Quickshell.execDetached(["quasar-control-center", "quasar-settings://input/layouts"]);
    }

    // Update immediately on Hyprland keyboard layout events (e.g. Alt+Shift)
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event && event.name === "activelayout") {
                const str = String(event.data || "").toLowerCase();
                if (str.includes("russian") || str.includes("custom_ru") || str.includes("ru")) {
                    root.activeLayoutCode = "RU";
                    root.activeLayoutIndex = 1;
                } else if (str.includes("english") || str.includes("us")) {
                    root.activeLayoutCode = "US";
                    root.activeLayoutIndex = 0;
                }
                root.refreshLayout();
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.refreshLayout()
    }

    Component.onCompleted: root.refreshLayout()

    // Top bar text label: "US" / "RU"
    StyledText {
        anchors.centerIn: parent
        text: root.activeLayoutCode
        font.family: AppearanceService.fontFamilyMono
        font.pixelSize: (typeof AppearanceService !== "undefined" && AppearanceService.fontSize) ? AppearanceService.fontSize.small : 11
        font.weight: Font.DemiBold
        color: (root.containsMouse || root.menuOpen) ? AppearanceService.colPrimary : AppearanceService.colOnSurface
        Behavior on color { ColorAnimation { duration: (typeof AppearanceService !== "undefined" && AppearanceService.anim) ? AppearanceService.anim.fast : 110 } }
    }

    // Dropdown popup window
    PopupCard {
        anchorItem: root
        weldable: true
        open: root.menuOpen
        cardWidth: 232
        onDismissed: MenuBarService.close(root.menuId, root.screenName)

        content: [
            MenuItemRow {
                icon: "language"
                label: "English (US)"
                strong: root.activeLayoutIndex === 0
                accent: root.activeLayoutIndex === 0 ? AppearanceService.colPrimary : AppearanceService.colSecondary
                detail: root.activeLayoutIndex === 0 ? "✓" : ""
                onTriggered: root.switchLayout(0)
            },
            MenuItemRow {
                icon: "language"
                label: "Russian (custom_ru)"
                strong: root.activeLayoutIndex === 1
                accent: root.activeLayoutIndex === 1 ? AppearanceService.colPrimary : AppearanceService.colSecondary
                detail: root.activeLayoutIndex === 1 ? "✓" : ""
                onTriggered: root.switchLayout(1)
            },
            MenuSeparator {},
            MenuItemRow {
                icon: "settings"
                label: LocaleService.t("bar.language.settings", "Add language / Settings...")
                sequence: "SUPER+I"
                accent: AppearanceService.colPrimary
                onTriggered: root.openLanguageSettings()
            }
        ]
    }
}
