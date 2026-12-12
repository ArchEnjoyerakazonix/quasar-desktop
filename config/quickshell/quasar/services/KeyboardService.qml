pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

/**
 * KeyboardService.qml — which layouts exist and which one is on.
 *
 * The bar has always known the active layout's name; it never knew what else
 * was configured, so the readout could report but not offer a choice.
 */
Singleton {
    id: root

    /// ["us", "custom_ru"] — as configured on the main keyboard.
    property var layouts: []
    property string activeKeymap: ""
    property string mainDevice: ""

    property int activeIndex: 0

    function formatLayoutName(code: string): string {
        const c = String(code).trim().toLowerCase();
        if (c === "us") return "English (US)";
        if (c === "custom_ru" || c === "ru") return "Russian (Phonetic)";
        if (c === "de") return "German (DE)";
        if (c === "fr") return "French (FR)";
        if (c === "ua") return "Ukrainian (UA)";
        return code;
    }

    /// Two letters for the bar, from the active keymap's language.
    readonly property string shortName: {
        const f = root.activeKeymap;
        if (f.indexOf("Russian") !== -1) return "RU";
        if (f.indexOf("English") !== -1) return "EN";
        if (f.indexOf("German") !== -1) return "DE";
        if (f.indexOf("French") !== -1) return "FR";
        if (f.indexOf("Spanish") !== -1) return "ES";
        if (f.indexOf("Ukrainian") !== -1) return "UA";
        return f.substring(0, 2).toUpperCase();
    }

    function refresh(): void {
        if (!devices.running)
            devices.running = true;
    }

    function next(): void {
        if (root.mainDevice === "")
            return;
        switchProc.command = ["hyprctl", "switchxkblayout", root.mainDevice, "next"];
        switchProc.running = true;
    }

    function select(index: int): void {
        if (root.mainDevice === "" || index < 0)
            return;
        switchProc.command = ["hyprctl", "switchxkblayout", root.mainDevice, String(index)];
        switchProc.running = true;
    }

    Process {
        id: switchProc
        onExited: root.refresh()
    }

    Process {
        id: devices
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    const keyboards = data.keyboards || [];
                    for (let i = 0; i < keyboards.length; i++) {
                        const k = keyboards[i];
                        if (!k.main)
                            continue;
                        root.mainDevice = k.name || "";
                        root.activeKeymap = k.active_keymap || "";
                        if (typeof k.active_layout_index === "number")
                            root.activeIndex = k.active_layout_index;
                        root.layouts = String(k.layout || "").split(",")
                            .map(l => l.trim()).filter(l => l !== "");
                        break;
                    }
                } catch (e) {
                    // A malformed reply is not worth clearing what we had.
                }
            }
        }
    }


    Connections {
        target: typeof Hyprland !== "undefined" ? Hyprland : null
        function onRawEvent(event) {
            if (event && event.name === "activelayout")
                root.refresh();
        }
    }

    Component.onCompleted: root.refresh()
}
