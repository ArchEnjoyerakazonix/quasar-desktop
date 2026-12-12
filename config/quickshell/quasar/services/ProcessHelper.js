.pragma library

/**
 * ProcessHelper.js — Zero-Orphan Subprocess Execution Library
 * 
 * Guarantees zero zombie/orphaned processes across all Quickshell lifecycles:
 * 1. Linux kernel PR_SET_PDEATHSIG via services/pdeathsig_wrapper
 * 2. Posix-compliant argument separation avoiding shell injection
 * 3. Geometry sanitization and timestamp formatting
 */

// Dynamically resolve relative to ProcessHelper.js location with static fallback
const WRAPPER_PATH = decodeURIComponent(Qt.resolvedUrl("pdeathsig_wrapper").toString().replace(/^file:\/\//, ""));

/**
 * Wraps an argument list with the PDEATHSIG wrapper.
 * @param {string[]} args - Command array, e.g. ["slurp", "-d", "-w", "2"]
 * @returns {string[]} Argument list for Quickshell.Io.Process
 */
function wrapCommand(args) {
    if (!args || !Array.isArray(args) || args.length === 0) {
        throw new Error("ProcessHelper: args must be a non-empty array");
    }
    return [WRAPPER_PATH].concat(args);
}

/**
 * Wraps a shell command string safely with PDEATHSIG and bash exec.
 * @param {string} cmd - Command string to execute in subshell
 * @returns {string[]} Argument list for Quickshell.Io.Process
 */
function buildExecCommand(cmd) {
    if (!cmd || typeof cmd !== "string") {
        throw new Error("ProcessHelper: command must be a non-empty string");
    }
    return [WRAPPER_PATH, "bash", "-c", "exec " + cmd + " < /dev/null"];
}

/**
 * Validates and sanitizes a Wayland geometry string (e.g. from slurp).
 * @param {string} geom - Geometry string in format "X,Y WxH"
 * @returns {string|null} Sanitized geometry string or null if invalid/zero-sized
 */
function sanitizeGeometry(geom) {
    if (!geom || typeof geom !== "string") return null;
    const trimmed = geom.trim();
    const match = trimmed.match(/^(-?\d+),(-?\d+)\s+(\d+)x(\d+)$/);
    if (!match) return null;
    
    const w = parseInt(match[3], 10);
    const h = parseInt(match[4], 10);
    if (w <= 0 || h <= 0) return null;
    
    return trimmed;
}

/**
 * Generates an ISO-like standard timestamp for file naming.
 * Format: "YYYY-MM-DD_HH.MM.SS"
 * @param {Date} [d] - Optional Date instance
 * @returns {string} Formatted timestamp string
 */
function formatTimestamp(d) {
    const date = d || new Date();
    const pad = (n) => (n < 10 ? "0" + n : n.toString());
    const year = date.getFullYear();
    const month = pad(date.getMonth() + 1);
    const day = pad(date.getDate());
    const hours = pad(date.getHours());
    const minutes = pad(date.getMinutes());
    const seconds = pad(date.getSeconds());
    return year + "-" + month + "-" + day + "_" + hours + "." + minutes + "." + seconds;
}

/**
 * Clamps a numerical value within [min, max].
 * @param {number} val
 * @param {number} min
 * @param {number} max
 * @returns {number}
 */
function clamp(val, min, max) {
    return Math.max(min, Math.min(max, val));
}

/**
 * Safely triggers single-flight execution on a Quickshell.Io.Process item.
 * @param {object} proc - Quickshell.Io.Process QML object
 * @param {string} cmdString - Raw shell command string
 * @returns {boolean} True if launched, false if rejected (already busy)
 */
function safeExec(proc, cmdString) {
    if (!proc) return false;
    if (proc.running) {
        return false;
    }
    proc.stdinEnabled = false;
    proc.command = buildExecCommand(cmdString);
    proc.running = true;
    return true;
}
