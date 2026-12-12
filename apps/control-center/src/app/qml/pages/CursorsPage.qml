import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    // Icon Themes
    SettingsGroup {
        title: qsTr("Icon theme")

        ComboBoxRow {
            id: iconCombo
            symbol: "apps"
            heading: qsTr("System icon pack")
            subtitle: qsTr("Icons used in launcher, file manager and panel")
            model: IconThemes.iconThemes
            currentIndex: {
                let current = IconThemes.currentIconTheme;
                for (let i = 0; i < IconThemes.iconThemes.length; i++) {
                    let item = IconThemes.iconThemes[i];
                    if (item.id === current || item.name === current) {
                        return i;
                    }
                }
                return 0;
            }
            onActivated: index => {
                let item = IconThemes.iconThemes[index];
                if (item) {
                    IconThemes.setIconTheme(item.id || item.name);
                }
            }
        }

        // Visual icon pack preview strip
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 88
            radius: Theme.radiusCard
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.outlineVariant

            RowLayout {
                anchors.centerIn: parent
                spacing: 36

                // Folders
                Column {
                    spacing: 6

                    Image {
                        id: folderIcon
                        width: 42
                        height: 42
                        sourceSize: Qt.size(42, 42)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        source: IconThemes.resolveIcon(IconThemes.currentIconTheme, ["folder", "inode-directory"])
                        anchors.horizontalCenter: parent.horizontalCenter

                        GfIcon {
                            anchors.centerIn: parent
                            name: "folder"
                            size: 32
                            color: Theme.primary
                            visible: folderIcon.status !== Image.Ready
                        }
                    }
                    Text {
                        text: qsTr("Folders")
                        color: Theme.onSurfaceColor
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                }

                // Terminal / Utilities
                Column {
                    spacing: 6

                    Image {
                        id: termIcon
                        width: 42
                        height: 42
                        sourceSize: Qt.size(42, 42)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        source: IconThemes.resolveIcon(IconThemes.currentIconTheme, ["utilities-terminal", "terminal", "org.gnome.Terminal", "alacritty"])
                        anchors.horizontalCenter: parent.horizontalCenter

                        GfIcon {
                            anchors.centerIn: parent
                            name: "terminal"
                            size: 32
                            color: "#38BDF8"
                            visible: termIcon.status !== Image.Ready
                        }
                    }
                    Text {
                        text: qsTr("Terminal")
                        color: Theme.onSurfaceColor
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                }

                // File Manager
                Column {
                    spacing: 6

                    Image {
                        id: filesIcon
                        width: 42
                        height: 42
                        sourceSize: Qt.size(42, 42)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        source: IconThemes.resolveIcon(IconThemes.currentIconTheme, ["system-file-manager", "org.gnome.Nautilus", "org.kde.dolphin", "file-manager"])
                        anchors.horizontalCenter: parent.horizontalCenter

                        GfIcon {
                            anchors.centerIn: parent
                            name: "desktop"
                            size: 32
                            color: "#FBBF24"
                            visible: filesIcon.status !== Image.Ready
                        }
                    }
                    Text {
                        text: qsTr("Files")
                        color: Theme.onSurfaceColor
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                }

                // Settings
                Column {
                    spacing: 6

                    Image {
                        id: settingsIcon
                        width: 42
                        height: 42
                        sourceSize: Qt.size(42, 42)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        source: IconThemes.resolveIcon(IconThemes.currentIconTheme, ["preferences-system", "systemsettings", "preferences-desktop"])
                        anchors.horizontalCenter: parent.horizontalCenter

                        GfIcon {
                            anchors.centerIn: parent
                            name: "settings-2"
                            size: 32
                            color: "#FB7185"
                            visible: settingsIcon.status !== Image.Ready
                        }
                    }
                    Text {
                        text: qsTr("Settings")
                        color: Theme.onSurfaceColor
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                }
            }
        }
    }

    // Cursor Themes & Size
    SettingsGroup {
        title: qsTr("Cursor theme & size")

        ComboBoxRow {
            id: cursorModeCombo
            symbol: "sparkles"
            heading: qsTr("Cursor mode")
            subtitle: qsTr("Use standard system cursor packs or design a custom vector cursor")
            model: [
                qsTr("System theme cursor"),
                qsTr("Custom designed cursor (RGB / vector)")
            ]
            currentIndex: IconThemes.isCustomCursor ? 1 : 0
            onActivated: index => {
                IconThemes.setIsCustomCursor(index === 1);
            }
        }

        // System Cursor Theme ComboBox (active when in system mode)
        ComboBoxRow {
            id: cursorCombo
            visible: !IconThemes.isCustomCursor
            symbol: "mouse"
            heading: qsTr("System cursor theme")
            subtitle: qsTr("Pointer styling across all Wayland and XWayland windows")
            model: IconThemes.cursorThemes
            currentIndex: {
                let current = IconThemes.currentCursorTheme;
                for (let i = 0; i < IconThemes.cursorThemes.length; i++) {
                    let item = IconThemes.cursorThemes[i];
                    if (item.id === current || item.name === current) {
                        return i;
                    }
                }
                return 0;
            }
            onActivated: index => {
                let item = IconThemes.cursorThemes[index];
                if (item) {
                    IconThemes.setCursorTheme(item.id || item.name);
                }
            }
        }

        // --- Custom Cursor Controls (active when in custom mode) ---

        ComboBoxRow {
            id: shapeCombo
            visible: IconThemes.isCustomCursor
            symbol: "mouse-pointer"
            heading: qsTr("Pointer shape")
            subtitle: qsTr("Select vector geometry style")
            model: [
                qsTr("Modern arrow (Default)"),
                qsTr("Classic sharp pointer"),
                qsTr("Minimalist dot"),
                qsTr("Precision crosshair")
            ]
            currentIndex: {
                switch (IconThemes.cursorShape) {
                    case "classic": return 1;
                    case "dot": return 2;
                    case "crosshair": return 3;
                    default: return 0;
                }
            }
            onActivated: index => {
                const s = ["modern", "classic", "dot", "crosshair"];
                IconThemes.setCursorShape(s[index]);
            }
        }

        // Interactive Fill RGB Color Row
        SettingRow {
            visible: IconThemes.isCustomCursor
            symbol: "palette"
            heading: qsTr("Interactive fill RGB color")
            subtitle: qsTr("Selected color: %1 — Click swatch or badge to open color dialog").arg(String(IconThemes.cursorFillColor || "#FFFFFF").toUpperCase())

            RowLayout {
                spacing: 10
                Layout.rightMargin: 12

                // Clickable Swatch Preview
                Rectangle {
                    width: 34
                    height: 34
                    radius: 17
                    color: IconThemes.cursorFillColor || "#FFFFFF"
                    border.width: 2
                    border.color: Theme.outline
                    scale: fillSwatchArea.containsMouse ? 1.12 : 1.0
                    Behavior on scale { NumberAnimation { duration: 120 } }

                    MouseArea {
                        id: fillSwatchArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: fillColorDialog.open()
                    }
                }

                // HEX Badge / Button
                Rectangle {
                    implicitWidth: fillHexLabel.implicitWidth + 20
                    implicitHeight: 32
                    radius: 6
                    color: fillHexBtnArea.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                    border.width: 1
                    border.color: fillHexBtnArea.containsMouse ? Theme.primary : Theme.outlineVariant

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        GfIcon {
                            name: "edit"
                            size: 14
                            color: Theme.primary
                        }

                        Text {
                            id: fillHexLabel
                            text: String(IconThemes.cursorFillColor || "#FFFFFF").toUpperCase()
                            font.family: "monospace"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.onSurfaceColor
                        }
                    }

                    MouseArea {
                        id: fillHexBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: fillColorDialog.open()
                    }
                }
            }
        }

        // Quick Preset Swatches Bar (Fill)
        Rectangle {
            visible: IconThemes.isCustomCursor
            Layout.fillWidth: true
            implicitHeight: 52
            radius: Theme.radiusCard
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.outlineVariant

            RowLayout {
                anchors.centerIn: parent
                spacing: 10

                Repeater {
                    model: [
                        { name: "Pure White", color: "#FFFFFF" },
                        { name: "Electric Cyan", color: "#38BDF8" },
                        { name: "Mint Fresh", color: "#2DD4BF" },
                        { name: "Sage Olive", color: "#8DA877" },
                        { name: "Lavender", color: "#C084FC" },
                        { name: "Rose Coral", color: "#FB7185" },
                        { name: "Sunset Orange", color: "#FB923C" },
                        { name: "Warm Amber", color: "#F59E0B" },
                        { name: "Electric Lime", color: "#A3E635" },
                        { name: "Jet Black", color: "#000000" }
                    ]

                    delegate: AbstractButton {
                        id: fPreBtn
                        implicitWidth: 32
                        implicitHeight: 32
                        hoverEnabled: true

                        readonly property bool isSelected: String(IconThemes.cursorFillColor || "#FFFFFF").toUpperCase() === String(modelData.color).toUpperCase()

                        background: Rectangle {
                            radius: 16
                            color: modelData.color
                            border.width: isSelected ? 3 : (fPreBtn.hovered ? 2 : 1)
                            border.color: isSelected ? Theme.primary : (fPreBtn.hovered ? Theme.onSurfaceColor : Theme.outlineVariant)
                            scale: fPreBtn.pressed ? 0.92 : (fPreBtn.hovered ? 1.15 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 120 } }
                        }

                        ToolTip.visible: fPreBtn.hovered
                        ToolTip.text: modelData.name

                        onClicked: {
                            IconThemes.setCursorFillColor(modelData.color);
                        }
                    }
                }
            }
        }

        // Interactive Outline RGB Color Row
        SettingRow {
            visible: IconThemes.isCustomCursor
            symbol: "palette"
            heading: qsTr("Interactive outline RGB color")
            subtitle: qsTr("Selected color: %1 — Click swatch or badge to open color dialog").arg(String(IconThemes.cursorOutlineColor || "#000000").toUpperCase())

            RowLayout {
                spacing: 10
                Layout.rightMargin: 12

                // Clickable Swatch Preview
                Rectangle {
                    width: 34
                    height: 34
                    radius: 17
                    color: IconThemes.cursorOutlineColor || "#000000"
                    border.width: 2
                    border.color: Theme.outline
                    scale: outSwatchArea.containsMouse ? 1.12 : 1.0
                    Behavior on scale { NumberAnimation { duration: 120 } }

                    MouseArea {
                        id: outSwatchArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: outlineColorDialog.open()
                    }
                }

                // HEX Badge / Button
                Rectangle {
                    implicitWidth: outHexLabel.implicitWidth + 20
                    implicitHeight: 32
                    radius: 6
                    color: outHexBtnArea.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                    border.width: 1
                    border.color: outHexBtnArea.containsMouse ? Theme.primary : Theme.outlineVariant

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        GfIcon {
                            name: "edit"
                            size: 14
                            color: Theme.primary
                        }

                        Text {
                            id: outHexLabel
                            text: String(IconThemes.cursorOutlineColor || "#000000").toUpperCase()
                            font.family: "monospace"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.onSurfaceColor
                        }
                    }

                    MouseArea {
                        id: outHexBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: outlineColorDialog.open()
                    }
                }
            }
        }

        // Quick Preset Swatches Bar (Outline)
        Rectangle {
            visible: IconThemes.isCustomCursor
            Layout.fillWidth: true
            implicitHeight: 52
            radius: Theme.radiusCard
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.outlineVariant

            RowLayout {
                anchors.centerIn: parent
                spacing: 10

                Repeater {
                    model: [
                        { name: "Jet Black", color: "#000000" },
                        { name: "Pure White", color: "#FFFFFF" },
                        { name: "Deep Navy", color: "#0B1021" },
                        { name: "Slate Dark", color: "#1E1E2E" },
                        { name: "Tokyo Night", color: "#1A1B26" },
                        { name: "Gruvbox Dark", color: "#282828" },
                        { name: "Crimson Edge", color: "#881337" },
                        { name: "Royal Indigo", color: "#312E81" },
                        { name: "Emerald Dark", color: "#064E3B" },
                        { name: "Gold Outline", color: "#78350F" }
                    ]

                    delegate: AbstractButton {
                        id: oPreBtn
                        implicitWidth: 32
                        implicitHeight: 32
                        hoverEnabled: true

                        readonly property bool isSelected: String(IconThemes.cursorOutlineColor || "#000000").toUpperCase() === String(modelData.color).toUpperCase()

                        background: Rectangle {
                            radius: 16
                            color: modelData.color
                            border.width: isSelected ? 3 : (oPreBtn.hovered ? 2 : 1)
                            border.color: isSelected ? Theme.primary : (oPreBtn.hovered ? Theme.onSurfaceColor : Theme.outlineVariant)
                            scale: oPreBtn.pressed ? 0.92 : (oPreBtn.hovered ? 1.15 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 120 } }
                        }

                        ToolTip.visible: oPreBtn.hovered
                        ToolTip.text: modelData.name

                        onClicked: {
                            IconThemes.setCursorOutlineColor(modelData.color);
                        }
                    }
                }
            }
        }

        // Size Slider (common for both modes)
        SliderRow {
            id: cursorSizeSlider
            symbol: "sliders"
            heading: qsTr("Cursor size")
            subtitle: qsTr("Pointer pixel scale (16px to 48px)")
            from: 16
            to: 48
            stepSize: 8
            value: IconThemes.cursorSize
            suffix: " px"
            onMoved: {
                IconThemes.setCursorSize(Math.round(value));
            }
        }

        // Live Pointer Hover Test Area & Preview
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 84
            radius: Theme.radiusCard
            color: hoverArea.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainer
            border.width: 1
            border.color: hoverArea.containsMouse ? Theme.primary : Theme.outlineVariant

            Behavior on color { ColorAnimation { duration: Theme.durShort } }
            Behavior on border.color { ColorAnimation { duration: Theme.durShort } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                spacing: 18

                // Cursor Visual Preview Image
                Rectangle {
                    width: 52
                    height: 52
                    radius: Theme.radiusCard - 2
                    color: Theme.surfaceContainerHigh
                    border.width: 1
                    border.color: Theme.outlineVariant

                    Image {
                        id: cursorImg
                        anchors.centerIn: parent
                        width: Math.min(40, Math.max(20, IconThemes.cursorSize))
                        height: width
                        sourceSize: Qt.size(width, height)
                        fillMode: Image.PreserveAspectFit
                        asynchronous: false
                        source: IconThemes.cursorPreviewPath(IconThemes.currentCursorTheme, IconThemes.cursorSize)

                        GfIcon {
                            anchors.centerIn: parent
                            name: "mouse"
                            size: 24
                            color: Theme.primary
                            visible: cursorImg.status !== Image.Ready
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    RowLayout {
                        spacing: 8
                        Text {
                            text: IconThemes.isCustomCursor
                                  ? qsTr("Quasar-Custom (%1)").arg(IconThemes.cursorShape)
                                  : IconThemes.currentCursorTheme
                            color: Theme.onSurfaceColor
                            font.pixelSize: Theme.fsBody
                            font.weight: Font.DemiBold
                        }

                        Rectangle {
                            implicitWidth: sizeTag.implicitWidth + 10
                            implicitHeight: 18
                            radius: 9
                            color: Theme.primaryContainer

                            Text {
                                id: sizeTag
                                anchors.centerIn: parent
                                text: IconThemes.cursorSize + " px"
                                color: Theme.onPrimaryColor
                                font.pixelSize: 10
                                font.weight: Font.Bold
                            }
                        }
                    }

                    Text {
                        text: hoverArea.containsMouse ? qsTr("Pointer active over test target") : qsTr("Hover here to test pointer appearance")
                        color: hoverArea.containsMouse ? Theme.primary : Theme.onSurfaceVariantColor
                        font.pixelSize: Theme.fsCaption
                    }
                }

                // Interactive indicator badge
                Rectangle {
                    implicitWidth: 32
                    implicitHeight: 32
                    radius: 16
                    color: hoverArea.containsMouse ? Theme.primary : Theme.surfaceContainerHigh

                    GfIcon {
                        anchors.centerIn: parent
                        name: hoverArea.containsMouse ? "check" : "mouse"
                        size: 16
                        color: hoverArea.containsMouse ? Theme.onPrimaryColor : Theme.onSurfaceVariantColor
                    }
                }
            }

            MouseArea {
                id: hoverArea
                anchors.fill: parent
                hoverEnabled: true
            }
        }
    }

    // Color Pickers (RGB Dialogs)
    ColorDialog {
        id: fillColorDialog
        title: qsTr("Choose Cursor Fill Color (RGB / HEX)")
        selectedColor: IconThemes.cursorFillColor || "#FFFFFF"
        onAccepted: {
            IconThemes.setCursorFillColor(selectedColor.toString());
        }
    }

    ColorDialog {
        id: outlineColorDialog
        title: qsTr("Choose Cursor Outline Color (RGB / HEX)")
        selectedColor: IconThemes.cursorOutlineColor || "#000000"
        onAccepted: {
            IconThemes.setCursorOutlineColor(selectedColor.toString());
        }
    }

    function syncCursorCombo() {
        cursorModeCombo.currentIndex = IconThemes.isCustomCursor ? 1 : 0;
        let current = IconThemes.isCustomCursor ? IconThemes.presetCursorTheme : IconThemes.currentCursorTheme;
        let list = IconThemes.cursorThemes;
        if (!list) return;
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === current || list[i].name === current) {
                cursorCombo.currentIndex = i;
                return;
            }
        }
    }

    function syncShapeCombo() {
        switch (IconThemes.cursorShape) {
            case "classic": shapeCombo.currentIndex = 1; break;
            case "dot": shapeCombo.currentIndex = 2; break;
            case "crosshair": shapeCombo.currentIndex = 3; break;
            default: shapeCombo.currentIndex = 0; break;
        }
    }

    function syncIconCombo() {
        let current = IconThemes.currentIconTheme;
        let list = IconThemes.iconThemes;
        if (!list) return;
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === current || list[i].name === current) {
                iconCombo.currentIndex = i;
                return;
            }
        }
    }

    Connections {
        target: IconThemes
        function onThemesScanned() {
            syncCursorCombo();
            syncIconCombo();
            syncShapeCombo();
        }
        function onCursorThemeChanged() {
            syncCursorCombo();
            syncShapeCombo();
        }
        function onIconThemeChanged() {
            syncIconCombo();
        }
        function onPresetCursorThemeChanged() {
            syncCursorCombo();
        }
        function onCustomCursorChanged() {
            syncShapeCombo();
        }
    }

    Component.onCompleted: {
        syncCursorCombo();
        syncIconCombo();
        syncShapeCombo();
    }
}


