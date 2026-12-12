pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../../services"

/**
 * HermesConfigPage.qml — Hermes AI Assistant & BYOK Configuration
 *
 * Safety Invariant:
 * Delegates all key and credential management directly to Hermes Agent CLI (`hermes auth` / `hermes model`).
 * Never stores plaintext API keys in Quickshell shell files.
 */
ScrollView {
    id: root

    contentWidth: availableWidth
    clip: true

    ColumnLayout {
        width: root.availableWidth
        spacing: 16

        // Header
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                text: "AI Assistant (Hermes Agent)"
                font.pixelSize: 18
                font.bold: true
                color: AppearanceService.colOnSurface
            }

            Text {
                text: "Configure local autonomous ACP agent, model routing, and BYOK credentials."
                font.pixelSize: 12
                color: AppearanceService.colOnSurfaceVariant
            }
        }

        // Card 1: Agent Status & Runtime
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: statusLayout.implicitHeight + 24
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.color: AppearanceService.colOutlineVariant
            border.width: 1

            ColumnLayout {
                id: statusLayout
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        radius: 8
                        color: AppearanceService.colPrimaryContainer

                        Text {
                            anchors.centerIn: parent
                            text: "🤖"
                            font.pixelSize: 18
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Hermes ACP Daemon"
                            font.pixelSize: 14
                            font.bold: true
                            color: AppearanceService.colOnSurface
                        }

                        Text {
                            text: HermesService.connected ? `Connected (Session: ${HermesService.sessionId.substring(0, 8)}...)` : "Idle (Lazy on-demand)"
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: 70
                        radius: 12
                        color: HermesService.connected ? "#2E7D32" : AppearanceService.colSurfaceContainerHighest

                        Text {
                            anchors.centerIn: parent
                            text: HermesService.connected ? "Active" : "Standby"
                            font.pixelSize: 11
                            font.bold: true
                            color: HermesService.connected ? "#ffffff" : AppearanceService.colOnSurface
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: AppearanceService.colOutlineVariant
                    opacity: 0.4
                }

                // Security & Privacy Info
                Text {
                    Layout.fillWidth: true
                    text: "🔒 Privacy: All interactions run locally on your system using your configured provider keys stored in ~/.hermes/.env. Zero telemetry is sent to Quickshell."
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                    color: AppearanceService.colOnSurfaceVariant
                }
            }
        }

        // Card 2: Configuration & Model Setup
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: setupLayout.implicitHeight + 24
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.color: AppearanceService.colOutlineVariant
            border.width: 1

            ColumnLayout {
                id: setupLayout
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                Text {
                    text: "Provider & Model Setup"
                    font.pixelSize: 14
                    font.bold: true
                    color: AppearanceService.colOnSurface
                }

                Text {
                    Layout.fillWidth: true
                    text: "To configure API keys (NVIDIA, OpenRouter, OpenAI, Nous, Anthropic) or switch models, run Hermes CLI tools in terminal:"
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                    color: AppearanceService.colOnSurfaceVariant
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    radius: 8
                    color: AppearanceService.colSurfaceContainerLowest

                    Text {
                        anchors.centerIn: parent
                        text: "hermes model   |   hermes setup"
                        font.pixelSize: 12
                        font.family: "Monospace"
                        font.bold: true
                        color: AppearanceService.colPrimary
                    }
                }
            }
        }
    }
}
