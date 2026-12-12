import QtQuick
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

/*
 * AiPage.qml — настройки виджета ai.
 *
 * Здесь только то, что переживает разговор. Выбор агента, право агента
 * трогать диск и список недавних каталогов — это про машину, а не про
 * конкретную переписку. Сам рабочий каталог сюда не вынесен намеренно: он
 * задаётся при запуске процесса, принадлежит переписке и спрашивается в
 * панели до первого слова.
 *
 * Каждый ключ здесь настоящий: те же, что пишет и читает шелл.
 */
PageScaffold {
    id: page

    SettingsValue { id: agent;      path: "ai.mode";                  label: qsTr("AI agent changed") }
    SettingsValue { id: permClaude; path: "ai.permissions.claude";    label: qsTr("Claude Code permissions changed") }
    SettingsValue { id: permAgy;    path: "ai.permissions.antigravity"; label: qsTr("Antigravity permissions changed") }
    SettingsValue { id: permCodex;  path: "ai.permissions.codex";      label: qsTr("Codex permissions changed") }
    SettingsValue { id: folders;    path: "ai.recentFolders";         label: qsTr("Recent folders cleared") }

    SettingsValue { id: panelWidth; path: "ai.panelWidth";      label: qsTr("AI panel width changed"); silent: true }
    SettingsValue { id: expanded;   path: "ai.openExpanded";    label: qsTr("AI panel expansion changed") }
    SettingsValue { id: thoughts;   path: "ai.showThoughts";    label: qsTr("Agent thinking toggled") }
    SettingsValue { id: warm;       path: "ai.warmOnOpen";      label: qsTr("Agent warm-up changed") }
    SettingsValue { id: enterSends; path: "ai.sendOnEnter";     label: qsTr("Send key changed") }
    SettingsValue { id: reuse;      path: "ai.reuseLastFolder"; label: qsTr("Folder reuse changed") }
    SettingsValue { id: terminal;   path: "ai.terminal";        label: qsTr("AI terminal changed") }

    SettingsValue { id: hidden;   path: "ai.disabledAgents"; label: qsTr("Agent list changed") }
    SettingsValue { id: extraDirs; path: "ai.extraDirs";      label: qsTr("Allowed folders changed") }
    SettingsValue { id: budget;   path: "ai.maxBudgetUsd";   label: qsTr("Spend cap changed"); silent: true }
    SettingsValue { id: modelAgy;    path: "ai.models.antigravity" }
    SettingsValue { id: modelClaude; path: "ai.models.claude" }
    SettingsValue { id: modelCodex;  path: "ai.models.codex" }
    SettingsValue { id: effortAgy;    path: "ai.efforts.antigravity" }
    SettingsValue { id: effortClaude; path: "ai.efforts.claude" }

    readonly property var agentTitles: ({
        "hermes": qsTr("Hermes"),
        "antigravity": qsTr("Antigravity"),
        "claude": qsTr("Claude Code"),
        "codex": qsTr("Codex")
    })

    function isHidden(id) {
        const list = Array.isArray(hidden.value) ? hidden.value : []
        return list.indexOf(id) !== -1
    }

    function setHidden(id, hide) {
        const list = (Array.isArray(hidden.value) ? hidden.value : []).filter(x => x !== id)
        if (hide)
            list.push(id)
        hidden.value = list
    }

    readonly property var effortLabels: [
        qsTr("Agent's own default"), qsTr("Low"), qsTr("Medium"),
        qsTr("High"), qsTr("Extra high"), qsTr("Maximum")
    ]
    readonly property var effortIds: ["", "low", "medium", "high", "xhigh", "max"]

    readonly property var agentIds: ["hermes", "antigravity", "claude", "codex"]
    readonly property var claudeLevels: ["ask", "edits", "all"]
    readonly property var agyLevels: ["all", "ask"]

    function indexOf(list, value, fallback) {
        const at = list.indexOf(String(value ?? ""))
        return at >= 0 ? at : fallback
    }

    SettingsGroup {
        title: qsTr("Agent")

        ComboBoxRow {
            symbol: "bot"
            heading: qsTr("Agent the panel opens with")
            subtitle: qsTr("Each agent keeps its own conversation, so switching in the panel does not lose one. This is only which of them is selected when the shell starts.")
            model: [
                qsTr("Hermes"),
                qsTr("Antigravity"),
                qsTr("Claude Code"),
                qsTr("Codex")
            ]
            currentIndex: page.indexOf(page.agentIds, agent.value, 0)
            onActivated: index => agent.value = page.agentIds[index]
        }
    }

    SettingsGroup {
        title: qsTr("Which agents to show")

        Repeater {
            model: page.agentIds

            SwitchRow {
                required property string modelData

                symbol: "bot"
                heading: page.agentTitles[modelData]
                subtitle: modelData === "hermes"
                          ? qsTr("Hidden agents keep their settings and their conversations; they just stop taking room in the panel.")
                          : ""
                checked: !page.isHidden(modelData)
                onToggled: page.setHidden(modelData, !checked)
            }
        }
    }

    SettingsGroup {
        title: qsTr("Panel")

        SliderRow {
            symbol: "panel-left"
            heading: qsTr("Panel width")
            subtitle: qsTr("How wide the panel is when it is not expanded (%1 px). The quick settings panel beside it is 392.").arg(page.width392)
            value: page.width392
            from: 300
            to: 900
            stepSize: 8
            onMoved: panelWidth.value = value
        }

        SwitchRow {
            symbol: "maximize"
            heading: qsTr("Open expanded")
            subtitle: qsTr("Take the whole screen as soon as the panel opens, instead of the narrow column. The button in its header switches back at any time.")
            checked: expanded.value === true
            onToggled: expanded.value = checked
        }

        SwitchRow {
            symbol: "brain"
            heading: qsTr("Show what the agent is thinking")
            subtitle: qsTr("Agents stream their reasoning in hundreds of small pieces. Off, only answers are shown — the thinking still happens, it is just not on screen.")
            checked: thoughts.value !== false
            onToggled: thoughts.value = checked
        }

        SwitchRow {
            symbol: "corner-down-left"
            heading: qsTr("Enter sends the message")
            subtitle: qsTr("Off, Enter breaks the line and Ctrl+Enter sends — easier when requests run to several paragraphs. Shift+Enter always breaks the line.")
            checked: enterSends.value !== false
            onToggled: enterSends.value = checked
        }
    }

    SettingsGroup {
        title: qsTr("What agents may do")

        // Уровень — довод запуска, а не свойство хода: сменить его на лету
        // нельзя, агент поднимается заново. Поэтому он и живёт в настройках,
        // а в панели продублирован строкой над полем ввода — там человек
        // узнаёт об отказе и там же должен мочь его снять.
        ComboBoxRow {
            symbol: "shield"
            heading: qsTr("Claude Code")
            subtitle: qsTr("Claude never asks: it refuses itself and says so. Even Allow everything keeps it inside the conversation's folder \u2014 that is a separate limit, lifted per folder just below.")
            model: [
                qsTr("Read only"),
                qsTr("Allow file edits"),
                qsTr("Allow everything")
            ]
            currentIndex: page.indexOf(page.claudeLevels, permClaude.value, 0)
            onActivated: index => permClaude.value = page.claudeLevels[index]
        }

        ComboBoxRow {
            symbol: "rocket"
            heading: qsTr("Antigravity")
            subtitle: qsTr("Antigravity has no middle setting: denied, it refuses every tool and does nothing at all. That is why it ships allowed.")
            model: [
                qsTr("Allow everything"),
                qsTr("Deny (agy then does nothing)")
            ]
            currentIndex: page.indexOf(page.agyLevels, permAgy.value, 0)
            onActivated: index => permAgy.value = page.agyLevels[index]
        }

        ComboBoxRow {
            symbol: "code"
            heading: qsTr("Codex")
            subtitle: qsTr("Codex sandboxes commands itself, and these are the three policies its own help lists. Never verified by a real turn on this machine: sign in with \u201ccodex login\u201d first.")
            model: [
                qsTr("Read only"),
                qsTr("Write inside the folder"),
                qsTr("Full access")
            ]
            currentIndex: page.indexOf(page.claudeLevels, permCodex.value, 0)
            onActivated: index => permCodex.value = page.claudeLevels[index]
        }

        SettingRow {
            symbol: "info"
            interactive: false
            heading: qsTr("Hermes has no level here")
            subtitle: qsTr("Hermes settles permissions inside its own protocol, not with a launch flag.")
        }
    }

    SettingsGroup {
        title: qsTr("Working folder")

        SettingRow {
            symbol: "folder"
            interactive: false
            heading: qsTr("Chosen per conversation, in the panel")
            subtitle: qsTr("The agent is started inside its folder and cannot be moved afterwards, so the panel asks before the first message. Changing it starts a new conversation.")
        }

        SettingRow {
            symbol: "folder-plus"
            heading: qsTr("Allow another folder")
            subtitle: qsTr("Claude Code refuses to write outside its working folder even on Allow everything, and says so plainly \u2014 that limit is separate from permissions and only lifts per folder. Type a path and press Enter.")

            trailing: GfTextField {
                implicitWidth: 220
                placeholderText: qsTr("/home/you/notes")
                onAccepted: {
                    const raw = text.trim()
                    if (raw.length === 0)
                        return
                    const list = (Array.isArray(extraDirs.value) ? extraDirs.value : []).slice()
                    if (list.indexOf(raw) === -1)
                        list.push(raw)
                    extraDirs.value = list
                    text = ""
                }
            }
        }

        SettingRow {
            symbol: "folder-check"
            heading: qsTr("Folders allowed beyond the working one")
            subtitle: page.extraDirList.length > 0
                      ? page.extraDirList.join("   ")
                      : qsTr("None \u2014 agents stay inside the folder of the conversation")

            trailing: GfButton {
                text: qsTr("Clear")
                enabled: page.extraDirList.length > 0
                onClicked: extraDirs.value = []
            }
        }

        SwitchRow {
            symbol: "repeat"
            heading: qsTr("Reuse the last folder")
            subtitle: qsTr("Open a new conversation in the folder used last, instead of asking. The panel still shows which folder it is, and one click goes back to choosing.")
            checked: reuse.value === true
            onToggled: reuse.value = checked
        }

        SettingRow {
            symbol: "history"
            heading: qsTr("Recent folders")
            subtitle: page.folderCount > 0
                      ? qsTr("%n folder(s) offered in the picker", "", page.folderCount)
                      : qsTr("Nothing yet — a folder is remembered once you work in it")

            trailing: GfButton {
                text: qsTr("Clear")
                enabled: page.folderCount > 0
                onClicked: folders.value = []
            }
        }
    }

    readonly property int folderCount: Array.isArray(folders.value) ? folders.value.length : 0
    readonly property var extraDirList: Array.isArray(extraDirs.value) ? extraDirs.value : []
    readonly property real budgetUsd: Number(budget.value) > 0 ? Number(budget.value) : 0
    readonly property int width392: Number(panelWidth.value) > 0 ? Number(panelWidth.value) : 392

    SettingsGroup {
        title: qsTr("Model and effort")

        SettingRow {
            symbol: "info"
            interactive: false
            heading: qsTr("Empty means the agent's own default")
            subtitle: qsTr("Model names are typed, not listed: each agent's list is its own and changes more often than these settings would. Hermes is missing here because it switches model inside the conversation, with /model, not with a launch flag.")
        }

        SettingRow {
            symbol: "terminal"
            heading: qsTr("Claude Code model")
            subtitle: qsTr("A short alias such as opus or sonnet, or a full name such as claude-fable-5")
            trailing: GfTextField {
                text: modelClaude.value ?? ""
                implicitWidth: 200
                placeholderText: qsTr("default")
                onEditingFinished: modelClaude.value = text
            }
        }

        ComboBoxRow {
            symbol: "gauge"
            heading: qsTr("Claude Code effort")
            subtitle: qsTr("How much reasoning it spends before answering")
            model: page.effortLabels
            currentIndex: page.indexOf(page.effortIds, effortClaude.value, 0)
            onActivated: index => effortClaude.value = page.effortIds[index]
        }

        SettingRow {
            symbol: "rocket"
            heading: qsTr("Antigravity model")
            subtitle: qsTr("One of the names printed by \u201cagy models\u201d")
            trailing: GfTextField {
                text: modelAgy.value ?? ""
                implicitWidth: 200
                placeholderText: qsTr("default")
                onEditingFinished: modelAgy.value = text
            }
        }

        ComboBoxRow {
            symbol: "gauge"
            heading: qsTr("Antigravity effort")
            subtitle: qsTr("Antigravity takes three levels, not five")
            model: page.effortLabels.slice(0, 4)
            currentIndex: page.indexOf(page.effortIds, effortAgy.value, 0)
            onActivated: index => effortAgy.value = page.effortIds[index]
        }

        SettingRow {
            symbol: "code"
            heading: qsTr("Codex model")
            trailing: GfTextField {
                text: modelCodex.value ?? ""
                implicitWidth: 200
                placeholderText: qsTr("default")
                onEditingFinished: modelCodex.value = text
            }
        }
    }

    SettingsGroup {
        title: qsTr("Spending")

        SliderRow {
            symbol: "wallet"
            heading: qsTr("Spend cap for Claude Code")
            subtitle: page.budgetUsd > 0
                      ? qsTr("Stop a conversation once it has cost $%1. Claude's own help says this works only in the mode this widget uses.").arg(page.budgetUsd.toFixed(2))
                      : qsTr("No cap. Claude Code bills per conversation, and a long one with a large model is not cheap.")
            value: page.budgetUsd
            from: 0
            to: 20
            stepSize: 0.5
            onMoved: budget.value = value
        }
    }

    SettingsGroup {
        title: qsTr("Starting agents")

        SwitchRow {
            symbol: "flame"
            heading: qsTr("Start the agent when the panel opens")
            subtitle: qsTr("Measured on this machine: raising an agent takes seconds and its first turn tens of seconds. Better spent while you type than after. Off, nothing starts until the first message.")
            checked: warm.value !== false
            onToggled: warm.value = checked
        }

        SettingRow {
            symbol: "terminal"
            heading: qsTr("Terminal")
            subtitle: qsTr("Used for installing an agent, signing in, and \u201copen in terminal\u201d. Both need a real terminal: signing in wants a browser, and installing wants your consent.")

            trailing: GfTextField {
                text: terminal.value ?? "kitty"
                implicitWidth: 180
                onEditingFinished: if (text.length > 0) terminal.value = text
            }
        }
    }

    SettingsGroup {
        title: qsTr("Elsewhere")

        NavRow {
            symbol: "layout-grid"
            heading: qsTr("Widgets & modules")
            subtitle: qsTr("Show or hide the AI button on the bar")
            target: "personalization/taskbar/widgets"
        }
    }
}
