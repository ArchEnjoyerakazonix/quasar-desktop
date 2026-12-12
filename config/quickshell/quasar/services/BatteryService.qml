pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * BatteryService.qml — charge, and the two things people actually want.
 *
 * A percentage answers almost nothing. How long is left depends on what the
 * machine is drawing right now, and whether the number can be trusted at all
 * depends on how much capacity the cell has lost: this pack reports a full
 * charge well under what it was built with, and a "100%" on it is not the
 * same hour it used to be.
 */
Singleton {
    id: root

    property bool present: false
    property int percent: -1
    /// "Charging" | "Discharging" | "Full" | "Not charging" | "Unknown"
    property string status: "Unknown"

    /// Watts, positive whichever way the energy is going.
    property real powerW: 0
    property real energyNowWh: 0
    property real energyFullWh: 0
    property real energyDesignWh: 0

    readonly property bool charging: root.status === "Charging"
    readonly property bool full: root.status === "Full"

    /// How much of the original capacity the cell still holds, 0..1.
    readonly property real health: root.energyDesignWh > 0
        ? Math.max(0, Math.min(1, root.energyFullWh / root.energyDesignWh))
        : 0

    /// Hours until empty, or until full when charging. -1 when the draw is
    /// too small to divide by -- an estimate from noise is worse than none.
    readonly property real hoursRemaining: {
        if (root.powerW < 0.5)
            return -1;
        if (root.charging)
            return Math.max(0, (root.energyFullWh - root.energyNowWh) / root.powerW);
        return Math.max(0, root.energyNowWh / root.powerW);
    }

    function formatRemaining(): string {
        if (root.full)
            return LocaleService.t("battery.full", "Fully charged");
        if (root.hoursRemaining < 0)
            return "";
        const total = Math.round(root.hoursRemaining * 60);
        const h = Math.floor(total / 60);
        const m = total % 60;
        const tail = root.charging ? LocaleService.t("battery.until_full", "until full") : LocaleService.t("battery.remaining", "remaining");
        const hUnit = LocaleService.t("units.h", "h ");
        const mUnit = LocaleService.t("units.m", "m");
        const timeStr = h > 0 ? (h + hUnit + m + mUnit) : (m + mUnit);
        return `${timeStr} ${tail}`.trim();
    }

    function init(): void {
        if (!poll.running)
            poll.running = true;
    }

    Process {
        id: poll
        command: ["sh", "-c",
            "for b in /sys/class/power_supply/BAT*; do "
            + "  [ -d \"$b\" ] || continue; "
            + "  printf '%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n' "
            + "    \"$(cat \"$b/capacity\" 2>/dev/null || echo -1)\" "
            + "    \"$(cat \"$b/status\" 2>/dev/null || echo Unknown)\" "
            + "    \"$(cat \"$b/power_now\" 2>/dev/null || cat \"$b/current_now\" 2>/dev/null || echo 0)\" "
            + "    \"$(cat \"$b/energy_now\" 2>/dev/null || cat \"$b/charge_now\" 2>/dev/null || echo 0)\" "
            + "    \"$(cat \"$b/energy_full\" 2>/dev/null || cat \"$b/charge_full\" 2>/dev/null || echo 0)\" "
            + "    \"$(cat \"$b/energy_full_design\" 2>/dev/null || cat \"$b/charge_full_design\" 2>/dev/null || echo 0)\"; "
            + "  break; "
            + "done"]

        stdout: StdioCollector {
            onStreamFinished: {
                const line = String(text).trim();
                if (line === "") {
                    root.present = false;
                    return;
                }
                const p = line.split("\t");
                if (p.length < 6)
                    return;
                root.present = true;
                root.percent = parseInt(p[0], 10);
                root.status = p[1] || "Unknown";
                // The kernel reports microwatts and microwatt-hours.
                root.powerW = Number(p[2]) / 1e6;
                root.energyNowWh = Number(p[3]) / 1e6;
                root.energyFullWh = Number(p[4]) / 1e6;
                root.energyDesignWh = Number(p[5]) / 1e6;
            }
        }
    }

    Timer {
        interval: 10000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: if (!poll.running) poll.running = true
    }
}
