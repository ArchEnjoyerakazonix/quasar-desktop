pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "ProcessHelper.js" as ProcessHelper
import "."

/**
 * QuasarService.qml — Quasar Quasar Theme Read-Merge-Write Synchronizer
 *
 * Implements:
 * 1. Automatic synchronization of active Material Design 3 tokens to ~/.config/quasar/theme.json.
 * 2. Robust stdin-based JSON streaming to avoid shell-escaping and special character corruption.
 * 3. Atomic read-merge-write to preserve non-color settings (window geometry, font, opacity).
 * 4. Subprocess execution wrapped with pdeathsig_wrapper (zero-orphan invariant).
 * 5. IPC endpoints for manual sync and status inquiry.
 */
Singleton {
    id: root

    // =========================================================================
    // Public Properties
    // =========================================================================
    property string themePath: Quickshell.env("HOME") + "/.config/quasar/theme.json"
    /// Follows "Sync the Quasar launcher's theme" in settings.
    readonly property bool autoSync: AppearanceService.themeSyncEnabled
                                    && AppearanceService.themeSyncQuasar
    property int syncCount: 0
    property string lastSyncedAt: ""
    property string lastError: ""
    property bool isSyncing: false

    // =========================================================================
    // Signals
    // =========================================================================
    signal syncCompleted(string timestamp)
    signal syncFailed(string error)

    // =========================================================================
    // Subprocess Runner (Zero Orphan Wrapper)
    // =========================================================================
    Process {
        id: syncProcess

        stdout: StdioCollector { id: syncStdout }
        stderr: StdioCollector { id: syncStderr }

        onExited: (exitCode, exitStatus) => {
            root.isSyncing = false;
            if (exitCode === 0) {
                // The writer reports back when it deliberately left the file
                // alone, so the log does not claim a sync that did not happen.
                const skipped = String(syncStdout.text).trim() === "skipped";
                root.syncCount += skipped ? 0 : 1;
                root.lastSyncedAt = new Date().toISOString();
                root.lastError = "";
                console.log(skipped
                    ? "[QuasarService] Theme unchanged since the last sync, leaving " + root.themePath + " alone"
                    : "[QuasarService] Theme synchronized successfully to " + root.themePath);
                if (!skipped)
                    root.syncCompleted(root.lastSyncedAt);
                // fastfetch reads the file this process has just written.
                // Launched next to the writer instead of after it, it won the
                // race by about two milliseconds and re-read the previous
                // palette -- which is how a red desktop kept a green fastfetch.
                if (root.autoSync && !skipped)
                    root.syncFastfetch();
            } else {
                const err = (syncStderr.text || syncStdout.text || "Process exited with code " + exitCode).trim();
                root.lastError = err;
                console.warn("[QuasarService] Failed to synchronize theme: " + err);
                root.syncFailed(err);
            }
        }
    }

    // =========================================================================
    // Public API
    // =========================================================================
    function init(): void {
        console.log("[QuasarService] Initializing Quasar Theme Synchronization Service...");
        if (root.autoSync && AppearanceService.ready && AppearanceService.paletteIsDerived) {
            syncTheme();
        }
    }

    function syncTheme(): void {
        if (syncProcess.running) return;

        root.isSyncing = true;

        // A stamp of the palette this write represents, kept in the file it
        // writes. A preset chosen by hand in the theme selector replaces the
        // colours but leaves the stamp: on the next start the palette has not
        // moved, the stamps match, and the manual choice is left alone. Change
        // the wallpaper or the accent and the stamps differ, so the palette
        // wins again -- which is the point of having the switch on.
        const stamp = String(AppearanceService.colPrimary) + "|"
                    + String(AppearanceService.colSurfaceContainerLowest) + "|"
                    + AppearanceService.mode;

        const payload = JSON.stringify({
            "accentColor": String(AppearanceService.colPrimary),
            "backgroundColor": String(AppearanceService.colSurfaceContainerLowest),
            "borderColor": String(AppearanceService.colOutlineVariant),
            "cardColor": String(AppearanceService.colSurfaceContainer),
            "textColor": String(AppearanceService.colOnSurface),
            "secondaryTextColor": String(AppearanceService.colOnSurfaceVariant),
            "presetName": "Quasar M3 Dynamic",
            "quasarPaletteStamp": stamp
        });

        // The payload travels as an argument, not down stdin.
        //
        // It used to be streamed: the process was started, then written to. The
        // write never arrived, so python sat in readline() forever -- one stuck
        // process per shell start, and a theme that had never once been synced
        // since the code was written. argv has no such handshake to lose, and
        // no escaping problem either, since it is not passed through a shell.
        const pyScript = `
import json, os, sys
path = os.path.expanduser("~/.config/quasar/theme.json")
try:
    incoming = json.loads(sys.argv[1])
except Exception as e:
    sys.stderr.write(f"Error parsing theme payload: {e}\\n")
    sys.exit(1)

data = {}
if os.path.exists(path):
    try:
        with open(path, "r", encoding="utf-8") as f:
            data = json.load(f)
    except Exception as e:
        data = {}

# Same palette as the last write: whatever is in the file now was either put
# there by us or chosen deliberately since, and both should survive.
if data.get("quasarPaletteStamp") == incoming.get("quasarPaletteStamp"):
    print("skipped")
    sys.exit(0)

for k, v in incoming.items():
    data[k] = v

os.makedirs(os.path.dirname(path), exist_ok=True)
tmp_path = path + ".tmp"
with open(tmp_path, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=4)
os.replace(tmp_path, path)
`;

        syncProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            "python3", "-c", pyScript, payload
        ];

        syncProcess.running = true;
    }

    // fastfetch is not a live client of the palette -- it reads its config at
    // start -- so its files are rewritten whenever the palette moves, from the
    // same theme.json this service has just produced.
    Process {
        id: fastfetchSync
        command: ["python3", Quickshell.env("HOME") + "/.config/fastfetch/theme-sync.py"]
    }

    function syncFastfetch(): void {
        if (!fastfetchSync.running)
            fastfetchSync.running = true;
    }

    // Auto-sync whenever AppearanceService updates its palette
    Connections {
        target: AppearanceService
        function onPaletteChanged() {
            // The built-in fallback is applied at every start and on every
            // failed generation; writing it out would replace the user's theme
            // with a default nobody chose.
            if (root.autoSync && AppearanceService.paletteIsDerived) {
                // syncFastfetch() is not called here: it is chained to the
                // write finishing, in syncProcess.onExited.
                root.syncTheme();
            }
        }
    }

    Component.onDestruction: {
        if (syncProcess.running) {
            syncProcess.running = false;
        }
    }
}
