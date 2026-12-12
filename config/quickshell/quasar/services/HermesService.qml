pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "ProcessHelper.js" as ProcessHelper
import "."

/**
 * HermesService.qml — Quasar Hermes AI ACP (Agent Client Protocol) Service
 *
 * Implements:
 * 1. Lazy on-demand daemon startup (zero idle CPU/RAM at shell boot).
 * 2. Long-lived stdio JSON-RPC 2.0 connection wrapped with pdeathsig_wrapper.
 * 3. Native SplitParser line-buffering for streaming agent responses and thoughts.
 * 4. Fault tolerance: onExited handling, session re-establishment, and in-flight watchdog.
 * 5. Material Design 3 token-aware reactive state for UI views.
 */
Singleton {
    id: root

    // =========================================================================
    // Public Reactive Properties
    // =========================================================================
    readonly property bool connected: m_connected
    readonly property bool isGenerating: m_isGenerating
    readonly property bool isStarting: m_isStarting
    readonly property string sessionId: m_sessionId
    readonly property string currentThought: m_currentThought
    readonly property string currentResponse: m_currentResponse
    readonly property var messages: m_messages
    readonly property string lastError: m_lastError
    readonly property int activeRequestId: m_activeRequestId

    // =========================================================================
    // Public Signals
    // =========================================================================
    signal started()
    signal sessionCreated(string sessionId)
    signal thoughtChunkReceived(string chunk)
    signal responseChunkReceived(string chunk)
    signal generationCompleted(string fullResponse)
    signal generationCancelled()
    signal errorOccurred(string error)
    signal disconnected()

    // =========================================================================
    // Private State
    // =========================================================================
    property bool m_connected: false
    property bool m_isGenerating: false
    property bool m_isStarting: false
    property string m_sessionId: ""
    property string m_currentThought: ""
    property string m_currentResponse: ""
    property var m_messages: []
    property string m_lastError: ""
    property int m_activeRequestId: 0
    property int m_rpcIdCounter: 1

    // In-flight prompt queue
    property string m_pendingPrompt: ""

    // =========================================================================
    // Watchdog Timer (60s in-flight generation timeout)
    // =========================================================================
    Timer {
        id: watchdogTimer
        interval: 60000
        repeat: false
        running: false
        onTriggered: {
            if (root.m_isGenerating) {
                console.warn("[HermesService] Watchdog timeout triggered for request #" + root.m_activeRequestId);
                root.cancel();
                root.m_lastError = "Generation timed out after 60 seconds of inactivity.";
                root.errorOccurred(root.m_lastError);
            }
        }
    }

    // =========================================================================
    // Stdio Process (Long-lived ACP daemon wrapped with pdeathsig_wrapper)
    // =========================================================================
    Process {
        id: acpProcess
        stdinEnabled: true

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (data) => {
                if (data && data.trim().length > 0) {
                    root.handleRpcMessage(data.trim());
                }
            }
        }

        stderr: SplitParser {
            splitMarker: "\n"
            onRead: (errLine) => {
                if (errLine && errLine.trim().length > 0) {
                    console.log("[Hermes-ACP:stderr]", errLine.trim());
                }
            }
        }

        onExited: (exitCode, exitStatus) => {
            console.warn(`[HermesService] ACP process exited with code ${exitCode}, status: ${exitStatus}`);
            watchdogTimer.stop();
            root.m_connected = false;
            root.m_isStarting = false;
            root.m_isGenerating = false;
            root.m_sessionId = "";
            
            if (exitCode !== 0 && exitCode !== 15) { // 15 is SIGTERM on intentional shutdown
                root.m_lastError = `ACP process terminated unexpectedly (exit code ${exitCode})`;
                root.errorOccurred(root.m_lastError);
            }
            root.disconnected();
        }
    }

    // =========================================================================
    // Core Lifecycle & Initialization (Lazy)
    // =========================================================================
    function init(): void {
        // Eager hook from ShellRoot: purely logs readiness, does NOT spawn process eagerly!
        console.log("[HermesService] Registered lazy ACP service. Process will start on first prompt or open.");
    }

    function ensureStarted(callback: var): void {
        if (root.m_connected && root.m_sessionId.length > 0) {
            if (typeof callback === "function") callback(true);
            return;
        }

        if (acpProcess.running && root.m_isStarting) {
            return;
        }

        console.log("[HermesService] Starting hermes-acp daemon on-demand...");
        root.m_isStarting = true;
        root.m_lastError = "";

        const binPath = Quickshell.env("HOME") + "/.local/bin/hermes-acp";

        acpProcess.command = [
            ProcessHelper.WRAPPER_PATH,
            binPath
        ];

        acpProcess.running = true;

        // Send JSON-RPC initialize request
        sendRpcRequest("initialize", {
            "protocolVersion": 1,
            "clientCapabilities": {
                "fs": { "read": true, "write": true }
            },
            "clientInfo": {
                "name": "quickshell-quasar",
                "version": "1.0.0"
            }
        });
    }

    function shutdown(): void {
        watchdogTimer.stop();
        if (acpProcess.running) {
            console.log("[HermesService] Shutting down hermes-acp daemon...");
            acpProcess.running = false;
        }
        root.m_connected = false;
        root.m_isStarting = false;
        root.m_isGenerating = false;
        root.m_sessionId = "";
    }

    // =========================================================================
    // Public API Methods
    // =========================================================================
    function prompt(text: string): bool {
        if (!text || text.trim().length === 0) return false;
        const cleanText = text.trim();

        if (!root.m_connected || root.m_sessionId.length === 0) {
            root.m_pendingPrompt = cleanText;
            ensureStarted((ready) => {
                if (ready && root.m_pendingPrompt.length > 0) {
                    const toSend = root.m_pendingPrompt;
                    root.m_pendingPrompt = "";
                    executePrompt(toSend);
                }
            });
            return true;
        }

        return executePrompt(cleanText);
    }

    function cancel(): void {
        if (!root.m_isGenerating || !root.m_connected || root.m_sessionId.length === 0) return;
        console.log("[HermesService] Cancelling in-flight generation for session:", root.m_sessionId);
        watchdogTimer.stop();
        sendRpcRequest("session/cancel", {
            "sessionId": root.m_sessionId
        });
        root.m_isGenerating = false;
        root.generationCancelled();
    }

    function newSession(): void {
        if (!root.m_connected) {
            ensureStarted(null);
            return;
        }
        console.log("[HermesService] Requesting new session...");
        sendRpcRequest("session/new", {
            "cwd": Quickshell.env("HOME") || "",
            "mcpServers": []
        });
    }

    function clearHistory(): void {
        root.m_messages = [];
        root.m_currentThought = "";
        root.m_currentResponse = "";
    }

    // =========================================================================
    // Private JSON-RPC Protocol Logic
    // =========================================================================
    function executePrompt(text: string): bool {
        if (root.m_isGenerating) {
            console.warn("[HermesService] Cannot send prompt: generation already in progress.");
            return false;
        }

        // Add user message to history
        const userMsg = {
            "role": "user",
            "content": text,
            "timestamp": new Date().toISOString()
        };
        root.m_messages.push(userMsg);
        root.m_messages = root.m_messages.slice(); // trigger QML reactive update

        root.m_isGenerating = true;
        root.m_currentThought = "";
        root.m_currentResponse = "";
        root.m_lastError = "";

        watchdogTimer.restart();

        root.m_activeRequestId = sendRpcRequest("session/prompt", {
            "sessionId": root.m_sessionId,
            "prompt": [
                {
                    "type": "text",
                    "text": text
                }
            ]
        });

        return true;
    }

    function sendRpcRequest(method: string, params: var): int {
        const id = root.m_rpcIdCounter++;
        const payload = JSON.stringify({
            "jsonrpc": "2.0",
            "id": id,
            "method": method,
            "params": params
        });

        if (acpProcess.running) {
            acpProcess.write(payload + "\n");
        }
        return id;
    }

    function handleRpcMessage(rawLine: string): void {
        let msg = null;
        try {
            msg = JSON.parse(rawLine);
        } catch (e) {
            console.warn("[HermesService] Malformed JSON-RPC line:", rawLine);
            return;
        }

        if (!msg) return;

        // Reset watchdog timer whenever we receive valid traffic from the agent
        if (root.m_isGenerating) {
            watchdogTimer.restart();
        }

        // 1. Handle Response to Request (has 'id')
        if (msg.id !== undefined && msg.id !== null) {
            if (msg.error) {
                console.error("[HermesService] RPC Error response for #" + msg.id + ":", JSON.stringify(msg.error));
                root.m_lastError = msg.error.message || "Unknown ACP RPC Error";
                root.m_isGenerating = false;
                watchdogTimer.stop();
                root.errorOccurred(root.m_lastError);
                return;
            }

            // Initialization response
            if (root.m_isStarting && !root.m_connected) {
                console.log("[HermesService] ACP Initialized successfully:", JSON.stringify(msg.result));
                root.m_connected = true;
                root.m_isStarting = false;
                root.started();
                // Immediately request session/new
                newSession();
                return;
            }

            // session/new response
            if (msg.result && msg.result.sessionId) {
                root.m_sessionId = msg.result.sessionId;
                console.log("[HermesService] ACP Session created:", root.m_sessionId);
                root.sessionCreated(root.m_sessionId);

                // If a prompt was queued during start, send it now
                if (root.m_pendingPrompt.length > 0) {
                    const toSend = root.m_pendingPrompt;
                    root.m_pendingPrompt = "";
                    executePrompt(toSend);
                }
                return;
            }

            // session/prompt completed response
            if (root.m_isGenerating && msg.id === root.m_activeRequestId) {
                console.log("[HermesService] Generation finished for request #" + msg.id);
                finishCurrentGeneration();
                return;
            }
        }

        // 2. Handle Agent Notifications (method: 'session/update', etc.)
        if (msg.method === "session/update" && msg.params) {
            handleSessionUpdate(msg.params);
        }
    }

    function extractTextFromBlock(content: var): string {
        if (!content) return "";
        if (typeof content === "string") return content;
        if (typeof content === "object") {
            if (content.text !== undefined && content.text !== null) return String(content.text);
            if (content.content !== undefined && content.content !== null) return extractTextFromBlock(content.content);
        }
        return "";
    }

    function handleSessionUpdate(params: var): void {
        const update = (params && params.update !== undefined) ? params.update : params;
        if (!update) return;

        const updateType = update.sessionUpdate || update.session_update || update.type || "";

        // 1. Agent message text chunk
        if (updateType === "agent_message_chunk" || updateType === "agent_message" || updateType === "text") {
            const text = extractTextFromBlock(update.content) || extractTextFromBlock(update.text) || extractTextFromBlock(update.chunk);
            if (text.length > 0) {
                root.m_currentResponse += text;
                root.responseChunkReceived(text);
                return;
            }
        }

        // 2. Agent thought/reasoning chunk
        if (updateType === "agent_thought_chunk" || updateType === "agent_thought" || updateType === "thought") {
            const thought = extractTextFromBlock(update.content) || extractTextFromBlock(update.text) || extractTextFromBlock(update.thought);
            if (thought.length > 0) {
                root.m_currentThought += thought;
                root.thoughtChunkReceived(thought);
                return;
            }
        }

        // Fallbacks for legacy/alternative wrapper formats
        if (update.agent_message_chunk) {
            const text = extractTextFromBlock(update.agent_message_chunk.content || update.agent_message_chunk.text || update.agent_message_chunk);
            if (text.length > 0) {
                root.m_currentResponse += text;
                root.responseChunkReceived(text);
                return;
            }
        }
        if (update.agent_thought_chunk) {
            const thought = extractTextFromBlock(update.agent_thought_chunk.content || update.agent_thought_chunk.text || update.agent_thought_chunk);
            if (thought.length > 0) {
                root.m_currentThought += thought;
                root.thoughtChunkReceived(thought);
                return;
            }
        }

        // Direct content block fallback
        if (update.content) {
            const text = extractTextFromBlock(update.content);
            if (text.length > 0) {
                root.m_currentResponse += text;
                root.responseChunkReceived(text);
            }
        }
    }

    function finishCurrentGeneration(): void {
        watchdogTimer.stop();
        root.m_isGenerating = false;

        const agentMsg = {
            "role": "assistant",
            "content": root.m_currentResponse,
            "thought": root.m_currentThought,
            "timestamp": new Date().toISOString()
        };

        root.m_messages.push(agentMsg);
        root.m_messages = root.m_messages.slice(); // trigger QML reactive update

        root.generationCompleted(root.m_currentResponse);
    }

    Component.onDestruction: {
        shutdown();
    }
}
