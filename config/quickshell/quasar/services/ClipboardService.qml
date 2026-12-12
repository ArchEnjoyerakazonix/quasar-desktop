pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "ProcessHelper.js" as ProcessHelper

/**
 * ClipboardService
 * Quasar Wayland clipboard and cliphist manager for Quickshell.
 *
 * Features:
 * 1. Asynchronous non-blocking history querying and item decoding via cliphist.
 * 2. High-performance text and image writing to Wayland clipboard via wl-copy.
 * 3. Single-flight query coalescing preventing redundant subprocess storms.
 * 4. Zero-orphan process execution with stdin detachment and subshell exec replacement.
 */
Singleton {
    id: root

    // ==========================================
    // Public Properties
    // ==========================================

    /**
     * Number of cached entries in clipboard history.
     */
    readonly property int historyCount: m_historyEntries.length

    /**
     * Array of parsed history entries: [{ id, preview, rawPreview, mimeType, isImage, size, dimensions }, ...]
     */
    readonly property var historyEntries: m_historyEntries

    /**
     * True when an asynchronous query, decode, or clipboard operation is in flight.
     */
    readonly property bool isBusy: queryProcess.running || decodeProcess.running || actionProcess.running

    /**
     * Default number of entries to fetch when querying history.
     */
    readonly property int defaultQueryLimit: 50

    readonly property bool ready: true

    // ==========================================
    // Private State
    // ==========================================

    property var m_historyEntries: []
    property var m_pendingCallbacks: []
    property bool m_needsRefresh: false
    property var m_activeDecodeCallback: null

    // ==========================================
    // Public Signals
    // ==========================================

    signal clipboardChanged()
    signal historyUpdated(var entries)
    signal entryCopied(string id)
    signal entryDeleted(string id)
    signal historyCleared()
    signal errorOccurred(string reason)

    // ==========================================
    // Public API Methods
    // ==========================================

    /**
     * Eager initialization hook called deterministically from ShellRoot.
     */
    function init(): void {
        console.log("[ClipboardService] Initialized. Loading initial clipboard history...");
        root.queryHistory(root.defaultQueryLimit, null);
    }

    /**
     * Queries cliphist history asynchronously.
     * @param limit Maximum number of entries to return (defaults to defaultQueryLimit if <= 0).
     * @param callback Optional function(entries: array) called upon completion.
     */
    function queryHistory(limit: int, callback: var): void {
        if (typeof callback === "function") {
            root.m_pendingCallbacks.push(callback);
        }

        if (queryProcess.running) {
            // Coalesce rapid requests
            root.m_needsRefresh = true;
            return;
        }

        const maxItems = (limit && limit > 0) ? limit : root.defaultQueryLimit;
        queryProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            "bash", "-c",
            "cliphist list | head -n " + maxItems
        ];
        queryProcess.running = true;
    }

    /**
     * Copies plain text to the Wayland clipboard.
     * Uses safe positional argument passing to prevent shell injection.
     * @param text The string to copy.
     */
    function copyText(text: string): void {
        if (text === undefined || text === null) return;

        actionProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            "bash", "-c",
            "exec wl-copy \"$1\" < /dev/null",
            "_", text
        ];
        actionProcess.running = true;
        root.clipboardChanged();
    }

    /**
     * Copies an image file to the Wayland clipboard with image/png MIME type.
     * @param path Absolute path to the image file.
     */
    function copyImage(path: string): void {
        if (!path || path.trim().length === 0) return;

        actionProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            "bash", "-c",
            "exec wl-copy --type image/png < \"$1\"",
            "_", path.trim()
        ];
        actionProcess.running = true;
        root.clipboardChanged();
    }

    /**
     * Decodes a cliphist entry.
     * If callback is provided, passes decoded text content to callback(text).
     * If no callback is provided, decodes directly into wl-copy to restore clipboard state.
     * @param id Numeric cliphist item ID.
     * @param callback Optional function(content: string).
     */
    function decodeEntry(id: string, callback: var): void {
        if (!id || id.trim().length === 0) return;
        const entryId = id.trim();

        if (typeof callback === "function") {
            // Decode to string callback
            root.m_activeDecodeCallback = callback;
            decodeProcess.command = [
                ProcessHelper.WRAPPER_PATH,
                "bash", "-c",
                "exec cliphist decode \"$1\" < /dev/null",
                "_", entryId
            ];
            decodeProcess.running = true;
        } else {
            // Restore directly to Wayland clipboard
            actionProcess.command = [
                ProcessHelper.WRAPPER_PATH,
                "bash", "-c",
                "exec cliphist decode \"$1\" | wl-copy",
                "_", entryId
            ];
            actionProcess.running = true;
            root.entryCopied(entryId);
            root.clipboardChanged();
        }
    }

    /**
     * Deletes a specific item from cliphist database.
     * @param id Numeric cliphist item ID.
     * @param callback Optional function(success: bool).
     */
    function deleteEntry(id: string, callback: var): void {
        if (!id || id.trim().length === 0) return;
        const entryId = id.trim();

        actionProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            "bash", "-c",
            "exec cliphist decode \"$1\" | cliphist delete",
            "_", entryId
        ];
        actionProcess.running = true;

        // Optimistically remove from cached model
        const filtered = [];
        for (let i = 0; i < root.m_historyEntries.length; i++) {
            if (root.m_historyEntries[i].id !== entryId) {
                filtered.push(root.m_historyEntries[i]);
            }
        }
        root.m_historyEntries = filtered;
        root.entryDeleted(entryId);

        if (typeof callback === "function") {
            callback(true);
        }
    }

    /**
     * Completely wipes the cliphist clipboard history database.
     * @param callback Optional function(success: bool).
     */
    function clearHistory(callback: var): void {
        actionProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            "bash", "-c",
            "exec cliphist wipe < /dev/null"
        ];
        actionProcess.running = true;

        root.m_historyEntries = [];
        root.historyCleared();
        root.clipboardChanged();

        if (typeof callback === "function") {
            callback(true);
        }
    }

    /**
     * Refreshes the clipboard history cache.
     * Invoked via IPC hooks when external clipboard changes are detected.
     */
    function requestRefresh(): void {
        root.queryHistory(root.defaultQueryLimit, null);
        root.clipboardChanged();
    }

    // ==========================================
    // Internal Helper Methods
    // ==========================================

    /**
     * Parses a raw line from cliphist list output.
     */
    function parseCliphistLine(line: string): var {
        if (!line || line.trim().length === 0) return null;

        const tabIdx = line.indexOf('\t');
        if (tabIdx === -1) return null;

        const id = line.substring(0, tabIdx).trim();
        const rawPreview = line.substring(tabIdx + 1);
        const isImage = rawPreview.startsWith("[[ binary data");

        let mimeType = "text/plain";
        let size = "";
        let dimensions = "";
        let preview = rawPreview;

        if (isImage) {
            // Format: [[ binary data 61 KiB png 345x197 ]]
            mimeType = "image/png";
            const clean = rawPreview.replace("[[", "").replace("]]", "").trim();
            const parts = clean.split(/\s+/);
            if (parts.length >= 5) {
                size = parts[2] + " " + parts[3];
                const format = parts[4].toLowerCase();
                mimeType = (format === "png" || format === "jpeg" || format === "jpg") ? ("image/" + format) : "image/png";
                dimensions = parts[5] || "";
            }
            preview = "Image (" + size + (dimensions ? ", " + dimensions : "") + ")";
        }

        return {
            id: id,
            preview: preview,
            rawPreview: rawPreview,
            mimeType: mimeType,
            isImage: isImage,
            size: size,
            dimensions: dimensions
        };
    }

    // ==========================================
    // Subprocesses (Zero-Orphan Invariant)
    // ==========================================

    // Async query process collecting cliphist list stdout
    Process {
        id: queryProcess
        stdinEnabled: false

        stdout: StdioCollector {
            id: queryCollector
        }

        onExited: (exitCode, exitStatus) => {
            if (exitCode === 0) {
                const lines = queryCollector.text.split("\n");
                const parsed = [];
                for (let i = 0; i < lines.length; i++) {
                    const item = root.parseCliphistLine(lines[i]);
                    if (item !== null) {
                        parsed.push(item);
                    }
                }
                root.m_historyEntries = parsed;
                root.historyUpdated(parsed);

                // Flush pending callbacks
                const callbacks = root.m_pendingCallbacks;
                root.m_pendingCallbacks = [];
                for (let j = 0; j < callbacks.length; j++) {
                    callbacks[j](parsed);
                }
            } else {
                console.error("[ClipboardService] cliphist list failed with code:", exitCode);
                root.errorOccurred("cliphist list failed with exit code " + exitCode);
                root.m_pendingCallbacks = [];
            }

            // Check if another refresh was queued during execution
            if (root.m_needsRefresh) {
                root.m_needsRefresh = false;
                root.queryHistory(root.defaultQueryLimit, null);
            }
        }
    }

    // Async decode process collecting single item text
    Process {
        id: decodeProcess
        stdinEnabled: false

        stdout: StdioCollector {
            id: decodeCollector
        }

        onExited: (exitCode, exitStatus) => {
            const cb = root.m_activeDecodeCallback;
            root.m_activeDecodeCallback = null;

            if (exitCode === 0 && cb) {
                cb(decodeCollector.text);
            } else if (cb) {
                cb(null);
            }
        }
    }

    // Single-flight general action process (copyText, copyImage, delete, clear, restore)
    Process {
        id: actionProcess
        stdinEnabled: false

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                console.warn("[ClipboardService] Clipboard action failed with code:", exitCode);
            }
        }
    }

    // ==========================================
    // Destruction Lifecycle Teardown
    // ==========================================

    Component.onDestruction: {
        if (queryProcess.running) queryProcess.running = false;
        if (decodeProcess.running) decodeProcess.running = false;
        if (actionProcess.running) actionProcess.running = false;
    }
}
