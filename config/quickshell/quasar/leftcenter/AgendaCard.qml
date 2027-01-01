pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * AgendaCard.qml — Notion-style Goal & Milestone Tracker + Task Manager.
 *
 * Clean, monolithic, and deeply focused:
 * - Fix a core objective / goal.
 * - Add milestone checkpoints.
 * - Dynamic progress bar tracking your achievement.
 * - Toggle seamlessly between Goal Mode and Quick Tasks.
 */
ColumnLayout {
    id: root

    Layout.fillWidth: true
    spacing: 8

    signal noteRequested()
    property bool noteOpen: false

    // Tabs: "goal" (Notion Objective) | "tasks" (General To-Do)
    property string activeTab: "goal"
    property bool editingGoal: false

    // ── Внешний заголовок секции (как в Web) ──────────────────────────────
    RowLayout {
        Layout.fillWidth: true

        Text {
            Layout.fillWidth: true
            text: LocaleService.t("agenda.title", "Task Manager")
            font.pixelSize: 13
            font.weight: Font.DemiBold
            font.family: AppearanceService.fontFamily
            color: AppearanceService.colOnSurface
        }

        // Tab Pill Selector
        Rectangle {
            implicitWidth: tabRow.implicitWidth + 4
            implicitHeight: 22
            radius: 11
            color: AppearanceService.colSurfaceContainerHighest

            RowLayout {
                id: tabRow
                anchors.centerIn: parent
                spacing: 2

                // Goal Tab
                Rectangle {
                    implicitWidth: goalTabLabel.implicitWidth + 10
                    implicitHeight: 18
                    radius: 9
                    color: root.activeTab === "goal" ? AppearanceService.colPrimary : "transparent"

                    Text {
                        id: goalTabLabel
                        anchors.centerIn: parent
                        text: LocaleService.t("goal.tab_goal", "Goal")
                        font.pixelSize: 10
                        font.weight: root.activeTab === "goal" ? Font.Bold : Font.Medium
                        font.family: AppearanceService.fontFamily
                        color: root.activeTab === "goal" ? AppearanceService.colOnPrimary : AppearanceService.colOnSurfaceVariant
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeTab = "goal"
                    }
                }

                // Tasks Tab
                Rectangle {
                    implicitWidth: tasksTabLabel.implicitWidth + 10
                    implicitHeight: 18
                    radius: 9
                    color: root.activeTab === "tasks" ? AppearanceService.colPrimary : "transparent"

                    Text {
                        id: tasksTabLabel
                        anchors.centerIn: parent
                        text: LocaleService.t("goal.tab_tasks", "Tasks")
                        font.pixelSize: 10
                        font.weight: root.activeTab === "tasks" ? Font.Bold : Font.Medium
                        font.family: AppearanceService.fontFamily
                        color: root.activeTab === "tasks" ? AppearanceService.colOnPrimary : AppearanceService.colOnSurfaceVariant
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeTab = "tasks"
                    }
                }
            }
        }

        // Quick note toggle
        Rectangle {
            implicitWidth: 22
            implicitHeight: 22
            radius: 6
            color: root.noteOpen ? AppearanceService.colPrimary : (noteBtnHover.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent")

            MaterialSymbol {
                anchors.centerIn: parent
                text: "edit_note"
                iconSize: 14
                color: root.noteOpen ? AppearanceService.colOnPrimary : AppearanceService.colOnSurfaceVariant
            }

            HoverHandler { id: noteBtnHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.noteRequested() }
        }
    }

    // ── Тело карточки (без внутреннего заголовка) ─────────────────────────
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: mainCol.implicitHeight + 24
        radius: AppearanceService.isLiquidGlass ? 20 : 16
        color: AppearanceService.isLiquidGlass ? AppearanceService.glassCardFill : AppearanceService.colSurfaceContainerHigh
        border.width: 1
        border.color: AppearanceService.isLiquidGlass ? AppearanceService.glassRimSoft : Qt.rgba(1, 1, 1, 0.06)
        clip: true

        LiquidGlassOverlay {
            radius: parent.radius
            sheenOpacity: 0.12
            showBorder: false
        }

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            spacing: 10

        // ═════════════════════════════════════════════════════════════════════
        // MODE A: NOTION OBJECTIVE & MILESTONE TRACKER
        // ═════════════════════════════════════════════════════════════════════
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8
            visible: root.activeTab === "goal"

            // 1. Goal Setting Banner (when no goal is set or editing)
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 40
                radius: 10
                visible: !TaskService.goalTitle || root.editingGoal
                color: AppearanceService.colSurfaceContainerHighest
                border.width: 1
                border.color: goalInput.activeFocus ? AppearanceService.colPrimary : Qt.rgba(1, 1, 1, 0.08)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    spacing: 8

                    MaterialSymbol {
                        text: "flag"
                        iconSize: 17
                        color: AppearanceService.colPrimary
                    }

                    TextInput {
                        id: goalInput
                        Layout.fillWidth: true
                        color: AppearanceService.colOnSurface
                        font.pixelSize: 12
                        font.family: AppearanceService.fontFamily
                        font.weight: Font.Medium
                        verticalAlignment: Text.AlignVCenter
                        clip: true
                        text: TaskService.goalTitle
                        onAccepted: {
                            const str = text.trim();
                            if (str.length > 0) {
                                TaskService.setGoal(str);
                                root.editingGoal = false;
                            }
                        }

                        Text {
                            text: LocaleService.t("goal.set_placeholder", "What is your main goal? (Press Enter)...")
                            color: AppearanceService.colOnSurfaceVariant
                            font: goalInput.font
                            visible: goalInput.text.length === 0
                        }
                    }

                    Rectangle {
                        implicitWidth: lockLabel.implicitWidth + 12
                        implicitHeight: 24
                        radius: 6
                        color: AppearanceService.colPrimary
                        visible: goalInput.text.trim().length > 0

                        Text {
                            id: lockLabel
                            anchors.centerIn: parent
                            text: LocaleService.t("goal.lock_in", "Lock in")
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            font.family: AppearanceService.fontFamily
                            color: AppearanceService.colOnPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const str = goalInput.text.trim();
                                if (str.length > 0) {
                                    TaskService.setGoal(str);
                                    root.editingGoal = false;
                                }
                            }
                        }
                    }
                }
            }

            // 2. Pinned Active Goal Card (with Progress Bar)
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: goalCol.implicitHeight + 16
                radius: 12
                visible: Boolean(TaskService.goalTitle) && !root.editingGoal
                color: Qt.alpha(AppearanceService.colPrimary, 0.08)
                border.width: 1
                border.color: Qt.alpha(AppearanceService.colPrimary, 0.22)

                ColumnLayout {
                    id: goalCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 6

                    // Upper row: Title + Actions
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        MaterialSymbol {
                            text: TaskService.goalProgress >= 1.0 ? "verified" : "flag"
                            iconSize: 16
                            color: AppearanceService.colPrimary
                        }

                        Text {
                            Layout.fillWidth: true
                            text: TaskService.goalTitle
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            font.family: AppearanceService.fontFamily
                            color: AppearanceService.colOnSurface
                            elide: Text.ElideRight
                        }

                        // Edit goal button
                        Rectangle {
                            implicitWidth: 20
                            implicitHeight: 20
                            radius: 10
                            color: editHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "edit"
                                iconSize: 13
                                color: AppearanceService.colOnSurfaceVariant
                            }

                            HoverHandler { id: editHover }
                            TapHandler {
                                onTapped: {
                                    goalInput.text = TaskService.goalTitle;
                                    root.editingGoal = true;
                                }
                            }
                        }

                        // Clear goal button
                        Rectangle {
                            implicitWidth: 20
                            implicitHeight: 20
                            radius: 10
                            color: clearHover.hovered ? Qt.alpha(AppearanceService.colError, 0.20) : "transparent"

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "close"
                                iconSize: 14
                                color: clearHover.hovered ? AppearanceService.colError : AppearanceService.colOnSurfaceVariant
                            }

                            HoverHandler { id: clearHover }
                            TapHandler { onTapped: TaskService.clearGoal() }
                        }
                    }

                    // Progress Bar
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 6
                        radius: 3
                        color: Qt.alpha(AppearanceService.colOnSurface, 0.10)
                        clip: true

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: Math.max(0, Math.min(parent.width, parent.width * TaskService.goalProgress))
                            radius: 3
                            color: AppearanceService.colPrimary

                            Behavior on width {
                                NumberAnimation {
                                    duration: 250
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }

                    // Progress Stats Subtitle
                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: TaskService.goalProgress >= 1.0
                                ? LocaleService.t("goal.completed_celebrate", "🎉 Goal Achieved!")
                                : (TaskService.goalDoneCount + " / " + TaskService.goalTotalCount + " " +
                                  (LocaleService.currentLanguage === "ru" ? "пунктов" : "done") +
                                  " • " + Math.round(TaskService.goalProgress * 100) + "%")
                            font.pixelSize: 10
                            font.weight: TaskService.goalProgress >= 1.0 ? Font.Bold : Font.Medium
                            font.family: AppearanceService.fontFamilyMono
                            color: TaskService.goalProgress >= 1.0
                                ? AppearanceService.colPrimary
                                : AppearanceService.colOnSurfaceVariant
                        }

                        Item { Layout.fillWidth: true }
                    }
                }
            }

            // 3. Milestone Checkpoints List
            Item {
                Layout.fillWidth: true
                implicitHeight: Math.min(stepsCol.implicitHeight, 160)
                visible: Boolean(TaskService.goalTitle) && (TaskService.goalItems || []).length > 0
                clip: true

                Flickable {
                    anchors.fill: parent
                    contentHeight: stepsCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: stepsCol
                        width: parent.width
                        spacing: 2

                        Repeater {
                            model: TaskService.goalItems || []

                            delegate: Rectangle {
                                id: stepRow
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 28
                                radius: 6
                                color: stepHover.hovered ? Qt.rgba(1, 1, 1, 0.05) : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    spacing: 8

                                    // Circular Checkbox
                                    Rectangle {
                                        implicitWidth: 16
                                        implicitHeight: 16
                                        radius: 8
                                        color: stepRow.modelData.done ? AppearanceService.colPrimary : "transparent"
                                        border.width: 1.5
                                        border.color: stepRow.modelData.done ? AppearanceService.colPrimary : AppearanceService.colOutlineVariant

                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            text: "check"
                                            iconSize: 11
                                            color: AppearanceService.colOnPrimary
                                            visible: stepRow.modelData.done
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: TaskService.toggleGoalItem(stepRow.modelData.id)
                                        }
                                    }

                                    // Step Title
                                    Text {
                                        Layout.fillWidth: true
                                        text: stepRow.modelData.title || ""
                                        font.pixelSize: 11
                                        font.family: AppearanceService.fontFamily
                                        color: stepRow.modelData.done
                                            ? Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.6)
                                            : AppearanceService.colOnSurface
                                        font.strikeout: stepRow.modelData.done
                                        elide: Text.ElideRight

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: TaskService.toggleGoalItem(stepRow.modelData.id)
                                        }
                                    }

                                    // Delete step button on hover
                                    Rectangle {
                                        implicitWidth: 18
                                        implicitHeight: 18
                                        radius: 9
                                        visible: stepHover.hovered
                                        color: delStepHover.hovered ? Qt.alpha(AppearanceService.colError, 0.20) : "transparent"

                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            text: "close"
                                            iconSize: 12
                                            color: delStepHover.hovered ? AppearanceService.colError : AppearanceService.colOnSurfaceVariant
                                        }

                                        HoverHandler { id: delStepHover }
                                        TapHandler { onTapped: TaskService.removeGoalItem(stepRow.modelData.id) }
                                    }
                                }

                                HoverHandler { id: stepHover }
                            }
                        }
                    }
                }
            }

            // 4. Add Step Input
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 32
                radius: 8
                visible: Boolean(TaskService.goalTitle)
                color: AppearanceService.colSurfaceContainerHighest
                border.width: addStepInput.activeFocus ? 1.5 : 1
                border.color: addStepInput.activeFocus ? AppearanceService.colPrimary : Qt.rgba(1, 1, 1, 0.04)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6

                    MaterialSymbol {
                        text: "add_circle"
                        iconSize: 15
                        color: addStepInput.activeFocus ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                    }

                    TextInput {
                        id: addStepInput
                        Layout.fillWidth: true
                        color: AppearanceService.colOnSurface
                        font.pixelSize: 11
                        font.family: AppearanceService.fontFamily
                        verticalAlignment: Text.AlignVCenter
                        clip: true
                        onAccepted: {
                            const str = text.trim();
                            if (str.length > 0) {
                                TaskService.addGoalItem(str);
                                text = "";
                            }
                        }

                        Text {
                            text: LocaleService.t("goal.add_step", "Add milestone step (Press Enter)...")
                            color: AppearanceService.colOnSurfaceVariant
                            font: addStepInput.font
                            visible: addStepInput.text.length === 0
                        }
                    }
                }
            }
        }

        // ═════════════════════════════════════════════════════════════════════
        // MODE B: GENERAL TASKS (TO-DO LIST)
        // ═════════════════════════════════════════════════════════════════════
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8
            visible: root.activeTab === "tasks"

            // Quick Add Input
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 32
                radius: 8
                color: AppearanceService.colSurfaceContainerHighest
                border.width: addInput.activeFocus ? 1.5 : 1
                border.color: addInput.activeFocus ? AppearanceService.colPrimary : Qt.rgba(1, 1, 1, 0.04)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6

                    MaterialSymbol {
                        text: "add_task"
                        iconSize: 15
                        color: addInput.activeFocus ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                    }

                    TextInput {
                        id: addInput
                        Layout.fillWidth: true
                        color: AppearanceService.colOnSurface
                        font.pixelSize: 11
                        font.family: AppearanceService.fontFamily
                        verticalAlignment: Text.AlignVCenter
                        clip: true
                        onAccepted: {
                            const str = text.trim();
                            if (str.length > 0) {
                                TaskService.create(str, 0, "normal", "");
                                text = "";
                            }
                        }

                        Text {
                            text: LocaleService.t("tasks.placeholder", "Add a task (Press Enter)...")
                            color: AppearanceService.colOnSurfaceVariant
                            font: addInput.font
                            visible: addInput.text.length === 0
                        }
                    }
                }
            }

            // Tasks List Area
            Item {
                Layout.fillWidth: true
                implicitHeight: Math.min(tasksCol.implicitHeight, 160)
                visible: TaskService.pending.length > 0
                clip: true

                Flickable {
                    anchors.fill: parent
                    contentHeight: tasksCol.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: tasksCol
                        width: parent.width
                        spacing: 2

                        Repeater {
                            model: TaskService.pending

                            delegate: Rectangle {
                                id: taskRow
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 28
                                radius: 6
                                color: rowHover.hovered ? Qt.rgba(1, 1, 1, 0.05) : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    spacing: 8

                                    // Checkbox button
                                    Rectangle {
                                        implicitWidth: 16
                                        implicitHeight: 16
                                        radius: 5
                                        color: taskRow.modelData.done ? AppearanceService.colPrimary : "transparent"
                                        border.width: 1.5
                                        border.color: taskRow.modelData.done ? AppearanceService.colPrimary : AppearanceService.colOutline

                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            text: "check"
                                            iconSize: 11
                                            color: AppearanceService.colOnPrimary
                                            visible: taskRow.modelData.done
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: TaskService.toggleDone(taskRow.modelData.id)
                                        }
                                    }

                                    // Task Title
                                    Text {
                                        Layout.fillWidth: true
                                        text: taskRow.modelData.title || "Untitled"
                                        elide: Text.ElideRight
                                        font.pixelSize: 11
                                        font.family: AppearanceService.fontFamily
                                        color: taskRow.modelData.done ? AppearanceService.colOnSurfaceVariant : AppearanceService.colOnSurface
                                        font.strikeout: taskRow.modelData.done
                                    }

                                    // High Priority chip
                                    Rectangle {
                                        visible: taskRow.modelData.priority === "high"
                                        implicitWidth: 32
                                        implicitHeight: 14
                                        radius: 3
                                        color: Qt.rgba(1, 0.3, 0.3, 0.18)

                                        Text {
                                            anchors.centerIn: parent
                                            text: "High"
                                            font.pixelSize: 8
                                            font.weight: Font.Bold
                                            font.family: AppearanceService.fontFamily
                                            color: AppearanceService.colError
                                        }
                                    }
                                }

                                HoverHandler { id: rowHover }
                            }
                        }
                    }
                }
            }
        }
    }
}
}
