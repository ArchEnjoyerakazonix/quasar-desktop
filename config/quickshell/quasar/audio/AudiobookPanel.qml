pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"
import "../widgets"

Scope {
    id: root

    readonly property bool isOpen: AudiobookService.panelOpen
    readonly property string jetbrainsFont: "JetBrainsMono Nerd Font, JetBrains Mono, monospace"
    property bool batchSuccess: false
    property real lastNonZeroVolume: 1.0

    readonly property bool barIsBottom: AppearanceService.barPosition === "bottom"
    readonly property bool barIsVertical: AppearanceService.barPosition === "left"
                                       || AppearanceService.barPosition === "right"
    readonly property int barFace: Math.max(24, AppearanceService.barCustomHeight)

    readonly property int weldFillet: 16
    readonly property int weldOverlap: Math.ceil(GlobalService.barSurfaceBorder) + 2
    readonly property bool welded: GlobalService.barSurfaceVisible
                                   && !root.barIsVertical
                                   && !AppearanceService.isLiquidGlass
    readonly property color weldColour: Qt.rgba(GlobalService.barSurfaceColour.r,
                                                GlobalService.barSurfaceColour.g,
                                                GlobalService.barSurfaceColour.b,
                                                GlobalService.barSurfaceOpacity)

    function close(): void {
        AudiobookService.panelOpen = false;
    }

    Connections {
        target: MenuBarService
        function onActiveKeyChanged() {
            if (MenuBarService.activeKey !== "")
                AudiobookService.panelOpen = false;
        }
    }

    Connections {
        target: GlobalService
        function onQuickPanelOpenChanged() {
            if (GlobalService.quickPanelOpen)
                AudiobookService.panelOpen = false;
        }
        function onOverviewOpenChanged() {
            if (GlobalService.overviewOpen)
                AudiobookService.panelOpen = false;
        }
    }

    PanelWindow {
        id: win

        visible: AppearanceService.ready && root.isOpen
        color: "transparent"

        WlrLayershell.namespace: "quickshell:audiobook"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.isOpen ? WlrKeyboardFocus.OnDemand
                                                 : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0

        anchors { top: true; bottom: true; left: true; right: true }

        mask: Region { item: card }

        // Click outside dismiss
        HyprlandFocusGrab {
            id: focusGrab
            active: root.isOpen
            windows: [win]
            onCleared: {
                if (typeof ScreenshotManager !== "undefined" && ScreenshotManager.isBusyOrRecent) return;
                if (root.isOpen) root.close();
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
                if (root.isOpen) {
                    focusGrab.active = true;
                }
            }
        }

        function rearmFocusGrab() {
            if (!root.isOpen) return;
            focusGrab.active = false;
            grabRearmTimer.restart();
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }

        readonly property real weldAcross: root.barIsBottom
            ? card.y + card.height - root.weldFillet - root.weldOverlap
            : card.y + root.weldOverlap

        InvertedCorner {
            visible: root.welded && card.height > 0
            x: card.x - root.weldFillet
            y: win.weldAcross
            size: root.weldFillet
            corner: root.barIsBottom ? InvertedCorner.Corner.BottomRight
                                     : InvertedCorner.Corner.TopRight
            color: root.weldColour
            opacity: card.opacity
        }

        InvertedCorner {
            visible: root.welded && card.height > 0
            x: card.x + card.width
            y: win.weldAcross
            size: root.weldFillet
            corner: root.barIsBottom ? InvertedCorner.Corner.BottomLeft
                                     : InvertedCorner.Corner.TopLeft
            color: root.weldColour
            opacity: card.opacity
        }

        // Outline
        Rectangle {
            id: cardOutline

            readonly property real w: BarSurface.borderWidth
            readonly property bool weldTop: root.welded && !root.barIsBottom
            readonly property bool weldBottom: root.welded && root.barIsBottom

            visible: card.height > 0 && cardOutline.w > 0
            z: card.z - 1
            x: card.x - cardOutline.w
            y: card.y - (cardOutline.weldTop ? 0 : cardOutline.w)
            width: card.width + cardOutline.w * 2
            height: card.height + cardOutline.w
                    * ((cardOutline.weldTop || cardOutline.weldBottom) ? 1 : 2)

            color: BarSurface.borderColour
            opacity: card.opacity

            radius: card.radius + cardOutline.w
            topLeftRadius:     cardOutline.weldTop    ? 0 : cardOutline.radius
            topRightRadius:    cardOutline.weldTop    ? 0 : cardOutline.radius
            bottomLeftRadius:  cardOutline.weldBottom ? 0 : cardOutline.radius
            bottomRightRadius: cardOutline.weldBottom ? 0 : cardOutline.radius
        }

        // Main Card
        Rectangle {
            id: card

            width: 420
            readonly property real fullHeight: Math.min(parent.height - root.barFace - 28, 570)
            height: root.welded ? (root.isOpen ? card.fullHeight : 0) : card.fullHeight
            clip: true

            Behavior on height {
                enabled: root.welded
                NumberAnimation {
                    duration: AppearanceService.anim.emphasized
                    easing.type: Easing.Bezier
                    easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                }
            }

            x: AudiobookService.anchorX >= 0
                ? Math.max(14, Math.min(AudiobookService.anchorX - (root.welded ? root.weldFillet : 10),
                                        parent.width - width - 14))
                : parent.width - width - 14

            y: {
                if (root.barIsVertical)
                    return 14;
                const near = root.welded ? (root.barFace - root.weldOverlap)
                                         : (root.barFace + 10);
                return root.barIsBottom ? (parent.height - height - near) : near;
            }

            radius: BarSurface.radiusOr(16)
            topLeftRadius:     (root.welded && !root.barIsBottom) ? 0 : card.radius
            topRightRadius:    (root.welded && !root.barIsBottom) ? 0 : card.radius
            bottomLeftRadius:  (root.welded && root.barIsBottom)  ? 0 : card.radius
            bottomRightRadius: (root.welded && root.barIsBottom)  ? 0 : card.radius

            LiquidGlassOverlay {
                topLeftRadius: card.topLeftRadius
                topRightRadius: card.topRightRadius
                bottomLeftRadius: card.bottomLeftRadius
                bottomRightRadius: card.bottomRightRadius
                sheenOpacity: 0.14
                showBorder: false
            }

            color: BarSurface.material
            border.width: 0

            opacity: root.isOpen ? 1 : 0
            scale: root.welded ? 1 : (root.isOpen ? 1 : 0.97)
            transformOrigin: root.barIsBottom ? Item.Bottom : Item.Top
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            DotGridTexture {
                anchors.fill: parent
                dotSpacing: 16
                dotOpacity: AppearanceService.dotOpacityCard
            }

            // Stop click-through on card
            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            // ── Card Content ──────────────────────────────────────────────
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                // 1. Directory Bar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    MaterialSymbol {
                        text: "folder_open"
                        iconSize: 15
                        color: AppearanceService.colPrimary
                    }

                    Text {
                        id: dirText
                        Layout.fillWidth: true
                        text: AudiobookService.directory.replace(Quickshell.env("HOME"), "~")
                        font.family: root.jetbrainsFont
                        font.pixelSize: 11
                        color: AppearanceService.colOnSurfaceVariant
                        elide: Text.ElideMiddle
                    }

                    Rectangle {
                        implicitWidth: browseLabel.implicitWidth + 14
                        implicitHeight: 24
                        radius: 6
                        color: browseArea.containsMouse ? AppearanceService.colHover : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)
                        border.width: 1
                        border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.3)

                        Text {
                            id: browseLabel
                            anchors.centerIn: parent
                            text: LocaleService.t("audiobook.browse", "Browse...")
                            font.family: root.jetbrainsFont
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: AppearanceService.colOnSurface
                        }

                        MouseArea {
                            id: browseArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const script = "DIR=$(zenity --file-selection --directory --title='" + LocaleService.t("audiobook.folder_title", "Audiobook Folder") + "' 2>/dev/null || kdialog --getexistingdirectory ~ 2>/dev/null); if [ -n \"$DIR\" ]; then python3 " + Quickshell.env("HOME") + "/Projects/bookd/cli.py set-dir \"$DIR\"; fi";
                                Quickshell.execDetached(["bash", "-c", script]);
                            }
                        }
                    }
                }

                // 2. Search Field
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: 6
                    color: Qt.alpha(AppearanceService.colBackground, 0.45)
                    border.width: 1
                    border.color: searchInput.activeFocus ? Qt.alpha(AppearanceService.colPrimary, 0.5) : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 6

                        MaterialSymbol {
                            text: "search"
                            iconSize: 14
                            color: searchInput.activeFocus ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: root.jetbrainsFont
                            font.pixelSize: 12
                            color: AppearanceService.colOnSurface
                            selectionColor: Qt.alpha(AppearanceService.colPrimary, 0.4)
                            clip: true

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: searchInput.text.length === 0 && !searchInput.activeFocus
                                text: LocaleService.t("audiobook.search", "Search chapters...")
                                font.family: root.jetbrainsFont
                                font.pixelSize: 12
                                color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.6)
                            }

                            onTextChanged: {
                                searchDebounce.restart();
                            }

                            Keys.onEscapePressed: {
                                if (searchInput.text.length > 0)
                                    searchInput.text = "";
                                else
                                    root.close();
                            }
                        }

                        // Clear search button
                        Text {
                            visible: searchInput.text.length > 0
                            text: "✕"
                            font.family: root.jetbrainsFont
                            font.pixelSize: 11
                            color: clearArea.containsMouse ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant

                            MouseArea {
                                id: clearArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: searchInput.text = ""
                            }
                        }
                    }
                }

                Timer {
                    id: searchDebounce
                    interval: 250
                    repeat: false
                    onTriggered: {
                        AudiobookService.searchQuery = searchInput.text;
                        AudiobookService.refreshCatalog();
                    }
                }

                // 3. Filter Chips & Speed Row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    // Filter Chips
                    RowLayout {
                        spacing: 4

                        Repeater {
                            model: [
                                { key: "all", label: LocaleService.t("audiobook.tab.all", "All") },
                                { key: "unread", label: LocaleService.t("audiobook.tab.unread", "Unheard") },
                                { key: "bookmarks", label: LocaleService.t("audiobook.tab.bookmarks", "Bookmarks") }
                            ]

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: AudiobookService.filterType === modelData.key

                                implicitWidth: chipText.implicitWidth + 16
                                implicitHeight: 26
                                radius: 6
                                color: active ? Qt.alpha(AppearanceService.colPrimary, 0.16)
                                              : (chipMouse.containsMouse ? Qt.alpha(AppearanceService.colOutlineVariant, 0.2) : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.35))
                                border.width: 1
                                border.color: active ? Qt.alpha(AppearanceService.colPrimary, 0.5) : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                                Text {
                                    id: chipText
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font.family: root.jetbrainsFont
                                    font.pixelSize: 11
                                    font.weight: active ? Font.DemiBold : Font.Normal
                                    color: active ? AppearanceService.colPrimary : AppearanceService.colOnSurface
                                }

                                MouseArea {
                                    id: chipMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        AudiobookService.filterType = modelData.key;
                                        AudiobookService.refreshCatalog();
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Speed Pills
                    RowLayout {
                        spacing: 3

                        Repeater {
                            model: [1.0, 1.25, 1.5]

                            delegate: Rectangle {
                                required property real modelData
                                readonly property bool isCurrent: Math.abs(AudiobookService.speed - modelData) < 0.05

                                implicitWidth: speedText.implicitWidth + 12
                                implicitHeight: 24
                                radius: 6
                                color: isCurrent ? Qt.alpha(AppearanceService.colPrimary, 0.18)
                                                 : (spdMouse.containsMouse ? Qt.alpha(AppearanceService.colOutlineVariant, 0.2) : "transparent")
                                border.width: 1
                                border.color: isCurrent ? Qt.alpha(AppearanceService.colPrimary, 0.5) : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                                Text {
                                    id: speedText
                                    anchors.centerIn: parent
                                    text: modelData.toFixed(2).replace(/\.00$/, ".0") + "x"
                                    font.family: root.jetbrainsFont
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    color: isCurrent ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                                }

                                MouseArea {
                                    id: spdMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: AudiobookService.setSpeed(modelData)
                                }
                            }
                        }
                    }
                }

                // 4. Batch Range & Mode Row
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: 6
                    color: Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.4)
                    border.width: 1
                    border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 6

                        Text {
                            text: LocaleService.t("audiobook.batch", "Batch:")
                            font.family: root.jetbrainsFont
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: AppearanceService.colOnSurfaceVariant
                        }

                        Text {
                            text: LocaleService.t("audiobook.from", "from")
                            font.family: root.jetbrainsFont
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurfaceVariant
                        }

                        Rectangle {
                            implicitWidth: 42
                            implicitHeight: 22
                            radius: 4
                            color: Qt.alpha(AppearanceService.colBackground, 0.5)
                            border.width: 1
                            border.color: rangeStartInput.activeFocus ? AppearanceService.colPrimary : Qt.alpha(AppearanceService.colOutlineVariant, 0.3)

                            TextInput {
                                id: rangeStartInput
                                anchors.fill: parent
                                text: AudiobookService.rangeStart
                                horizontalAlignment: TextInput.AlignHCenter
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: root.jetbrainsFont
                                font.pixelSize: 12
                                color: AppearanceService.colOnSurface
                                clip: true
                                onTextChanged: AudiobookService.rangeStart = rangeStartInput.text
                                Keys.onReturnPressed: applyBatch()
                            }
                        }

                        Text {
                            text: LocaleService.t("audiobook.to", "to")
                            font.family: root.jetbrainsFont
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurfaceVariant
                        }

                        Rectangle {
                            implicitWidth: 42
                            implicitHeight: 22
                            radius: 4
                            color: Qt.alpha(AppearanceService.colBackground, 0.5)
                            border.width: 1
                            border.color: rangeEndInput.activeFocus ? AppearanceService.colPrimary : Qt.alpha(AppearanceService.colOutlineVariant, 0.3)

                            TextInput {
                                id: rangeEndInput
                                anchors.fill: parent
                                text: AudiobookService.rangeEnd
                                horizontalAlignment: TextInput.AlignHCenter
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: root.jetbrainsFont
                                font.pixelSize: 12
                                color: AppearanceService.colOnSurface
                                clip: true
                                onTextChanged: AudiobookService.rangeEnd = rangeEndInput.text
                                Keys.onReturnPressed: applyBatch()
                            }
                        }

                        Timer {
                            id: batchSuccessTimer
                            interval: 1500
                            repeat: false
                            onTriggered: root.batchSuccess = false
                        }

                        Rectangle {
                            implicitWidth: batchBtnLabel.implicitWidth + 14
                            implicitHeight: 22
                            radius: 5
                            color: root.batchSuccess
                                ? Qt.alpha(AppearanceService.colPrimary, 0.45)
                                : (batchBtnMouse.containsMouse ? AppearanceService.colPrimary : Qt.alpha(AppearanceService.colPrimary, 0.25))
                            border.width: 1
                            border.color: Qt.alpha(AppearanceService.colPrimary, 0.45)

                            Text {
                                id: batchBtnLabel
                                anchors.centerIn: parent
                                text: root.batchSuccess ? LocaleService.t("audiobook.selected", "✓ Selected!") : LocaleService.t("audiobook.select", "✓ Select")
                                font.family: root.jetbrainsFont
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: (root.batchSuccess || batchBtnMouse.containsMouse) ? AppearanceService.colBackground : AppearanceService.colPrimary
                            }

                            MouseArea {
                                id: batchBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: applyBatch()
                            }
                        }

                        function applyBatch() {
                            const s = parseInt(rangeStartInput.text);
                            const e = parseInt(rangeEndInput.text);
                            if (!isNaN(s) && !isNaN(e)) {
                                AudiobookService.setRange(s, e);
                                root.batchSuccess = true;
                                batchSuccessTimer.restart();
                                const chs = AudiobookService.chapters || [];
                                for (let i = 0; i < chs.length; i++) {
                                    if (chs[i].chapter === s) {
                                        chapterListView.positionViewAtIndex(i, ListView.Beginning);
                                        break;
                                    }
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Playback Mode Toggle
                        Rectangle {
                            implicitWidth: modeLabel.implicitWidth + 14
                            implicitHeight: 22
                            radius: 5
                            color: modeMouse.containsMouse ? AppearanceService.colHover : "transparent"
                            border.width: 1
                            border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.3)

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 4

                                MaterialSymbol {
                                    text: AudiobookService.playbackMode === "single" ? "repeat_one"
                                        : (AudiobookService.playbackMode === "stop" ? "stop_circle" : "repeat")
                                    iconSize: 12
                                    color: AppearanceService.colPrimary
                                }

                                Text {
                                    id: modeLabel
                                    text: AudiobookService.playbackMode === "single" ? LocaleService.t("audiobook.mode.single", "1 file")
                                        : (AudiobookService.playbackMode === "stop" ? LocaleService.t("audiobook.mode.stop", "stop") : LocaleService.t("audiobook.mode.sequential", "sequential"))
                                    font.family: root.jetbrainsFont
                                    font.pixelSize: 11
                                    color: AppearanceService.colOnSurface
                                }
                            }

                            MouseArea {
                                id: modeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const next = AudiobookService.playbackMode === "sequential" ? "single"
                                               : (AudiobookService.playbackMode === "single" ? "stop" : "sequential");
                                    AudiobookService.setMode(next);
                                }
                            }
                        }
                    }
                }

                // 5. Scrollable Chapters List
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 8
                    color: Qt.alpha(AppearanceService.colBackground, 0.3)
                    border.width: 1
                    border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.25)
                    clip: true

                    ListView {
                        id: chapterListView
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 2
                        model: AudiobookService.chapters

                        Connections {
                            target: AudiobookService
                            function onCurrentChapterChanged() {
                                scrollToCurrent();
                            }
                            function onChaptersChanged() {
                                scrollToCurrent();
                            }
                            function scrollToCurrent() {
                                const chs = AudiobookService.chapters || [];
                                for (let i = 0; i < chs.length; i++) {
                                    if (chs[i].chapter === AudiobookService.currentChapter) {
                                        chapterListView.positionViewAtIndex(i, ListView.Beginning);
                                        break;
                                    }
                                }
                            }
                        }

                        ScrollBar.vertical: ScrollBar {
                            active: true
                            policy: ScrollBar.AsNeeded
                        }

                        delegate: Rectangle {
                            id: rowRoot
                            required property var modelData
                            required property int index

                            width: chapterListView.width
                            height: 36
                            radius: 6

                            readonly property bool isCurrent: rowRoot.modelData.chapter === AudiobookService.currentChapter
                            readonly property bool isPlaying: isCurrent && AudiobookService.isPlaying
                            readonly property bool isChecked: modelData.is_checked
                            readonly property bool isCompleted: modelData.is_completed

                            color: isCurrent ? Qt.alpha(AppearanceService.colPrimary, 0.16)
                                             : (rowMouse.containsMouse ? AppearanceService.colHover : "transparent")

                            border.width: isCurrent ? 1 : 0
                            border.color: Qt.alpha(AppearanceService.colPrimary, 0.5)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 8
                                spacing: 8

                                // Circular Checkbox
                                Rectangle {
                                    implicitWidth: 16
                                    implicitHeight: 16
                                    radius: 8
                                    color: rowRoot.isChecked ? AppearanceService.colPrimary : "transparent"
                                    border.width: 1.5
                                    border.color: rowRoot.isChecked ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant

                                    MaterialSymbol {
                                        visible: rowRoot.isChecked
                                        anchors.centerIn: parent
                                        text: "check"
                                        iconSize: 11
                                        color: AppearanceService.colBackground
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            AudiobookService.toggleChapter(rowRoot.modelData.chapter);
                                        }
                                    }
                                }

                                // Chapter number or playing wave
                                Item {
                                    implicitWidth: 26
                                    implicitHeight: 16

                                    MaterialSymbol {
                                        visible: rowRoot.isCurrent
                                        anchors.centerIn: parent
                                        text: rowRoot.isPlaying ? "volume_up" : "headphones"
                                        iconSize: 14
                                        color: AppearanceService.colPrimary
                                    }

                                    Text {
                                        visible: !rowRoot.isCurrent
                                        anchors.centerIn: parent
                                        text: rowRoot.modelData.chapter.toString()
                                        font.family: root.jetbrainsFont
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                        color: rowRoot.isCompleted ? Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.6) : AppearanceService.colOnSurfaceVariant
                                    }
                                }

                                // Chapter Title
                                Text {
                                    Layout.fillWidth: true
                                    text: rowRoot.modelData.title
                                    font.family: root.jetbrainsFont
                                    font.pixelSize: 12
                                    font.weight: rowRoot.isCurrent ? Font.DemiBold : Font.Normal
                                    color: rowRoot.isCurrent ? AppearanceService.colPrimary
                                         : (rowRoot.isCompleted ? Qt.alpha(AppearanceService.colOnSurface, 0.5) : AppearanceService.colOnSurface)
                                    elide: Text.ElideRight
                                }

                                // Bookmark icon
                                MaterialSymbol {
                                    visible: rowRoot.modelData.has_bookmark
                                    text: "bookmark"
                                    iconSize: 12
                                    color: AppearanceService.colSecondary
                                }

                                // Duration tag
                                Text {
                                    text: rowRoot.modelData.duration_str
                                    font.family: root.jetbrainsFont
                                    font.pixelSize: 11
                                    color: rowRoot.isCurrent ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                                }
                            }

                            // Click row to jump
                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                anchors.leftMargin: 26
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    AudiobookService.jumpChapter(rowRoot.modelData.chapter);
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: AudiobookService.chapters.length === 0 && !AudiobookService.isLoading
                            text: LocaleService.t("audiobook.empty", "No chapters found")
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 12
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }
                }

                // 6. Footer Controls
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: footerCol.implicitHeight + 16
                    radius: 8
                    color: Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.45)
                    border.width: 1
                    border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                    ColumnLayout {
                        id: footerCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6

                        // Row 1: Track title + Minimalist Volume
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: AudiobookService.currentTitle || LocaleService.t("audiobook.default_title", "Audiobook")
                                font.family: root.jetbrainsFont
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: AppearanceService.colOnSurface
                                elide: Text.ElideRight
                            }

                            RowLayout {
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 5

                                MaterialSymbol {
                                    text: AudiobookService.volume <= 0.001 ? "volume_off"
                                        : (AudiobookService.volume < 0.5 ? "volume_down" : "volume_up")
                                    iconSize: 14
                                    color: AudiobookService.volume <= 0.001 ? AppearanceService.colOnSurfaceVariant : AppearanceService.colPrimary

                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (AudiobookService.volume > 0.001) {
                                                root.lastNonZeroVolume = AudiobookService.volume;
                                                AudiobookService.setVolume(0);
                                            } else {
                                                AudiobookService.setVolume(root.lastNonZeroVolume > 0.05 ? root.lastNonZeroVolume : 0.8);
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    id: volTrack
                                    implicitWidth: 68
                                    implicitHeight: 5
                                    radius: 2.5
                                    color: Qt.alpha(AppearanceService.colOutlineVariant, 0.3)

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: Math.max(0, Math.min(volTrack.width, volTrack.width * AudiobookService.volume))
                                        radius: 2.5
                                        color: AudiobookService.volume > 0.001 ? AppearanceService.colPrimary : AppearanceService.colOutlineVariant
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -6
                                        preventStealing: true
                                        cursorShape: Qt.PointingHandCursor
                                        onPressed: (mouse) => AudiobookService.setVolume(Math.max(0, Math.min(1, mouse.x / volTrack.width)))
                                        onPositionChanged: (mouse) => {
                                            if (pressed) AudiobookService.setVolume(Math.max(0, Math.min(1, mouse.x / volTrack.width)));
                                        }
                                        onWheel: (wheel) => {
                                            const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                                            AudiobookService.setVolume(Math.max(0, Math.min(1, AudiobookService.volume + step)));
                                            wheel.accepted = true;
                                        }
                                    }
                                }

                                Text {
                                    text: Math.round(AudiobookService.volume * 100) + "%"
                                    font.family: root.jetbrainsFont
                                    font.pixelSize: 11
                                    color: AudiobookService.volume > 0.001 ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                                    Layout.minimumWidth: 30
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                        }

                        // Progress Bar (interactive seeker)
                        Rectangle {
                            id: progressTrack
                            Layout.fillWidth: true
                            implicitHeight: 4
                            radius: 2
                            color: Qt.alpha(AppearanceService.colOutlineVariant, 0.3)

                            readonly property real progressFrac: AudiobookService.duration > 0
                                ? Math.max(0.0, Math.min(1.0, AudiobookService.position / AudiobookService.duration))
                                : 0.0

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: Math.max(0, Math.min(progressTrack.width, progressTrack.width * progressTrack.progressFrac))
                                radius: 2
                                color: AppearanceService.colPrimary
                            }

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -4
                                cursorShape: Qt.PointingHandCursor
                                onClicked: (mouse) => {
                                    if (AudiobookService.duration > 0 && progressTrack.width > 0) {
                                        const frac = Math.max(0.0, Math.min(1.0, mouse.x / progressTrack.width));
                                        const targetSec = Math.round(frac * AudiobookService.duration);
                                        AudiobookService.seek(targetSec.toString());
                                    }
                                }
                            }
                        }

                        // Row 2: Transport Controls (Centered) + Time Readouts (Flanked)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            // Elapsed time (start / left)
                            Text {
                                Layout.preferredWidth: 48
                                Layout.alignment: Qt.AlignVCenter
                                horizontalAlignment: Text.AlignLeft
                                text: {
                                    const s = Math.max(0, Math.floor(AudiobookService.position));
                                    const h = Math.floor(s / 3600);
                                    const m = Math.floor((s % 3600) / 60);
                                    const rs = s % 60;
                                    if (h > 0) {
                                        return h + ":" + (m < 10 ? "0" : "") + m + ":" + (rs < 10 ? "0" : "") + rs;
                                    }
                                    return (m < 10 ? "0" : "") + m + ":" + (rs < 10 ? "0" : "") + rs;
                                }
                                font.family: root.jetbrainsFont
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: AppearanceService.colOnSurfaceVariant
                            }

                            Item { Layout.fillWidth: true }

                            // Center transport controls
                            RowLayout {
                                spacing: 6
                                Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter

                                // Prev Chapter
                                Rectangle {
                                    implicitWidth: 26
                                    implicitHeight: 26
                                    radius: 13
                                    color: prevChMouse.containsMouse ? AppearanceService.colHover : "transparent"

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: "skip_previous"
                                        iconSize: 18
                                        color: AppearanceService.colOnSurface
                                    }

                                    MouseArea {
                                        id: prevChMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: AudiobookService.prevChapter()
                                    }
                                }

                                // Seek -10s
                                Rectangle {
                                    implicitWidth: 28
                                    implicitHeight: 28
                                    radius: 14
                                    color: rwdMouse.containsMouse ? AppearanceService.colHover : "transparent"

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: "replay_10"
                                        iconSize: 17
                                        color: AppearanceService.colOnSurface
                                    }

                                    MouseArea {
                                        id: rwdMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: AudiobookService.seek("-10")
                                    }
                                }

                                // Play / Pause Circle Button
                                Rectangle {
                                    implicitWidth: 32
                                    implicitHeight: 32
                                    radius: 16
                                    color: AppearanceService.colPrimary

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: AudiobookService.isPlaying ? "pause" : "play_arrow"
                                        iconSize: 20
                                        color: AppearanceService.colBackground
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: AudiobookService.togglePlay()
                                    }
                                }

                                // Seek +30s
                                Rectangle {
                                    implicitWidth: 28
                                    implicitHeight: 28
                                    radius: 14
                                    color: fwdMouse.containsMouse ? AppearanceService.colHover : "transparent"

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: "forward_30"
                                        iconSize: 17
                                        color: AppearanceService.colOnSurface
                                    }

                                    MouseArea {
                                        id: fwdMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: AudiobookService.seek("+30")
                                    }
                                }

                                // Next Chapter
                                Rectangle {
                                    implicitWidth: 26
                                    implicitHeight: 26
                                    radius: 13
                                    color: nextChMouse.containsMouse ? AppearanceService.colHover : "transparent"

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: "skip_next"
                                        iconSize: 18
                                        color: AppearanceService.colOnSurface
                                    }

                                    MouseArea {
                                        id: nextChMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: AudiobookService.nextChapter()
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Remaining / Total time (end / right)
                            Text {
                                id: remText
                                property bool showRemaining: true
                                Layout.preferredWidth: 48
                                Layout.alignment: Qt.AlignVCenter
                                horizontalAlignment: Text.AlignRight
                                text: {
                                    if (AudiobookService.duration <= 0) return "--:--";
                                    if (showRemaining) {
                                        const rem = Math.max(0, AudiobookService.duration - AudiobookService.position);
                                        const s = Math.floor(rem);
                                        const h = Math.floor(s / 3600);
                                        const m = Math.floor((s % 3600) / 60);
                                        const rs = s % 60;
                                        if (h > 0) {
                                            return "-" + h + ":" + (m < 10 ? "0" : "") + m + ":" + (rs < 10 ? "0" : "") + rs;
                                        }
                                        return "-" + (m < 10 ? "0" : "") + m + ":" + (rs < 10 ? "0" : "") + rs;
                                    } else {
                                        const s = Math.floor(AudiobookService.duration);
                                        const h = Math.floor(s / 3600);
                                        const m = Math.floor((s % 3600) / 60);
                                        const rs = s % 60;
                                        if (h > 0) {
                                            return h + ":" + (m < 10 ? "0" : "") + m + ":" + (rs < 10 ? "0" : "") + rs;
                                        }
                                        return (m < 10 ? "0" : "") + m + ":" + (rs < 10 ? "0" : "") + rs;
                                    }
                                }
                                font.family: root.jetbrainsFont
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: AppearanceService.colOnSurfaceVariant

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: remText.showRemaining = !remText.showRemaining
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
