pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

/**
 * MenuBarService.qml — the one slot that decides which surface is down.
 *
 * The shell shows exactly one surface at a time, and this key is the only
 * thing that enforces it: whatever is not enrolled here cannot be closed by
 * something else opening. Two families live in it:
 *
 *   "<menuId>@<screen>"          the menu strip -- files, window, tasks, ...
 *   "readout:<what>@<screen>"    the bar's telemetry popovers -- clock, cpu, ...
 *
 * They share the slot but not the hover behaviour: sliding across the menu
 * titles swaps menus, and a readout holding the key must not arm that.
 */
Singleton {
    id: root

    // "<menuId>@<screenName>", e.g. "files@HDMI-A-1". Empty string = nothing open.
    property string activeKey: ""
    property string hoverOpenedKey: ""

    /// A key held by a bar readout rather than by a menu-strip title.
    function isReadoutKey(k) {
        return k.startsWith("readout:");
    }

    function key(menuId, screenName) {
        return `${menuId}@${screenName}`;
    }

    function isOpen(menuId, screenName) {
        return root.activeKey === root.key(menuId, screenName);
    }

    function open(menuId, screenName) {
        root.activeKey = root.key(menuId, screenName);
        root.hoverOpenedKey = "";
    }

    function close(menuId, screenName) {
        if (root.isOpen(menuId, screenName)) {
            root.activeKey = "";
            root.hoverOpenedKey = "";
        }
    }

    function click(menuId, screenName) {
        const k = root.key(menuId, screenName);
        if (root.activeKey === k) {
            if (root.hoverOpenedKey === k) {
                root.hoverOpenedKey = "";
                return;
            }
            root.activeKey = "";
            root.hoverOpenedKey = "";
        } else {
            root.activeKey = k;
            root.hoverOpenedKey = "";
        }
    }

    function toggle(menuId, screenName) {
        root.click(menuId, screenName);
    }

    function hoverSwitch(menuId, screenName) {
        const k = root.key(menuId, screenName);
        // Only a menu hands over on hover. A clock popover being down is not
        // an invitation to open Files by walking the pointer past it.
        if (root.isReadoutKey(root.activeKey))
            return;
        if (root.activeKey !== "" && root.activeKey !== k && root.activeKey.endsWith(`@${screenName}`)) {
            root.activeKey = k;
            root.hoverOpenedKey = k;
        }
    }

    function closeAll() {
        root.activeKey = "";
        root.hoverOpenedKey = "";
    }

    // Drives macOS hover-switching: once a menu is open on this screen,
    // sliding across sibling titles swaps the popup without a second click.
    function anyOpenOn(screenName) {
        return !root.isReadoutKey(root.activeKey)
            && root.activeKey.endsWith(`@${screenName}`);
    }
}
