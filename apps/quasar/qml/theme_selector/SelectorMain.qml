import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import Quasar 1.0

// Full-screen transparent overlay.
// Left side: embedded live Quasar preview.
// Right side: refined desktop theme studio panel.
Window {
    id: window
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint

    property string searchFilter: ""
    property string categoryFilter: "All"
    property string activePresetName: ""
    property bool initialized: false

    Shortcut {
        sequence: "Escape"
        onActivated: window.close()
    }

    // Subtle dark backdrop with smooth click-away dismiss
    Rectangle {
        anchors.fill: parent
        color: "#99000000"
        MouseArea {
            anchors.fill: parent
            onClicked: window.close()
        }
    }

    // ====================================================
    // RIGHT SIDE: Theme Selector Panel (Refined Studio Card)
    // ====================================================
    Rectangle {
        id: selectorPanel
        anchors.right: parent.right
        anchors.rightMargin: 36
        anchors.top: parent.top
        anchors.topMargin: 36
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 36
        width: 620
        color: "#0f141c"
        border.color: "#1f293d"
        border.width: 1
        radius: 14

        // Prevent accidental dismiss clicks
        MouseArea {
            anchors.fill: parent
            onClicked: {}
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // =========================================================
            // 1. HEADER: Integrated Search, Result Counter & Close
            // =========================================================
            Rectangle {
                Layout.fillWidth: true
                height: 44
                color: "#161d28"
                radius: 10
                border.color: searchInput.activeFocus ? "#3b82f6" : "#232e42"
                border.width: 1
                Behavior on border.color { ColorAnimation { duration: 150 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 10
                    spacing: 10

                    // Search Icon
                    Text {
                        text: ""
                        color: searchInput.activeFocus ? "#60a5fa" : "#64748b"
                        font.family: "Iosevka Nerd Font, monospace"
                        font.pixelSize: 15
                    }

                    TextField {
                        id: searchInput
                        placeholderText: "Search themes or authors..."
                        placeholderTextColor: "#475569"
                        color: "#f1f5f9"
                        font.family: "IBM Plex Sans, Inter, sans-serif"
                        font.pixelSize: 13
                        background: Item {}
                        Layout.fillWidth: true
                        focus: true

                        onTextChanged: {
                            window.searchFilter = text.toLowerCase().trim()
                            rebuildModel()
                        }
                        Keys.onDownPressed: themeList.forceActiveFocus()
                    }

                    // Count Badge
                    Rectangle {
                        implicitWidth: countText.implicitWidth + 12
                        height: 22
                        radius: 6
                        color: "#0f172a"
                        border.color: "#334155"
                        border.width: 1

                        Text {
                            id: countText
                            anchors.centerIn: parent
                            text: `${presetsModel.count} of ${presetsModel.totalCount}`
                            color: "#94a3b8"
                            font.family: "Iosevka Nerd Font, monospace"
                            font.pixelSize: 11
                        }
                    }

                    // Minimal Close Button
                    Rectangle {
                        width: 26; height: 26; radius: 6
                        color: closeMouse.containsMouse ? "#ef4444" : "#1e293b"
                        border.color: closeMouse.containsMouse ? "#ef4444" : "#334155"
                        border.width: 1
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            color: closeMouse.containsMouse ? "#ffffff" : "#94a3b8"
                            font.pixelSize: 12
                            font.bold: true
                        }
                        MouseArea {
                            id: closeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: window.close()
                        }
                    }
                }
            }

            // =========================================================
            // 2. SEGMENTED FILTER BAR & LAYOUT SWITCHER
            // =========================================================
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                // Category Filter Segmented Control
                Rectangle {
                    Layout.fillWidth: true
                    height: 36
                    color: "#141b24"
                    radius: 8
                    border.color: "#1f2a3a"
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 2

                        Repeater {
                            model: ["All", "Dark", "Light", "Neon", "Retro"]
                            delegate: Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 6
                                readonly property bool isActive: window.categoryFilter === modelData
                                color: isActive ? "#2563eb" : (catMA.containsMouse ? "#1e293b" : "transparent")
                                Behavior on color { ColorAnimation { duration: 120 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData
                                    color: parent.isActive ? "#ffffff" : (catMA.containsMouse ? "#f8fafc" : "#94a3b8")
                                    font.family: "IBM Plex Sans, Inter, sans-serif"
                                    font.pixelSize: 12
                                    font.weight: parent.isActive ? Font.DemiBold : Font.Normal
                                }
                                MouseArea {
                                    id: catMA
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        window.categoryFilter = modelData
                                        rebuildModel()
                                    }
                                }
                            }
                        }
                    }
                }

                // Layout Mode Segmented Control
                Rectangle {
                    implicitWidth: 160
                    height: 36
                    color: "#141b24"
                    radius: 8
                    border.color: "#1f2a3a"
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 2

                        Repeater {
                            model: [
                                { key: "list", icon: "", label: "List" },
                                { key: "grid", icon: "", label: "Grid" },
                                { key: "compact", icon: "", label: "Dense" }
                            ]
                            delegate: Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 6
                                readonly property bool isActive: ThemeManager.layoutMode === modelData.key
                                color: isActive ? "#334155" : (modeMA.containsMouse ? "#1e293b" : "transparent")
                                border.color: isActive ? "#475569" : "transparent"
                                border.width: isActive ? 1 : 0
                                Behavior on color { ColorAnimation { duration: 120 } }

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text {
                                        text: modelData.icon
                                        color: parent.parent.isActive ? "#60a5fa" : "#64748b"
                                        font.family: "Iosevka Nerd Font, monospace"
                                        font.pixelSize: 11
                                    }
                                    Text {
                                        text: modelData.label
                                        color: parent.parent.isActive ? "#f8fafc" : "#94a3b8"
                                        font.family: "IBM Plex Sans, Inter, sans-serif"
                                        font.pixelSize: 11
                                        font.weight: parent.parent.isActive ? Font.DemiBold : Font.Normal
                                    }
                                }

                                MouseArea {
                                    id: modeMA
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ThemeManager.layoutMode = modelData.key
                                }
                            }
                        }
                    }
                }
            }

            // =========================================================
            // 3. THEME LIST VIEW (Clean Cards & Color Palette Indicators)
            // =========================================================
            // Seventy-odd presets in one column is three thousand pixels of
            // scrolling. Two columns of shorter rows shows roughly three times
            // as many at once, and arrow keys still walk the grid.
            GridView {
                id: themeList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                readonly property int columns: width >= 520 ? 2 : 1
                cellWidth: Math.floor((width - (ScrollBar.vertical.visible ? 8 : 0)) / columns)
                cellHeight: 30

                ScrollBar.vertical: ScrollBar {
                    active: true
                    policy: ScrollBar.AsNeeded
                    contentItem: Rectangle {
                        implicitWidth: 5
                        radius: 2.5
                        color: parent.pressed ? "#475569" : "#334155"
                    }
                }

                ListModel {
                    id: presetsModel
                    property int totalCount: 0
                }

                model: presetsModel

                delegate: Rectangle {
                    id: rowItem
                    width: themeList.cellWidth - 3
                    height: themeList.cellHeight - 3
                    radius: 6

                    readonly property bool isSelected: themeList.currentIndex === index
                    readonly property bool isCurrentTheme: window.activePresetName === name

                    color: {
                        if (isSelected) return "#1e293b";
                        if (isCurrentTheme) return "#162030";
                        if (delMA.containsMouse) return "#141c26";
                        return "transparent";
                    }
                    border.color: {
                        if (isSelected) return "#3b82f6";
                        if (isCurrentTheme) return "#2563eb";
                        if (delMA.containsMouse) return "#1f2a3a";
                        return "transparent";
                    }
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 100 } }
                    Behavior on border.color { ColorAnimation { duration: 100 } }

                    MouseArea {
                        id: delMA
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            if (window.initialized && themeList.currentIndex !== index) {
                                themeList.currentIndex = index
                            }
                        }
                        onClicked: {
                            themeList.currentIndex = index
                            applyTheme(name)
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 9
                        anchors.rightMargin: 6
                        spacing: 7

                        // Mini Palette Swatch Dot (accent color preview)
                        Rectangle {
                            width: 10
                            height: 10
                            radius: 5
                            color: accentCol.length > 0 ? accentCol : "#3b82f6"
                            border.color: "#0f172a"
                            border.width: 1.5
                        }

                        // Theme Name + Author Subtitle
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: name
                                color: rowItem.isSelected ? "#ffffff" : (rowItem.isCurrentTheme ? "#60a5fa" : "#e2e8f0")
                                font.family: "IBM Plex Sans, Inter, sans-serif"
                                font.pixelSize: 12
                                ToolTip.visible: delMA.containsMouse && ToolTip.text !== ""
                                ToolTip.delay: 600
                                ToolTip.text: "by " + author
                                font.weight: (rowItem.isSelected || rowItem.isCurrentTheme) ? Font.DemiBold : Font.Normal
                                elide: Text.ElideRight
                            }

                            // Active Status Indicator Pill
                            Rectangle {
                                visible: rowItem.isCurrentTheme
                                implicitWidth: activeText.implicitWidth + 8
                                height: 14
                                radius: 4
                                color: "#1d3a68"
                                border.color: "#2563eb"
                                border.width: 1

                                Text {
                                    id: activeText
                                    anchors.centerIn: parent
                                    text: "ACTIVE"
                                    color: "#93c5fd"
                                    font.family: "Iosevka Nerd Font, monospace"
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }

                            // The author is the same on every bundled preset,
                            // so it is a tooltip rather than a column of
                            // identical text.
                            Item { Layout.fillWidth: true }
                        }

                        // Category Capsule Badge
                        Rectangle {
                            visible: themeList.columns === 1
                            implicitWidth: catLabel.implicitWidth + 10
                            height: 16
                            radius: 4
                            color: "#18202d"
                            border.color: "#273449"
                            border.width: 1

                            Text {
                                id: catLabel
                                anchors.centerIn: parent
                                text: category
                                color: "#94a3b8"
                                font.family: "IBM Plex Sans, Inter, sans-serif"
                                font.pixelSize: 10
                            }
                        }

                        // Star Favorite Button
                        Rectangle {
                            width: 20
                            height: 20
                            radius: 4
                            color: starMA.containsMouse ? "#263347" : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: isFavorite ? "" : ""
                                color: isFavorite ? "#fbbf24" : (starMA.containsMouse ? "#fcd34d" : "#475569")
                                font.family: "Iosevka Nerd Font, monospace"
                                font.pixelSize: 13
                            }

                            MouseArea {
                                id: starMA
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ThemeManager.toggleFavorite(name)
                                    refreshFavoritesUi()
                                }
                            }
                        }
                    }
                }

                onCurrentItemChanged: {
                    if (window.initialized && currentIndex >= 0) {
                        var item = presetsModel.get(currentIndex)
                        if (item) previewTheme(item.name)
                    }
                }

                Keys.onReturnPressed: {
                    if (currentIndex >= 0) {
                        var item = presetsModel.get(currentIndex)
                        if (item) applyTheme(item.name)
                    }
                }

                Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_F && currentIndex >= 0) {
                        var item = presetsModel.get(currentIndex)
                        if (item) {
                            ThemeManager.toggleFavorite(item.name)
                            refreshFavoritesUi()
                        }
                        event.accepted = true
                    }
                }
            }

            // =========================================================
            // 4. FOOTER: Status Bar & Pro Shortcuts Hint
            // =========================================================
            Rectangle {
                Layout.fillWidth: true
                height: 38
                color: "#131922"
                radius: 8
                border.color: "#1f2a3a"
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 12

                    RowLayout {
                        spacing: 4
                        Text { text: ""; color: "#3b82f6"; font.family: "Iosevka Nerd Font, monospace"; font.pixelSize: 13 }
                        Text { text: "Preview:"; color: "#64748b"; font.pixelSize: 11; font.family: "IBM Plex Sans, sans-serif" }
                        Text {
                            text: window.activePresetName === "" ? "Custom" : window.activePresetName
                            color: "#93c5fd"
                            font.bold: true
                            font.pixelSize: 11
                            font.family: "IBM Plex Sans, sans-serif"
                        }
                    }

                    Item { Layout.fillWidth: true }

                    RowLayout {
                        spacing: 12

                        RowLayout {
                            spacing: 4
                            Rectangle { width: 16; height: 16; radius: 3; color: "#1e293b"; Text { anchors.centerIn: parent; text: "↵"; color: "#94a3b8"; font.pixelSize: 10 } }
                            Text { text: "Apply"; color: "#64748b"; font.pixelSize: 11 }
                        }

                        RowLayout {
                            spacing: 4
                            Rectangle { width: 16; height: 16; radius: 3; color: "#1e293b"; Text { anchors.centerIn: parent; text: "F"; color: "#94a3b8"; font.pixelSize: 10; font.bold: true } }
                            Text { text: "Favorite"; color: "#64748b"; font.pixelSize: 11 }
                        }

                        RowLayout {
                            spacing: 4
                            Rectangle { width: 24; height: 16; radius: 3; color: "#1e293b"; Text { anchors.centerIn: parent; text: "ESC"; color: "#94a3b8"; font.pixelSize: 9; font.bold: true } }
                            Text { text: "Close"; color: "#64748b"; font.pixelSize: 11 }
                        }
                    }
                }
            }
        }
    }

    // ====================================================
    // LEFT SIDE: Embedded Live Quasar Preview
    // ====================================================
    Item {
        id: previewArea
        anchors.left: parent.left
        anchors.leftMargin: 36
        anchors.top: parent.top
        anchors.topMargin: 36
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 36
        anchors.right: selectorPanel.left
        anchors.rightMargin: 24

        // Preview box: renders Quasar launcher mock using current ThemeManager values
        Rectangle {
            id: previewBox
            anchors.centerIn: parent
            width: Math.min(ThemeManager.windowWidth, parent.width - 40)
            height: Math.min(ThemeManager.windowHeight, parent.height - 80)
            radius: ThemeManager.borderRadius
            color: Qt.alpha(ThemeManager.backgroundColor, Math.max(ThemeManager.bgOpacity, 0.92))
            border.color: ThemeManager.borderColor
            border.width: Math.max(ThemeManager.borderWidth, 1)

            Behavior on color { ColorAnimation { duration: 180 } }
            Behavior on border.color { ColorAnimation { duration: 180 } }

            Column {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                // Mock search bar
                Rectangle {
                    width: parent.width
                    height: 42
                    radius: Math.max(ThemeManager.borderRadius - 2, 4)
                    color: Qt.alpha(ThemeManager.cardColor, ThemeManager.cardOpacity)
                    border.color: ThemeManager.accentColor
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: 180 } }
                    Behavior on border.color { ColorAnimation { duration: 180 } }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        spacing: 6

                        Text {
                            text: "Search apps..."
                            color: Qt.alpha(ThemeManager.textColor, 0.5)
                            font.pixelSize: ThemeManager.fontSize
                            font.family: ThemeManager.fontFamily
                            Behavior on color { ColorAnimation { duration: 180 } }
                        }

                        Rectangle {
                            width: 2
                            height: ThemeManager.fontSize + 2
                            color: ThemeManager.accentColor
                            anchors.verticalCenter: parent.verticalCenter
                            Behavior on color { ColorAnimation { duration: 180 } }
                            SequentialAnimation on opacity {
                                loops: Animation.Infinite
                                NumberAnimation { to: 0; duration: 530 }
                                NumberAnimation { to: 1; duration: 530 }
                            }
                        }
                    }
                }

                // Mock app list
                Column {
                    width: parent.width
                    spacing: 2
                    clip: true

                    Repeater {
                        model: [
                            { appName: "Firefox", appDesc: "Web Browser", appIcon: "web-browser" },
                            { appName: "Terminal", appDesc: "System Terminal", appIcon: "utilities-terminal" },
                            { appName: "Files", appDesc: "File Manager", appIcon: "system-file-manager" },
                            { appName: "Settings", appDesc: "System Settings", appIcon: "preferences-system" },
                            { appName: "Code Editor", appDesc: "Text Editor", appIcon: "text-editor" },
                            { appName: "Music", appDesc: "Audio Player", appIcon: "multimedia-audio-player" },
                            { appName: "Calculator", appDesc: "Accessories", appIcon: "accessories-calculator" }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            width: parent.width
                            height: ThemeManager.iconSize + 14
                            radius: Math.max(ThemeManager.borderRadius - 4, 2)
                            color: index === 0
                                ? Qt.alpha(ThemeManager.accentColor, 0.15)
                                : "transparent"
                            Behavior on color { ColorAnimation { duration: 180 } }

                            Row {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                // Icon
                                Rectangle {
                                    visible: ThemeManager.showIcons
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: ThemeManager.iconSize
                                    height: ThemeManager.iconSize
                                    radius: 4
                                    color: index === 0
                                        ? Qt.alpha(ThemeManager.accentColor, 0.25)
                                        : Qt.alpha(ThemeManager.cardColor, 0.4)
                                    Behavior on color { ColorAnimation { duration: 180 } }

                                    Image {
                                        anchors.centerIn: parent
                                        width: parent.width - 6
                                        height: parent.height - 6
                                        source: "image://icon/" + modelData.appIcon
                                        sourceSize: Qt.size(width, height)
                                        smooth: true
                                    }
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1

                                    Text {
                                        text: modelData.appName
                                        color: index === 0 ? ThemeManager.accentColor : ThemeManager.textColor
                                        font.pixelSize: ThemeManager.fontSize
                                        font.family: ThemeManager.fontFamily
                                        font.bold: index === 0
                                        Behavior on color { ColorAnimation { duration: 180 } }
                                    }

                                    Text {
                                        text: modelData.appDesc
                                        color: ThemeManager.secondaryTextColor
                                        font.pixelSize: Math.max(ThemeManager.fontSize - 3, 10)
                                        font.family: ThemeManager.fontFamily
                                        Behavior on color { ColorAnimation { duration: 180 } }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ==========================================
    // Logic helpers
    // ==========================================
    function previewTheme(name) {
        window.activePresetName = name
        ThemeManager.loadPreset(name)
    }

    function applyTheme(name) {
        window.activePresetName = name
        ThemeManager.loadPreset(name)
        ThemeManager.saveTheme()
    }

    function rebuildModel() {
        if (typeof ThemeManager === "undefined" || typeof ThemeManager.getAvailablePresets !== "function")
            return
        var presets = ThemeManager.getAvailablePresets()
        if (!presets)
            return
        var favs = (typeof ThemeManager.favoritePresets !== "undefined") ? ThemeManager.favoritePresets : []

        presetsModel.totalCount = presets.length
        var matching = []
        for (var i = 0; i < presets.length; i++) {
            var pName = presets[i]
            var cat = ThemeManager.getPresetCategory(pName)
            if (window.categoryFilter !== "All" && cat !== window.categoryFilter)
                continue
            if (window.searchFilter !== "") {
                var details = ThemeManager.getPresetDetails(pName)
                var author = (details && details.author) ? details.author : "Quasar"
                if (!pName.toLowerCase().includes(window.searchFilter) &&
                    !author.toLowerCase().includes(window.searchFilter))
                    continue
            }
            matching.push(pName)
        }

        matching.sort(function(a, b) {
            var fa = favs.indexOf(a) !== -1
            var fb = favs.indexOf(b) !== -1
            if (fa !== fb) return fa ? -1 : 1
            return a.localeCompare(b)
        })

        presetsModel.clear()
        var restoreIdx = 0
        for (var j = 0; j < matching.length; j++) {
            var nm = matching[j]
            var auth = "Quasar"
            var det = ThemeManager.getPresetDetails(nm)
            var accent = "#3b82f6"
            if (det) {
                if (det.author) auth = det.author
                if (det.accentColor) accent = det.accentColor
            }
            presetsModel.append({
                name: nm,
                author: auth,
                category: ThemeManager.getPresetCategory(nm),
                accentCol: accent,
                isFavorite: favs.indexOf(nm) !== -1
            })
            if (nm === window.activePresetName) restoreIdx = j
        }
        themeList.currentIndex = restoreIdx
    }

    Component.onCompleted: {
        if (typeof ThemeManager !== "undefined" && typeof ThemeManager.currentPresetName === "string") {
            window.activePresetName = ThemeManager.currentPresetName
        }
        rebuildModel()
        window.initialized = true
    }

    function refreshFavoritesUi() {
        var savedName = ""
        if (themeList.currentIndex >= 0) {
            var it = presetsModel.get(themeList.currentIndex)
            if (it) savedName = it.name
        }
        rebuildModel()
        for (var i = 0; i < presetsModel.count; i++) {
            if (presetsModel.get(i).name === savedName) {
                themeList.currentIndex = i
                break
            }
        }
    }

    Connections {
        target: typeof ThemeManager !== "undefined" ? ThemeManager : null
        function onFavoritesChanged() {
            refreshFavoritesUi()
        }
    }
}
