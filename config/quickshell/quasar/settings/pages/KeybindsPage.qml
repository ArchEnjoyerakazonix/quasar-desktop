pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../services"
import "../../widgets"

Item {
    id: root

    property var bindsList: []
    property var appsList: []
    property string searchQuery: ""
    property string appFilter: ""

    // Modal state for Add/Edit
    property bool isEditorOpen: false
    property string editingCombo: ""
    property string selectedAppName: ""
    property string selectedAppExec: ""
    property string selectedAppIcon: ""
    property string customCommand: ""
    property string shortcutDesc: ""

    // Key sequence capture state
    property bool isRecordingKey: false
    property string recordedCombo: ""

    function refresh(): void {
        bindsProc.running = true;
        appsProc.running = true;
    }

    Component.onCompleted: root.refresh()

    // Process to list binds
    Process {
        id: bindsProc
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/quasar/services/keybinds_manager.py", "list_binds"]
        stdout: StdioCollector {
            id: bindsCollector
            onTextChanged: {
                if (!bindsCollector.text) return;
                try {
                    root.bindsList = JSON.parse(bindsCollector.text);
                } catch(e) {}
            }
        }
    }

    // Process to list installed apps
    Process {
        id: appsProc
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/quasar/services/keybinds_manager.py", "list_apps"]
        stdout: StdioCollector {
            id: appsCollector
            onTextChanged: {
                if (!appsCollector.text) return;
                try {
                    root.appsList = JSON.parse(appsCollector.text);
                } catch(e) {}
            }
        }
    }

    // Action Process (save / delete)
    Process {
        id: actionProc
        stdout: StdioCollector {
            onTextChanged: root.refresh()
        }
    }

    function saveShortcut(): void {
        const combo = root.recordedCombo.trim() || root.editingCombo.trim();
        const cmd = root.customCommand.trim() || root.selectedAppExec.trim();
        const desc = root.shortcutDesc.trim() || (root.selectedAppName ? `App: ${root.selectedAppName}` : cmd);

        if (!combo || !cmd) return;

        actionProc.command = [
            "python3",
            Quickshell.env("HOME") + "/.config/quickshell/quasar/services/keybinds_manager.py",
            "save",
            combo,
            cmd,
            desc
        ];
        actionProc.running = true;
        root.isEditorOpen = false;
        root.resetForm();
    }

    function deleteShortcut(combo: string): void {
        actionProc.command = [
            "python3",
            Quickshell.env("HOME") + "/.config/quickshell/quasar/services/keybinds_manager.py",
            "delete",
            combo
        ];
        actionProc.running = true;
    }

    function resetForm(): void {
        root.editingCombo = "";
        root.recordedCombo = "";
        root.selectedAppName = "";
        root.selectedAppExec = "";
        root.selectedAppIcon = "";
        root.customCommand = "";
        root.shortcutDesc = "";
        root.isRecordingKey = false;
        root.appFilter = "";
    }

    // Filtered Binds Model
    readonly property var filteredBinds: {
        if (!root.bindsList) return [];
        const q = root.searchQuery.trim().toLowerCase();
        if (!q) return root.bindsList;
        return root.bindsList.filter(b => 
            (b.combo && b.combo.toLowerCase().includes(q)) ||
            (b.description && b.description.toLowerCase().includes(q)) ||
            (b.exec && b.exec.toLowerCase().includes(q))
        );
    }

    // Filtered Apps Model
    readonly property var filteredApps: {
        if (!root.appsList) return [];
        const q = root.appFilter.trim().toLowerCase();
        if (!q) return root.appsList.slice(0, 30);
        return root.appsList.filter(a =>
            (a.name && a.name.toLowerCase().includes(q)) ||
            (a.exec && a.exec.toLowerCase().includes(q))
        ).slice(0, 30);
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 14

        // Page Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                StyledText {
                    text: "Keybindings & Shortcuts"
                    font.pixelSize: 18
                    font.weight: Font.Bold
                    color: AppearanceService.colOnSurface
                }

                StyledText {
                    text: "Managed directly in ~/.config/hypr/custom/keybinds.lua with auto-reload"
                    font.pixelSize: 11
                    color: AppearanceService.colOnSurfaceVariant
                }
            }

            // Add Shortcut Button
            RippleButton {
                implicitHeight: 32
                implicitWidth: addBtnRow.implicitWidth + 24
                buttonRadius: AppearanceService.rounding.small
                colBackground: AppearanceService.colPrimaryContainer
                colBackgroundHover: AppearanceService.colPrimary
                onClicked: {
                    root.resetForm();
                    root.isEditorOpen = true;
                }

                RowLayout {
                    id: addBtnRow
                    anchors.centerIn: parent
                    spacing: 6

                    MaterialSymbol {
                        text: "add"
                        iconSize: 16
                        color: AppearanceService.colOnPrimaryContainer
                    }

                    StyledText {
                        text: "Add Shortcut"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: AppearanceService.colOnPrimaryContainer
                    }
                }
            }
        }

        // Search bar
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 36
            radius: AppearanceService.rounding.small
            color: AppearanceService.colSurfaceContainerLow
            border.width: 1
            border.color: AppearanceService.colOutlineVariant

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                MaterialSymbol {
                    text: "search"
                    iconSize: 16
                    color: AppearanceService.colOnSurfaceVariant
                }

                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    text: root.searchQuery
                    font.pixelSize: 12
                    font.family: AppearanceService.fontFamily
                    color: AppearanceService.colOnSurface
                    selectionColor: AppearanceService.colPrimary
                    onTextChanged: root.searchQuery = text

                    Text {
                        text: "Search shortcuts or commands..."
                        font.pixelSize: 12
                        font.family: AppearanceService.fontFamily
                        color: AppearanceService.colOnSurfaceVariant
                        visible: !searchInput.text && !searchInput.activeFocus
                    }
                }

                RippleButton {
                    visible: root.searchQuery.length > 0
                    implicitWidth: 20
                    implicitHeight: 20
                    buttonRadius: 10
                    colBackground: "transparent"
                    colBackgroundHover: AppearanceService.colSurfaceContainerHigh
                    onClicked: {
                        searchInput.text = "";
                        root.searchQuery = "";
                    }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "close"
                        iconSize: 12
                        color: AppearanceService.colOnSurfaceVariant
                    }
                }
            }
        }

        // Binds List ScrollView
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            ListView {
                id: bindsListView
                model: root.filteredBinds
                spacing: 6

                delegate: Rectangle {
                    id: bindCard
                    required property var modelData

                    width: bindsListView.width
                    implicitHeight: 52
                    radius: AppearanceService.rounding.small
                    color: AppearanceService.colSurfaceContainer
                    border.width: 1
                    border.color: AppearanceService.colOutlineVariant

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Rectangle {
                            implicitWidth: 32
                            implicitHeight: 32
                            radius: 8
                            color: AppearanceService.colSurfaceContainerLowest

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "keyboard"
                                iconSize: 18
                                color: AppearanceService.colPrimary
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            StyledText {
                                text: bindCard.modelData.description || "Shortcut"
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: AppearanceService.colOnSurface
                                elide: Text.ElideRight
                            }

                            StyledText {
                                text: bindCard.modelData.exec || ""
                                font.pixelSize: 11
                                font.family: AppearanceService.fontFamilyMono
                                color: AppearanceService.colOnSurfaceVariant
                                elide: Text.ElideRight
                            }
                        }

                        KeyChips {
                            sequence: bindCard.modelData.combo || ""
                            chipColor: AppearanceService.colSurfaceContainerHighest
                            textColor: AppearanceService.colPrimary
                        }

                        // Delete button
                        RippleButton {
                            implicitWidth: 28
                            implicitHeight: 28
                            buttonRadius: 6
                            colBackground: "transparent"
                            colBackgroundHover: AppearanceService.colErrorContainer
                            onClicked: root.deleteShortcut(bindCard.modelData.combo)

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "delete"
                                iconSize: 16
                                color: AppearanceService.colError
                            }
                        }
                    }
                }
            }
        }
    }

    // Modal Add / Edit Shortcut Overlay
    Rectangle {
        id: modalOverlay
        anchors.fill: parent
        visible: root.isEditorOpen
        color: Qt.rgba(0, 0, 0, 0.65)
        z: 10

        MouseArea {
            anchors.fill: parent
            onClicked: {
                root.isEditorOpen = false;
                root.resetForm();
            }
        }

        Rectangle {
            id: modalDialog
            anchors.centerIn: parent
            width: 540
            height: 480
            radius: AppearanceService.rounding.medium
            color: AppearanceService.colSurfaceContainer
            border.width: 1
            border.color: AppearanceService.colOutlineVariant
            clip: true

            MouseArea {
                anchors.fill: parent
                // Prevent click propagation to backdrop
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                // Modal Header
                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        Layout.fillWidth: true
                        text: "Add Application Shortcut"
                        font.pixelSize: 16
                        font.weight: Font.Bold
                        color: AppearanceService.colOnSurface
                    }

                    RippleButton {
                        implicitWidth: 24
                        implicitHeight: 24
                        buttonRadius: 12
                        colBackground: "transparent"
                        colBackgroundHover: AppearanceService.colSurfaceContainerHighest
                        onClicked: {
                            root.isEditorOpen = false;
                            root.resetForm();
                        }

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "close"
                            iconSize: 14
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }
                }

                // 1. Interactive Key Grabber / Sequence Input
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    StyledText {
                        text: "1. Shortcut Key Combination"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: AppearanceService.colOnSurfaceVariant
                    }

                    Rectangle {
                        id: keyRecorderBox
                        Layout.fillWidth: true
                        implicitHeight: 44
                        radius: 8
                        color: keyInput.activeFocus ? AppearanceService.colSurfaceContainerHigh : AppearanceService.colSurfaceContainerLowest
                        border.width: keyInput.activeFocus ? 2 : 1
                        border.color: keyInput.activeFocus ? AppearanceService.colPrimary : AppearanceService.colOutlineVariant

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            MaterialSymbol {
                                text: "keyboard"
                                iconSize: 18
                                color: AppearanceService.colPrimary
                            }

                            TextInput {
                                id: keyInput
                                Layout.fillWidth: true
                                text: root.recordedCombo
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                font.family: AppearanceService.fontFamily
                                color: AppearanceService.colPrimary
                                onTextChanged: root.recordedCombo = text

                                Text {
                                    text: "Click and type shortcut (e.g. SUPER + B, SUPER + SHIFT + T)..."
                                    font.pixelSize: 11
                                    color: AppearanceService.colOnSurfaceVariant
                                    visible: !keyInput.text && !keyInput.activeFocus
                                }
                            }
                        }
                    }
                }

                // 2. Application Selection (Searchable)
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 6

                    StyledText {
                        text: "2. Select Application or Custom Command"
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: AppearanceService.colOnSurfaceVariant
                    }

                    // App Filter Bar
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 32
                        radius: 6
                        color: AppearanceService.colSurfaceContainerLowest
                        border.width: 1
                        border.color: AppearanceService.colOutlineVariant

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 6

                            MaterialSymbol {
                                text: "filter_list"
                                iconSize: 14
                                color: AppearanceService.colOnSurfaceVariant
                            }

                            TextInput {
                                id: appFilterInput
                                Layout.fillWidth: true
                                font.pixelSize: 11
                                color: AppearanceService.colOnSurface
                                onTextChanged: root.appFilter = text

                                Text {
                                    text: "Filter applications list..."
                                    font.pixelSize: 11
                                    color: AppearanceService.colOnSurfaceVariant
                                    visible: !appFilterInput.text && !appFilterInput.activeFocus
                                }
                            }
                        }
                    }

                    // Applications Grid / List
                    ScrollView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        ListView {
                            id: appsListView
                            model: root.filteredApps
                            spacing: 4

                            delegate: Rectangle {
                                id: appItem
                                required property var modelData
                                readonly property bool isSelected: root.selectedAppExec === modelData.exec

                                width: appsListView.width
                                implicitHeight: 36
                                radius: 6
                                color: isSelected
                                    ? AppearanceService.colPrimaryContainer
                                    : (appMouse.containsMouse ? AppearanceService.colSurfaceContainerHigh : "transparent")

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    MaterialSymbol {
                                        text: "apps"
                                        iconSize: 16
                                        color: appItem.isSelected ? AppearanceService.colOnPrimaryContainer : AppearanceService.colPrimary
                                    }

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: appItem.modelData.name
                                        font.pixelSize: 12
                                        font.weight: appItem.isSelected ? Font.Bold : Font.Normal
                                        color: appItem.isSelected ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                                        elide: Text.ElideRight
                                    }

                                    StyledText {
                                        text: appItem.modelData.exec
                                        font.pixelSize: 10
                                        font.family: AppearanceService.fontFamilyMono
                                        color: appItem.isSelected ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurfaceVariant
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: appMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.selectedAppName = appItem.modelData.name;
                                        root.selectedAppExec = appItem.modelData.exec;
                                        root.customCommand = appItem.modelData.exec;
                                        root.shortcutDesc = `App: ${appItem.modelData.name}`;
                                    }
                                }
                            }
                        }
                    }
                }

                // 3. Action Buttons
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Item { Layout.fillWidth: true }

                    RippleButton {
                        implicitHeight: 34
                        implicitWidth: 80
                        buttonRadius: 6
                        colBackground: AppearanceService.colSurfaceContainerHigh
                        colBackgroundHover: AppearanceService.colSurfaceContainerHighest
                        onClicked: {
                            root.isEditorOpen = false;
                            root.resetForm();
                        }

                        StyledText {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.pixelSize: 12
                            color: AppearanceService.colOnSurface
                        }
                    }

                    RippleButton {
                        implicitHeight: 34
                        implicitWidth: 120
                        buttonRadius: 6
                        colBackground: (root.recordedCombo.length > 0 && (root.selectedAppExec.length > 0 || root.customCommand.length > 0))
                            ? AppearanceService.colPrimary
                            : AppearanceService.colOutlineVariant
                        enabled: (root.recordedCombo.length > 0 && (root.selectedAppExec.length > 0 || root.customCommand.length > 0))
                        onClicked: root.saveShortcut()

                        StyledText {
                            anchors.centerIn: parent
                            text: "Save Shortcut"
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            color: AppearanceService.colOnPrimary
                        }
                    }
                }
            }
        }
    }
}
