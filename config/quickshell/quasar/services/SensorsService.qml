pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * SensorsService.qml — every temperature the machine will admit to.
 *
 * The bar shows one number because a bar has room for one number, but the
 * package sensor is rarely the one that throttles first. This reads all of
 * them, labelled the way the driver labels them.
 *
 * Sampled only while something is looking: a popover that is closed does not
 * need a hwmon walk every three seconds.
 */
Singleton {
    id: root

    /// [{ chip, label, celsius, critical }], hottest first.
    property var sensors: []
    property bool ready: false

    /// Set by whatever is displaying them; sampling stops when it goes false.
    property bool watching: false

    readonly property real hottest: root.sensors.length > 0 ? root.sensors[0].celsius : -1

    function refresh(): void {
        if (!scan.running)
            scan.running = true;
    }

    Process {
        id: scan
        command: ["sh", "-c",
            // One walk of the hwmon tree, printing chip, label and value per
            // line. `paste`-free on purpose: the shell here is /bin/sh.
            "for chip in /sys/class/hwmon/hwmon*; do "
            + "  name=$(cat \"$chip/name\" 2>/dev/null || echo hwmon); "
            + "  for input in \"$chip\"/temp*_input; do "
            + "    [ -e \"$input\" ] || continue; "
            + "    base=${input%_input}; "
            + "    label=$(cat \"${base}_label\" 2>/dev/null || basename \"$base\"); "
            + "    value=$(cat \"$input\" 2>/dev/null) || continue; "
            + "    crit=$(cat \"${base}_crit\" 2>/dev/null || echo 0); "
            + "    printf '%s\\t%s\\t%s\\t%s\\n' \"$name\" \"$label\" \"$value\" \"$crit\"; "
            + "  done; "
            + "done"]

        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                const lines = String(text).split("\n");
                for (let i = 0; i < lines.length; i++) {
                    if (lines[i].trim() === "")
                        continue;
                    const parts = lines[i].split("\t");
                    if (parts.length < 3)
                        continue;
                    const celsius = Math.round(Number(parts[2]) / 1000);
                    // Drivers report a few sensors that are plainly not
                    // temperatures; anything outside this range is noise.
                    if (!(celsius > 0 && celsius < 150))
                        continue;
                    const critical = Math.round(Number(parts[3] || 0) / 1000);
                    out.push({
                        chip: parts[0],
                        label: parts[1],
                        celsius: celsius,
                        critical: critical > celsius ? critical : 100
                    });
                }
                out.sort((a, b) => b.celsius - a.celsius);
                root.sensors = out;
                root.ready = true;
            }
        }
    }

    Timer {
        interval: 3000
        repeat: true
        running: root.watching
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
