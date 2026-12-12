pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"
import "../widgets"
import "../screenshot"

/**
 * HermesPanel.qml — Left-Anchored Full-Height Hermes AI Agent Control Panel
 *
 * Implements:
 * - WlrLayer.Top left-docked slide-out panel with HyprlandFocusGrab
 * - UI-only integration with HermesService ACP client singleton
 * - Streaming response viewing, collapsible thought inspection, and session chat log
 * - Material Design 3 tokenized styling
 */
Scope {
    id: root

    HyprlandFocusGrab {
        id: focusGrab
        active: GlobalService.hermesPanelOpen
        windows: [panelWindow]
        onCleared: {
            if (typeof ScreenshotManager !== "undefined" && ScreenshotManager.isBusyOrRecent) return;
            GlobalService.closeHermesPanel();
        }
    }

    Connections {
        target: (typeof ScreenshotManager !== "undefined") ? ScreenshotManager : null
        function onCaptureCompleted(tempPath) { root.rearmFocusGrab(); }
        function onCaptureCancelled(reason) { root.rearmFocusGrab(); }
        function onCaptureFailed(reason) { root.rearmFocusGrab(); }
    }

    Timer {
        id: grabRearmTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (GlobalService.hermesPanelOpen) {
                focusGrab.active = true;
            }
        }
    }

    function rearmFocusGrab() {
        if (!GlobalService.hermesPanelOpen) return;
        focusGrab.active = false;
        grabRearmTimer.restart();
    }

    Connections {
        target: GlobalService
        function onHermesPanelToggleRequested() {}
    }

    PanelWindow {
        id: panelWindow
        visible: AppearanceService.ready && GlobalService.hermesPanelOpen
        WlrLayershell.namespace: "quickshell:hermes"
        WlrLayershell.layer: WlrLayer.Top
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0

        anchors {
            top: true
            left: true
            bottom: true
        }
        margins {
            top: 32
            left: 12
            bottom: 12
        }

        color: "transparent"
        implicitWidth: 380

        mask: Region {
            item: cardRect
        }

        StyledShadow {
            target: cardRect
        }

        Rectangle {
            id: cardRect
            anchors.fill: parent
            radius: 16
            clip: true

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.97) }
                GradientStop { position: 0.5; color: Qt.alpha(AppearanceService.colSurfaceContainer, 0.97) }
                GradientStop { position: 1.0; color: Qt.alpha(AppearanceService.colSurfaceContainerLow, 0.98) }
            }
            border.width: 1
            border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.16)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: AppearanceService.spacing.section
                spacing: AppearanceService.spacing.normal

                // -------------------------------------------------------------
                // 1. Header Bar: Title + Status + Actions
                // -------------------------------------------------------------
                RowLayout {
                    Layout.fillWidth: true
                    spacing: AppearanceService.spacing.normal

                    MaterialSymbol {
                        text: "auto_awesome"
                        iconSize: AppearanceService.fontSize.title
                        color: AppearanceService.colPrimary
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            text: "Hermes Agent"
                            font.pixelSize: AppearanceService.fontSize.large
                            font.weight: Font.DemiBold
                            color: AppearanceService.colOnSurface
                        }

                        StyledText {
                            text: {
                                if (HermesService.isGenerating) return "Generating response...";
                                if (HermesService.isStarting) return "Connecting to ACP daemon...";
                                if (HermesService.connected) return "Online · ACP Ready";
                                return "Idle · Standby";
                            }
                            font.pixelSize: AppearanceService.fontSize.smaller
                            color: HermesService.isGenerating ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                        }
                    }

                    // New Session Button
                    RippleButton {
                        implicitWidth: 28
                        implicitHeight: 28
                        buttonRadius: AppearanceService.rounding.small
                        colBackground: "transparent"
                        colBackgroundHover: AppearanceService.colSurfaceContainerHigh
                        onClicked: HermesService.newSession()

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "refresh"
                            iconSize: AppearanceService.fontSize.normal
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }

                    // Close Panel Button
                    RippleButton {
                        implicitWidth: 28
                        implicitHeight: 28
                        buttonRadius: AppearanceService.rounding.small
                        colBackground: "transparent"
                        colBackgroundHover: AppearanceService.colSurfaceContainerHigh
                        onClicked: GlobalService.closeHermesPanel()

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "close"
                            iconSize: AppearanceService.fontSize.normal
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }
                }

                // Divider Line (soft fade at both ends)
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.15; color: Qt.alpha(AppearanceService.colOutlineVariant, 0.45) }
                        GradientStop { position: 0.85; color: Qt.alpha(AppearanceService.colOutlineVariant, 0.45) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                // -------------------------------------------------------------
                // 2. Chat Log / Live Response Area
                // -------------------------------------------------------------
                ScrollView {
                    id: chatScrollView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    ColumnLayout {
                        width: chatScrollView.availableWidth
                        spacing: AppearanceService.spacing.normal

                        // Empty State Placeholder
                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 180
                            visible: (!HermesService.messages || HermesService.messages.length === 0) && !HermesService.currentResponse && !HermesService.currentThought

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: AppearanceService.spacing.normal

                                MaterialSymbol {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "chat_bubble_outline"
                                    iconSize: 36
                                    color: AppearanceService.colOutline
                                }

                                StyledText {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: "Ask Hermes anything..."
                                    font.pixelSize: AppearanceService.fontSize.normal
                                    color: AppearanceService.colOnSurfaceVariant
                                }
                            }
                        }

                        // Message History List
                        Repeater {
                            model: HermesService.messages || []

                            delegate: Rectangle {
                                id: msgBox
                                required property var modelData
                                required property int index

                                // User: accent gradient bubble; Hermes: quiet glass.
                                // Frameless — role is carried by fill and label only.
                                Layout.fillWidth: true
                                implicitHeight: msgCol.implicitHeight + 16
                                radius: 14

                                gradient: Gradient {
                                    orientation: Gradient.Vertical
                                    GradientStop {
                                        position: 0.0
                                        color: msgBox.modelData.role === "user"
                                            ? Qt.lighter(AppearanceService.colPrimaryContainer, 1.10)
                                            : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.85)
                                    }
                                    GradientStop {
                                        position: 1.0
                                        color: msgBox.modelData.role === "user"
                                            ? AppearanceService.colPrimaryContainer
                                            : Qt.alpha(AppearanceService.colSurfaceContainerLow, 0.85)
                                    }
                                }

                                ColumnLayout {
                                    id: msgCol
                                    anchors {
                                        top: parent.top
                                        left: parent.left
                                        right: parent.right
                                        margins: 8
                                    }
                                    spacing: 4

                                    StyledText {
                                        text: modelData.role === "user" ? "You" : "Hermes"
                                        font.pixelSize: AppearanceService.fontSize.smaller
                                        font.weight: Font.Bold
                                        color: modelData.role === "user"
                                            ? AppearanceService.colOnPrimaryContainer
                                            : AppearanceService.colPrimary
                                    }

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: modelData.content || ""
                                        wrapMode: Text.Wrap
                                        font.pixelSize: AppearanceService.fontSize.small
                                        color: modelData.role === "user"
                                            ? AppearanceService.colOnPrimaryContainer
                                            : AppearanceService.colOnSurface
                                    }
                                }
                            }
                        }

                        // Active Streaming Thought Box (Collapsible)
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: thoughtCol.implicitHeight + 12
                            radius: AppearanceService.rounding.small
                            color: Qt.alpha(AppearanceService.colSurfaceContainerLowest, 0.65)
                            visible: HermesService.currentThought.length > 0

                            ColumnLayout {
                                id: thoughtCol
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: parent.right
                                    margins: 6
                                }
                                spacing: 2

                                RowLayout {
                                    spacing: 4
                                    MaterialSymbol {
                                        text: "psychology"
                                        iconSize: AppearanceService.fontSize.small
                                        color: AppearanceService.colSecondary
                                    }
                                    StyledText {
                                        text: "Reasoning..."
                                        font.pixelSize: AppearanceService.fontSize.smaller
                                        font.weight: Font.DemiBold
                                        color: AppearanceService.colSecondary
                                    }
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: HermesService.currentThought
                                    font.pixelSize: AppearanceService.fontSize.smaller
                                    wrapMode: Text.Wrap
                                    color: AppearanceService.colOnSurfaceVariant
                                }
                            }
                        }

                        // Active Streaming Response Box
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: streamCol.implicitHeight + 16
                            radius: 14
                            color: Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.85)
                            border.width: 1
                            border.color: Qt.alpha(AppearanceService.colPrimary, 0.35)
                            visible: HermesService.isGenerating && HermesService.currentResponse.length > 0

                            ColumnLayout {
                                id: streamCol
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: parent.right
                                    margins: 8
                                }
                                spacing: 4

                                StyledText {
                                    text: "Hermes (Streaming...)"
                                    font.pixelSize: AppearanceService.fontSize.smaller
                                    font.weight: Font.Bold
                                    color: AppearanceService.colPrimary
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: HermesService.currentResponse
                                    font.pixelSize: AppearanceService.fontSize.small
                                    wrapMode: Text.Wrap
                                    color: AppearanceService.colOnSurface
                                }
                            }
                        }
                    }
                }

                // -------------------------------------------------------------
                // 3. Prompt Input Area + Submit/Cancel Buttons
                // -------------------------------------------------------------
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: inputRow.implicitHeight + 12
                    radius: 14
                    color: Qt.alpha(AppearanceService.colSurfaceContainerLowest, 0.65)
                    border.width: 1
                    border.color: promptInput.activeFocus
                        ? Qt.alpha(AppearanceService.colPrimary, 0.55)
                        : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                    Behavior on border.color { ColorAnimation { duration: AppearanceService.anim.fast } }

                    RowLayout {
                        id: inputRow
                        anchors {
                            left: parent.left
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            margins: 6
                        }
                        spacing: AppearanceService.spacing.tight

                        TextInput {
                            id: promptInput
                            Layout.fillWidth: true
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: AppearanceService.fontSize.normal
                            color: AppearanceService.colOnSurface
                            selectByMouse: true
                            clip: true

                            Text {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Type a prompt..."
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: AppearanceService.fontSize.normal
                                color: AppearanceService.colOnSurfaceVariant
                                opacity: 0.5
                                visible: !promptInput.text && !promptInput.activeFocus
                            }

                            onAccepted: {
                                if (promptInput.text.trim().length > 0) {
                                    HermesService.prompt(promptInput.text.trim());
                                    promptInput.text = "";
                                }
                            }
                        }

                        // Send or Cancel Action Button (circular, accent gradient)
                        RippleButton {
                            implicitWidth: 32
                            implicitHeight: 32
                            buttonRadius: 16

                            gradient: Gradient {
                                orientation: Gradient.Vertical
                                GradientStop {
                                    position: 0.0
                                    color: HermesService.isGenerating
                                        ? AppearanceService.colError
                                        : Qt.lighter(AppearanceService.colPrimary, 1.12)
                                }
                                GradientStop {
                                    position: 1.0
                                    color: HermesService.isGenerating
                                        ? Qt.darker(AppearanceService.colError, 1.08)
                                        : AppearanceService.colPrimary
                                }
                            }

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: HermesService.isGenerating ? "stop" : "arrow_upward"
                                iconSize: AppearanceService.fontSize.normal
                                color: HermesService.isGenerating ? AppearanceService.colOnError : AppearanceService.colOnPrimary
                            }

                            onClicked: {
                                if (HermesService.isGenerating) {
                                    HermesService.cancel();
                                } else if (promptInput.text.trim().length > 0) {
                                    HermesService.prompt(promptInput.text.trim());
                                    promptInput.text = "";
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
