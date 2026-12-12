pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "ProcessHelper.js" as ProcessHelper

/**
 * SystemMonitorService.qml — Quasar Quickshell Hardware Utilization Monitor Singleton
 *
 * Efficiently reads /proc/stat and /proc/meminfo at low overhead (1.5s interval).
 * Emits reactive CPU, RAM, and Swap metrics for status bar and system popups.
 */
Singleton {
    id: root

    // =========================================================================
    // Reactive Properties
    // =========================================================================
    property real cpuUsage: 0.0      // 0.0 - 1.0
    property int cpuPercent: 0       // 0 - 100

    property real memUsage: 0.0      // 0.0 - 1.0
    property int memPercent: 0       // 0 - 100
    property real memUsedGb: 0.0
    property real memTotalGb: 0.0

    property real swapUsage: 0.0     // 0.0 - 1.0
    property int swapPercent: 0      // 0 - 100
    property real swapUsedGb: 0.0
    property real swapTotalGb: 0.0

    /// -1 until a sensor has actually been read: a made-up 52°C looks like a
    /// working thermometer and is worse than an empty dial.
    property int tempC: -1

    property real diskUsage: 0.0     // 0.0 - 1.0
    property int diskPercent: 0      // 0 - 100
    property real diskUsedGb: 0.0
    property real diskTotalGb: 0.0

    // ── What the popovers need that a single percentage cannot say ──────────

    /// Per-core load, 0..1 each. A machine at 25% is either idling on four
    /// cores or pinned on one, and only this tells them apart.
    property var coreUsage: []

    /// The last minute of total load, oldest first, for the sparkline.
    property var cpuHistory: []
    readonly property int historyLength: 60

    /// Memory is not one number: what a page cache holds is available, and
    /// showing it as "used" is why every memory readout looks alarming.
    property real memCachedGb: 0.0
    property real memBuffersGb: 0.0
    property real memFreeGb: 0.0

    /// Time spent stalled on memory, from the kernel's pressure counters.
    /// The honest reason to look at swap: how full it is says much less.
    property real memPressure10: 0.0
    property real memPressure60: 0.0
    property real memPressure300: 0.0
    property bool hasPressure: false

    property var _prevCoreTotals: ({})
    property var _prevCoreIdles: ({})

    property bool ready: false

    // Internal state for CPU delta calculation
    property real _prevTotal: 0.0
    property real _prevIdle: 0.0

    function init(): void {
        if (root.ready) return;
        root.ready = true;
        sampleProcess.running = true;
        sampleTimer.start();
        tempProcess.running = true;
        diskProcess.running = true;
    }

    function sample(): void {
        if (!sampleProcess.running) {
            sampleProcess.running = true;
        }
    }

    Timer {
        id: sampleTimer
        interval: 1500
        repeat: true
        running: true
        onTriggered: root.sample()
    }

    Process {
        id: sampleProcess
        stdinEnabled: false
        command: [
            ProcessHelper.WRAPPER_PATH,
            "bash", "-c",
            "cat /proc/stat /proc/meminfo /proc/pressure/memory 2>/dev/null < /dev/null"
        ]

        stdout: StdioCollector {
            id: statCollector
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0 || !statCollector.text) return;

            const text = statCollector.text;
            const lines = text.split("\n");
            let cpuLine = "";
            let memTotal = 0, memAvail = 0, swapTotal = 0, swapFree = 0;
            let memFree = 0, memCached = 0, memBuffers = 0;
            const cores = [];

            for (let i = 0; i < lines.length; i++) {
                const l = lines[i];
                if (/^cpu\d+ /.test(l)) {
                    cores.push(l);
                } else if (l.startsWith("MemFree:")) {
                    memFree = parseInt(l.replace(/\D+/g, ""), 10) || 0;
                } else if (l.startsWith("Cached:")) {
                    memCached = parseInt(l.replace(/\D+/g, ""), 10) || 0;
                } else if (l.startsWith("Buffers:")) {
                    memBuffers = parseInt(l.replace(/\D+/g, ""), 10) || 0;
                } else if (l.startsWith("some avg10=")) {
                    const m = /some avg10=([\d.]+) avg60=([\d.]+) avg300=([\d.]+)/.exec(l);
                    if (m) {
                        root.memPressure10 = parseFloat(m[1]);
                        root.memPressure60 = parseFloat(m[2]);
                        root.memPressure300 = parseFloat(m[3]);
                        root.hasPressure = true;
                    }
                }
                if (l.startsWith("cpu ")) {
                    cpuLine = l;
                } else if (l.startsWith("MemTotal:")) {
                    memTotal = parseInt(l.replace(/\D+/g, ""), 10) || 0;
                } else if (l.startsWith("MemAvailable:")) {
                    memAvail = parseInt(l.replace(/\D+/g, ""), 10) || 0;
                } else if (l.startsWith("SwapTotal:")) {
                    swapTotal = parseInt(l.replace(/\D+/g, ""), 10) || 0;
                } else if (l.startsWith("SwapFree:")) {
                    swapFree = parseInt(l.replace(/\D+/g, ""), 10) || 0;
                }
            }

            // 1. Calculate CPU Usage from /proc/stat
            if (cpuLine.length > 0) {
                const parts = cpuLine.trim().split(/\s+/).slice(1).map(Number);
                const idle = (parts[3] || 0) + (parts[4] || 0);
                let total = 0;
                for (let j = 0; j < parts.length; j++) {
                    total += parts[j] || 0;
                }

                if (root._prevTotal > 0 && total > root._prevTotal) {
                    const totalDelta = total - root._prevTotal;
                    const idleDelta = idle - root._prevIdle;
                    const usage = Math.max(0.0, Math.min(1.0, 1.0 - (idleDelta / totalDelta)));
                    root.cpuUsage = usage;
                    root.cpuPercent = Math.round(usage * 100);

                    const history = root.cpuHistory.slice();
                    history.push(usage);
                    while (history.length > root.historyLength)
                        history.shift();
                    root.cpuHistory = history;
                }
                root._prevTotal = total;
                root._prevIdle = idle;
            }

            // 1b. Per-core deltas, same arithmetic as the aggregate.
            if (cores.length > 0) {
                const prevTotals = root._prevCoreTotals;
                const prevIdles = root._prevCoreIdles;
                const usage = [];
                for (let c = 0; c < cores.length; c++) {
                    const fields = cores[c].trim().split(/\s+/);
                    const key = fields[0];
                    const nums = fields.slice(1).map(Number);
                    const idle = (nums[3] || 0) + (nums[4] || 0);
                    let total = 0;
                    for (let n = 0; n < nums.length; n++)
                        total += nums[n] || 0;

                    const prevTotal = prevTotals[key] || 0;
                    const prevIdle = prevIdles[key] || 0;
                    if (prevTotal > 0 && total > prevTotal) {
                        const dTotal = total - prevTotal;
                        const dIdle = idle - prevIdle;
                        usage.push(Math.max(0, Math.min(1, 1 - dIdle / dTotal)));
                    } else {
                        usage.push(0);
                    }
                    prevTotals[key] = total;
                    prevIdles[key] = idle;
                }
                root._prevCoreTotals = prevTotals;
                root._prevCoreIdles = prevIdles;
                if (usage.length > 0)
                    root.coreUsage = usage;
            }

            // 2. Calculate RAM Usage from /proc/meminfo
            if (memTotal > 0) {
                const usedKb = Math.max(0, memTotal - memAvail);
                root.memUsedGb = (usedKb / (1024 * 1024));
                root.memTotalGb = (memTotal / (1024 * 1024));
                root.memUsage = Math.max(0.0, Math.min(1.0, usedKb / memTotal));
                root.memPercent = Math.round(root.memUsage * 100);
                root.memCachedGb = memCached / (1024 * 1024);
                root.memBuffersGb = memBuffers / (1024 * 1024);
                root.memFreeGb = memFree / (1024 * 1024);
            }

            // 3. Calculate Swap Usage from /proc/meminfo
            if (swapTotal > 0) {
                const usedSwapKb = Math.max(0, swapTotal - swapFree);
                root.swapUsedGb = (usedSwapKb / (1024 * 1024));
                root.swapTotalGb = (swapTotal / (1024 * 1024));
                root.swapUsage = Math.max(0.0, Math.min(1.0, usedSwapKb / swapTotal));
                root.swapPercent = Math.round(root.swapUsage * 100);
            } else {
                root.swapUsedGb = 0;
                root.swapTotalGb = 0;
                root.swapUsage = 0;
                root.swapPercent = 0;
            }
        }
    }

    // ── Package temperature ─────────────────────────────────────────────────
    //
    // hwmon numbering is assigned in probe order and moves between boots, so
    // the sensor is found by driver name rather than by a fixed hwmonN path.
    Process {
        id: tempProcess
        command: ["sh", "-c",
            "for f in /sys/class/hwmon/hwmon*/name; do "
            + "case \"$(cat \"$f\" 2>/dev/null)\" in "
            + "coretemp|k10temp|zenpower|cpu_thermal) "
            + "t=$(cat \"${f%name}temp1_input\" 2>/dev/null) && [ -n \"$t\" ] && echo $((t/1000)) && exit;; "
            + "esac; done; "
            + "t=$(cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null) && [ -n \"$t\" ] && echo $((t/1000))"]
        stdout: StdioCollector {
            onStreamFinished: {
                const value = parseInt(String(text).trim(), 10);
                if (!isNaN(value) && value > 0 && value < 150)
                    root.tempC = value;
            }
        }
    }

    Timer {
        interval: 3000
        repeat: true
        running: root.ready
        onTriggered: if (!tempProcess.running) tempProcess.running = true
    }

    // ── Root filesystem ─────────────────────────────────────────────────────
    Process {
        id: diskProcess
        command: ["sh", "-c", "df -kP / | awk 'NR==2 {print $3, $2}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = String(text).trim().split(/\s+/).map(Number);
                if (parts.length < 2 || !(parts[1] > 0))
                    return;
                root.diskUsedGb = parts[0] / (1024 * 1024);
                root.diskTotalGb = parts[1] / (1024 * 1024);
                root.diskUsage = Math.max(0, Math.min(1, parts[0] / parts[1]));
                root.diskPercent = Math.round(root.diskUsage * 100);
            }
        }
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.ready
        onTriggered: if (!diskProcess.running) diskProcess.running = true
    }
}
