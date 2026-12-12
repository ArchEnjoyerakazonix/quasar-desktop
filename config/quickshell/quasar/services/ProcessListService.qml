pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * ProcessListService.qml — who is spending the machine's time and memory.
 *
 * A load figure tells you the machine is busy; this tells you what to close.
 * Sampled only while a popover is watching, because `ps` over every process
 * is not something to run every two seconds for nobody.
 */
Singleton {
    id: root

    /// [{ name, pid, cpu, rssGb }]
    property var byCpu: []
    property var byMemory: []
    /// [{ proto, port, addr, name, pid }]
    property var ports: []
    property bool ready: false

    property bool watching: false

    function refresh(): void {
        if (!list.running)
            list.running = true;
        if (!portsProc.running)
            portsProc.running = true;
    }

    function killProcess(pid: int, force: bool): void {
        if (!(pid > 0))
            return;
        Quickshell.execDetached(["kill", force ? "-9" : "-15", String(pid)]);
        killRefreshTimer.restart();
    }

    Timer {
        id: killRefreshTimer
        interval: 300
        repeat: false
        onTriggered: root.refresh()
    }

    Process {
        id: list
        // One pass, sorted by CPU; memory order is taken from the same rows.
        command: ["sh", "-c",
            "ps -eo comm=,pid=,pcpu=,rss= --sort=-pcpu | head -n 50"]

        stdout: StdioCollector {
            onStreamFinished: {
                const rows = [];
                const lines = String(text).split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (line === "")
                        continue;
                    const f = line.split(/\s+/);
                    if (f.length < 4)
                        continue;
                    // comm can contain spaces; the last three fields are ours.
                    const rss = Number(f[f.length - 1]);
                    const cpu = Number(f[f.length - 2]);
                    const pid = parseInt(f[f.length - 3], 10);
                    const name = f.slice(0, f.length - 3).join(" ");
                    if (!(pid > 0))
                        continue;
                    rows.push({
                        name: name,
                        pid: pid,
                        cpu: cpu,
                        rssGb: rss / (1024 * 1024)
                    });
                }

                root.byCpu = rows.slice(0, 8);

                const byMem = rows.slice();
                byMem.sort((a, b) => b.rssGb - a.rssGb);
                root.byMemory = byMem.slice(0, 8);
                root.ready = true;
            }
        }
    }

    Process {
        id: portsProc
        command: ["sh", "-c", "ss -H -tulnp 2>/dev/null"]

        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                const seen = {};
                const lines = String(text).split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (line === "")
                        continue;
                    const f = line.split(/\s+/);
                    if (f.length < 5)
                        continue;
                    const proto = f[0].toUpperCase();
                    const local = f[4];
                    const lastColon = local.lastIndexOf(":");
                    if (lastColon < 0)
                        continue;
                    const port = parseInt(local.slice(lastColon + 1), 10);
                    if (!(port > 0))
                        continue;
                    const addr = local.slice(0, lastColon);

                    let name = "system";
                    let pid = 0;
                    const m = line.match(/users:\(\("([^"]+)",pid=(\d+)/);
                    if (m) {
                        name = m[1];
                        pid = parseInt(m[2], 10) || 0;
                    }

                    const key = proto + ":" + port + ":" + pid;
                    if (seen[key])
                        continue;
                    seen[key] = true;
                    out.push({
                        proto: proto,
                        port: port,
                        addr: addr,
                        name: name,
                        pid: pid
                    });
                }
                out.sort((a, b) => {
                    const ap = a.pid > 0 ? 0 : 1;
                    const bp = b.pid > 0 ? 0 : 1;
                    if (ap !== bp) return ap - bp;
                    return a.port - b.port;
                });
                root.ports = out;
            }
        }
    }

    Timer {
        interval: 4000
        repeat: true
        running: root.watching
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
