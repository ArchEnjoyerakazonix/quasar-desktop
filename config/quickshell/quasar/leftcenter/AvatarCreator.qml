pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs as Dialogs
import Quickshell
import Quickshell.Io
import "../services"
import "../widgets"

ColumnLayout {
    id: root

    required property string petDirectory
    property string stateRoot: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/chibi-pet/avatar-drafts"
    property bool expanded: false
    property var references: []
    property string editBaseReference: ""
    property string editingAvatarName: ""
    property var draft: null
    property var drafts: []
    property int stateIndex: 0
    property int imageRevision: 0
    property bool generating: false
    property string feedback: ""
    property var states: ["idle", "thinking", "speaking", "error", "listening", "permission", "attachment", "success", "pout", "sleepy", "lonely", "petting", "blush", "hover"]
    property int previewFrame: 0
    onStateIndexChanged: previewFrame = 0
    Timer { interval: 240; repeat: true; running: root.expanded && root.draft !== null; onTriggered: root.previewFrame = (root.previewFrame + 1) % 4 }

    signal published()

    spacing: 6

    function startEditing(name: string, imagePath: string): void {
        root.editingAvatarName = name;
        root.editBaseReference = imagePath;
        root.references = [];
        root.draft = null;
        root.stateIndex = 0;
        nameInput.text = name + " (edited)";
        descInput.text = "Keep the character's existing appearance and outfit. Changes: ";
        root.feedback = "Editing " + name + ": describe the attributes to add or change. The result will be a new avatar.";
        root.expanded = true;
        if (!worker.running) root.run("list", {});
    }

    function allReferences(): var {
        return root.editBaseReference ? [root.editBaseReference].concat(root.references.slice(0, 7)) : root.references;
    }

    function exportAgentTask(): void {
        let name = nameInput.text.trim();
        let desc = descInput.text.trim();
        if (!name || !desc) {
            root.feedback = "Please enter character name and visual description first.";
            return;
        }
        let safeId = "custom-" + name.toLowerCase().replace(/[^a-z0-9_-]/g, "_");
        let taskData = {
            name: name,
            description: desc,
            references: root.allReferences(),
            target_dimensions: "543x724",
            background: "transparent alpha (clean cutout, no white outline)",
            states: root.states,
            target_directory: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/chibi-pet/avatars/" + safeId
        };
        let agentPrompt = "сгенерируй и установи нового чиби-аватара для компаньона:\n"
            + "• имя: " + name + "\n"
            + "• описание: " + desc + "\n"
            + (root.allReferences().length > 0 ? ("• референсы: " + root.allReferences().join(", ") + "\n") : "")
            + "• состояния (13 шт): " + root.states.join(", ") + "\n"
            + "• холст: 543x724, чистый прозрачный rgba фон\n"
            + "• путь: ~/.local/state/chibi-pet/avatars/" + safeId + "/ с файлом avatar.json\n"
            + "файл задачи сохранён в ~/.local/state/chibi-pet/avatar_task.json.";

        Quickshell.clipboardText = agentPrompt;
        ClipboardService.copyText(agentPrompt);
        root.run("export_task", {task: taskData, prompt: agentPrompt});
    }

    function run(action: string, fields: var): void {
        if (worker.running) return;
        worker.action = action;
        worker.payload = JSON.stringify(Object.assign({action: action}, fields));
        worker.running = true;
    }

    function generateNext(): void {
        if (!root.generating || !root.draft) return;
        let missing = root.states.findIndex(s => !root.draft.states[s] || !root.draft.frames || !root.draft.frames[s]);
        if (missing < 0) {
            root.generating = false;
            root.feedback = "All animation states ready. Review transitions before adding to collection.";
            return;
        }
        root.stateIndex = missing;
        root.feedback = "Generating: " + root.states[missing] + " (" + (missing + 1) + "/" + root.states.length + ")…";
        root.run("generate", {id: root.draft.id, state: root.states[missing]});
    }

    Dialogs.FileDialog {
        id: files
        title: root.editBaseReference ? "Choose up to 7 additional references" : "Choose references (up to 8 images)"
        fileMode: Dialogs.FileDialog.OpenFiles
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)"]
        onAccepted: {
            root.references = selectedFiles.slice(0, root.editBaseReference ? 7 : 8).map(f => decodeURIComponent(f.toString().replace(/^file:\/\//, "")));
        }
    }

    Process {
        id: worker
        property string action: ""
        property string payload: ""
        stdinEnabled: true
        command: ["python3", root.petDirectory + "/avatar_drafts.py"]
        onStarted: write(payload + "\n")
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (!result.ok) {
                        root.generating = false;
                        root.feedback = result.error || "Generation error";
                        return;
                    }
                    if (worker.action === "list") {
                        root.drafts = result.value;
                    } else if (worker.action === "create") {
                        root.draft = result.value;
                        root.stateIndex = 0;
                        root.generating = true;
                        root.drafts = [result.value].concat(root.drafts);
                        root.feedback = "Draft created. Generating states…";
                    } else if (worker.action === "generate") {
                        root.draft = result.value;
                        root.imageRevision++;
                        root.drafts = root.drafts.map(d => d.id === result.value.id ? result.value : d);
                    } else if (worker.action === "publish") {
                        root.feedback = "Avatar added to collection!";
                        root.draft = null;
                        root.published();
                    } else if (worker.action === "export_task") {
                        root.feedback = "Task saved to avatar_task.json & prompt copied! Paste in Antigravity to build.";
                    }
                    if (root.generating && !worker.running) {
                        Qt.callLater(root.generateNext);
                    }
                } catch(e) {
                    root.generating = false;
                    root.feedback = "Failed to parse generator response";
                }
            }
        }
        onExited: {
            if (root.generating) Qt.callLater(root.generateNext);
            else if (action === "publish") Qt.callLater(() => root.run("list", {}));
        }
    }

    // ── Header Toggle Button ───────────────────────────────────────────────
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 36
        radius: 10
        color: headerMouse.containsMouse ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : Qt.alpha(AppearanceService.colOnSurface, 0.06)
        border.width: 1
        border.color: Qt.alpha(AppearanceService.colOnSurface, 0.08)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 8

            MaterialSymbol {
                text: "auto_fix_high"
                iconSize: 16
                color: root.expanded ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
            }

            Text {
                Layout.fillWidth: true
                text: "Create chibi (AI generator)"
                font.family: AppearanceService.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
                color: AppearanceService.colOnSurface
            }

            MaterialSymbol {
                text: root.expanded ? "expand_more" : "chevron_right"
                iconSize: 16
                color: AppearanceService.colOnSurfaceVariant
            }
        }

        MouseArea {
            id: headerMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.expanded = !root.expanded;
                if (root.expanded) root.run("list", {});
            }
        }
    }

    // ── Main Creator Card ──────────────────────────────────────────────────
    Rectangle {
        Layout.fillWidth: true
        visible: root.expanded
        implicitHeight: creatorCol.implicitHeight + 20
        radius: 14
        color: Qt.alpha(AppearanceService.colOnSurface, 0.045)
        border.width: 1
        border.color: Qt.alpha(AppearanceService.colOnSurface, 0.08)

        ColumnLayout {
            id: creatorCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 8

            Button {
                id: cancelEditButton
                Layout.fillWidth: true
                visible: root.editBaseReference.length > 0
                text: "Cancel editing · Create new avatar"
                font.family: AppearanceService.fontFamily
                font.pixelSize: 12
                contentItem: Text {
                    text: cancelEditButton.text
                    font: cancelEditButton.font
                    color: AppearanceService.colOnSurface
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    implicitHeight: 34
                    radius: 10
                    color: Qt.alpha(AppearanceService.colOnSurface, cancelEditButton.hovered || cancelEditButton.down ? 0.13 : 0.07)
                    border.width: cancelEditButton.visualFocus ? 1 : 0
                    border.color: AppearanceService.colPrimary
                }
                onClicked: {
                    root.editBaseReference = "";
                    root.editingAvatarName = "";
                    root.references = [];
                    nameInput.clear();
                    descInput.clear();
                    root.feedback = "";
                }
            }

            // ── Character Name ─────────────────────────────────────────────
            Text {
                text: "Character name"
                font.family: AppearanceService.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: AppearanceService.colOnSurfaceVariant
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                radius: 8
                color: AppearanceService.colSurfaceContainer
                border.width: nameInput.activeFocus ? 2 : 1
                border.color: nameInput.activeFocus ? AppearanceService.colPrimary : Qt.alpha(AppearanceService.colOnSurface, 0.12)

                TextInput {
                    id: nameInput
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 12
                    color: AppearanceService.colOnSurface
                    selectByMouse: true
                    clip: true

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: "e.g. Sparkle, Kurumi…"
                        color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.6)
                        font: parent.font
                        visible: !nameInput.text && !nameInput.activeFocus
                    }
                }
            }

            // ── Description & Style ────────────────────────────────────────
            Text {
                text: "Appearance and details"
                font.family: AppearanceService.fontFamily
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: AppearanceService.colOnSurfaceVariant
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 74
                radius: 8
                color: AppearanceService.colSurfaceContainer
                border.width: descInput.activeFocus ? 2 : 1
                border.color: descInput.activeFocus ? AppearanceService.colPrimary : Qt.alpha(AppearanceService.colOnSurface, 0.12)

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 8
                    contentWidth: width
                    contentHeight: descInput.implicitHeight
                    clip: true

                    TextEdit {
                        id: descInput
                        width: parent.width
                        wrapMode: TextEdit.Wrap
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 12
                        color: AppearanceService.colOnSurface
                        selectByMouse: true

                        Text {
                            anchors.fill: parent
                            text: "Outfit, hairstyle, eye color, and key chibi visual style…"
                            color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.6)
                            font: parent.font
                            visible: !descInput.text && !descInput.activeFocus
                            wrapMode: Text.Wrap
                        }
                    }
                }
            }

            // ── References Picker Button ───────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 34
                radius: 8
                color: refMouse.containsMouse ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : Qt.alpha(AppearanceService.colOnSurface, 0.06)
                border.width: 1
                border.color: Qt.alpha(AppearanceService.colOnSurface, 0.08)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    MaterialSymbol {
                        text: "photo_library"
                        iconSize: 16
                        color: root.references.length > 0 ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.references.length > 0
                              ? "References selected (" + root.references.length + "/8)"
                              : "Add references (up to 8 images)"
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 12
                        color: AppearanceService.colOnSurface
                    }

                    Rectangle {
                        visible: root.references.length > 0
                        implicitWidth: 20
                        implicitHeight: 20
                        radius: 10
                        color: Qt.alpha(AppearanceService.colPrimary, 0.2)
                        Text {
                            anchors.centerIn: parent
                            text: String(root.references.length)
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            color: AppearanceService.colPrimary
                        }
                    }
                }

                MouseArea {
                    id: refMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: files.open()
                }
            }

            // ── Primary Action: Delegate to AI Agent ────────────────────────
            Rectangle {
                id: delegateBtn
                Layout.fillWidth: true
                implicitHeight: 36
                radius: 8
                enabled: !worker.running && !root.generating && nameInput.text.trim().length > 0 && descInput.text.trim().length > 0
                opacity: enabled ? 1.0 : 0.4
                color: delegateHover.containsMouse && enabled ? Qt.lighter(AppearanceService.colPrimary, 1.1) : AppearanceService.colPrimary

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    MaterialSymbol {
                        text: "smart_toy"
                        iconSize: 16
                        color: AppearanceService.colOnPrimary
                    }

                    Text {
                        text: "Delegate to AI Agent"
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: AppearanceService.colOnPrimary
                    }
                }

                MouseArea {
                    id: delegateHover
                    anchors.fill: parent
                    hoverEnabled: parent.enabled
                    cursorShape: parent.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (parent.enabled) {
                            root.exportAgentTask();
                        }
                    }
                }
            }

            // ── Secondary Action: Direct API Generate ──────────────────────
            Rectangle {
                id: createBtn
                Layout.fillWidth: true
                implicitHeight: 32
                radius: 8
                enabled: !worker.running && !root.generating && nameInput.text.trim().length > 0 && descInput.text.trim().length > 0
                opacity: enabled ? 1.0 : 0.4
                color: createHover.containsMouse && enabled ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : Qt.alpha(AppearanceService.colOnSurface, 0.06)
                border.width: 1
                border.color: Qt.alpha(AppearanceService.colOnSurface, 0.1)

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    MaterialSymbol {
                        visible: worker.running || root.generating
                        text: "progress_activity"
                        iconSize: 14
                        color: AppearanceService.colOnSurface
                        RotationAnimation on rotation {
                            running: worker.running || root.generating
                            from: 0; to: 360; duration: 900; loops: Animation.Infinite
                        }
                    }

                    MaterialSymbol {
                        visible: !worker.running && !root.generating
                        text: "bolt"
                        iconSize: 14
                        color: AppearanceService.colOnSurfaceVariant
                    }

                    Text {
                        text: worker.running || root.generating ? "Generating via direct API…" : "Direct API generate"
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: AppearanceService.colOnSurface
                    }
                }

                MouseArea {
                    id: createHover
                    anchors.fill: parent
                    hoverEnabled: parent.enabled
                    cursorShape: parent.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (parent.enabled) {
                            root.run("create", {name: nameInput.text, description: descInput.text, references: root.allReferences()});
                        }
                    }
                }
            }

            // ── Status / Error Feedback Banner ─────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                visible: root.feedback.length > 0
                implicitHeight: fbText.implicitHeight + 12
                radius: 8
                color: root.feedback.indexOf("Error") >= 0 || root.feedback.indexOf("exceeded") >= 0 || root.feedback.indexOf("error") >= 0 || root.feedback.indexOf("Failed") >= 0
                       ? Qt.alpha(AppearanceService.colError, 0.15)
                       : Qt.alpha(AppearanceService.colPrimary, 0.12)
                border.width: 1
                border.color: root.feedback.indexOf("Error") >= 0 || root.feedback.indexOf("exceeded") >= 0 || root.feedback.indexOf("error") >= 0 || root.feedback.indexOf("Failed") >= 0
                              ? Qt.alpha(AppearanceService.colError, 0.3)
                              : Qt.alpha(AppearanceService.colPrimary, 0.25)

                Text {
                    id: fbText
                    anchors.fill: parent
                    anchors.margins: 6
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    text: root.feedback
                    wrapMode: Text.Wrap
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 11
                    color: AppearanceService.colOnSurface
                }
            }

            // ── Draft Selection ────────────────────────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.drafts.length > 0 && !root.generating
                spacing: 4

                Text {
                    text: "Active drafts"
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: AppearanceService.colOnSurfaceVariant
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: root.drafts.slice(0, 3)
                        delegate: Rectangle {
                            id: draftChip
                            required property var modelData
                            required property int index

                            readonly property bool isSelected: root.draft && root.draft.id === draftChip.modelData.id

                            implicitHeight: 28
                            implicitWidth: dText.implicitWidth + 16
                            radius: 14
                            color: isSelected ? Qt.alpha(AppearanceService.colPrimary, 0.25)
                                              : (dMouse.containsMouse ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : Qt.alpha(AppearanceService.colOnSurface, 0.06))
                            border.width: 1
                            border.color: isSelected ? AppearanceService.colPrimary : Qt.alpha(AppearanceService.colOnSurface, 0.08)

                            Text {
                                id: dText
                                anchors.centerIn: parent
                                text: draftChip.modelData.name || "Draft " + (draftChip.index + 1)
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 11
                                font.weight: draftChip.isSelected ? Font.Bold : Font.Normal
                                color: draftChip.isSelected ? AppearanceService.colPrimary : AppearanceService.colOnSurface
                            }

                            MouseArea {
                                id: dMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.draft = draftChip.modelData;
                                    root.stateIndex = 0;
                                }
                            }
                        }
                    }
                }
            }

            // ── State Preview & Generation Controls ────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.draft !== null
                spacing: 8

                // Preview canvas
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 180
                    radius: 10
                    color: Qt.alpha(AppearanceService.colSurfaceContainerLowest, 0.6)
                    border.width: 1
                    border.color: Qt.alpha(AppearanceService.colOnSurface, 0.08)
                    clip: true

                    Repeater {
                        model: root.states
                        delegate: Image {
                            required property string modelData
                            anchors.fill: parent
                            fillMode: Image.PreserveAspectFit
                            source: root.draft && root.draft.states[modelData]
                                    ? "file://" + root.stateRoot + "/" + root.draft.id + "/" + modelData + (root.draft.frames && root.draft.frames[modelData] ? "-frames.png" : ".png") + "?v=" + root.imageRevision
                                    : ""
                            sourceClipRect: root.draft && root.draft.frames && root.draft.frames[modelData] ? Qt.rect(root.previewFrame * 543, 0, 543, 724) : Qt.rect(0, 0, 0, 0)
                            cache: false
                            opacity: root.states[root.stateIndex] === modelData ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                        }
                    }

                    // Current state badge
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.margins: 8
                        implicitHeight: 22
                        implicitWidth: stateBadgeRow.implicitWidth + 12
                        radius: 6
                        color: Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.85)

                        RowLayout {
                            id: stateBadgeRow
                            anchors.centerIn: parent
                            spacing: 4

                            Rectangle {
                                implicitWidth: 6; implicitHeight: 6; radius: 3
                                color: root.draft && root.draft.states[root.states[root.stateIndex]] ? "#4CAF50" : "#FFA726"
                            }

                            Text {
                                text: root.states[root.stateIndex]
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: AppearanceService.colOnSurface
                            }
                        }
                    }
                }

                // Horizontal state chips row
                Flickable {
                    Layout.fillWidth: true
                    implicitHeight: 30
                    contentWidth: statePillsRow.implicitWidth
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    RowLayout {
                        id: statePillsRow
                        spacing: 4

                        Repeater {
                            model: root.states
                            delegate: Rectangle {
                                id: statePill
                                required property string modelData
                                required property int index

                                readonly property bool isCurrent: root.stateIndex === statePill.index
                                readonly property bool isReady: root.draft && root.draft.states[statePill.modelData]

                                implicitHeight: 24
                                implicitWidth: spText.implicitWidth + 14
                                radius: 6
                                color: isCurrent ? Qt.alpha(AppearanceService.colPrimary, 0.25)
                                                 : (spMouse.containsMouse ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : Qt.alpha(AppearanceService.colOnSurface, 0.05))
                                border.width: 1
                                border.color: isCurrent ? AppearanceService.colPrimary
                                                        : (isReady ? Qt.alpha("#4CAF50", 0.4) : Qt.alpha(AppearanceService.colOnSurface, 0.08))

                                Text {
                                    id: spText
                                    anchors.centerIn: parent
                                    text: statePill.modelData
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 10
                                    font.weight: statePill.isCurrent ? Font.Bold : Font.Normal
                                    color: statePill.isCurrent ? AppearanceService.colPrimary
                                                               : (statePill.isReady ? AppearanceService.colOnSurface : AppearanceService.colOnSurfaceVariant)
                                }

                                MouseArea {
                                    id: spMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.stateIndex = statePill.index
                                }
                            }
                        }
                    }
                }

                // Controls row: Continue / Regenerate
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 32
                        radius: 8
                        enabled: !worker.running && !root.generating
                        opacity: enabled ? 1.0 : 0.4
                        color: contHover.containsMouse && enabled ? Qt.alpha(AppearanceService.colOnSurface, 0.14) : Qt.alpha(AppearanceService.colOnSurface, 0.08)

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 4
                            MaterialSymbol { text: "play_arrow"; iconSize: 15; color: AppearanceService.colOnSurface }
                            Text {
                                text: "Continue"
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: AppearanceService.colOnSurface
                            }
                        }

                        MouseArea {
                            id: contHover
                            anchors.fill: parent
                            hoverEnabled: parent.enabled
                            cursorShape: parent.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (parent.enabled) {
                                    root.generating = true;
                                    root.generateNext();
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 32
                        radius: 8
                        enabled: !worker.running && !root.generating
                        opacity: enabled ? 1.0 : 0.4
                        color: regenHover.containsMouse && enabled ? Qt.alpha(AppearanceService.colOnSurface, 0.14) : Qt.alpha(AppearanceService.colOnSurface, 0.08)

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 4
                            MaterialSymbol { text: "refresh"; iconSize: 15; color: AppearanceService.colOnSurface }
                            Text {
                                text: "Regenerate"
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: AppearanceService.colOnSurface
                            }
                        }

                        MouseArea {
                            id: regenHover
                            anchors.fill: parent
                            hoverEnabled: parent.enabled
                            cursorShape: parent.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (parent.enabled) {
                                    root.run("generate", {id: root.draft.id, state: root.states[root.stateIndex]});
                                }
                            }
                        }
                    }
                }

                // Add to collection button
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 36
                    radius: 8
                    readonly property bool allReady: root.draft && root.draft.frames && root.states.every(s => root.draft.states[s] && root.draft.frames[s])
                    enabled: !worker.running && !root.generating && allReady
                    opacity: enabled ? 1.0 : 0.4
                    color: pubHover.containsMouse && enabled ? Qt.lighter("#2E7D32", 1.1) : "#2E7D32"

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        MaterialSymbol {
                            text: "check_circle"
                            iconSize: 16
                            color: "#FFFFFF"
                        }

                        Text {
                            text: "Add to collection"
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: "#FFFFFF"
                        }
                    }

                    MouseArea {
                        id: pubHover
                        anchors.fill: parent
                        hoverEnabled: parent.enabled
                        cursorShape: parent.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (parent.enabled) {
                                root.run("publish", {id: root.draft.id});
                            }
                        }
                    }
                }
            }
        }
    }
}
