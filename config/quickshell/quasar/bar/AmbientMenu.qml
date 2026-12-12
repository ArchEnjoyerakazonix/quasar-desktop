pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../services"
import "../widgets"

BarTextButton {
    id: root

    required property string screenName
    readonly property string menuId: "ambient"
    readonly property bool menuOpen: root.visible && MenuBarService.isOpen(root.menuId, root.screenName)
    readonly property string jetbrainsFont: "JetBrainsMono Nerd Font, JetBrains Mono, monospace"
    property bool isSavingMix: false

    function getPresetLabel(item): string {
        if (!item) return "";
        if (item.custom) return item.label || item.name || item.id;
        const key = "ambient.preset." + item.id;
        const localized = LocaleService.t(key, "");
        if (localized && localized.length > 0) return localized;
        return item.label || item.name || item.id;
    }

    readonly property var fallbackPresets: [
        { id: "rainy_night",   custom: false },
        { id: "cozy_fire",     custom: false },
        { id: "winter_forest", custom: false },
        { id: "night_train",   custom: false },
        { id: "deep_focus",    custom: false },
        { id: "forest_calm",   custom: false },
        { id: "cozy_lofi",     custom: false }
    ]

    title: {
        if (AmbientService.pomoActive) {
            const m = Math.floor(AmbientService.pomoRemaining / 60);
            const s = AmbientService.pomoRemaining % 60;
            const timeStr = (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
            return (AmbientService.pomoMode === "work" ? "🍅 " : "☕ ") + timeStr;
        }
        return AmbientService.isPlaying
            ? LocaleService.t("ambient.bar_ambience", "Ambience")
            : LocaleService.t("ambient.bar_focus", "Sound");
    }

    icon: AmbientService.isPlaying ? "graphic_eq" : (AmbientService.pomoActive ? "timer" : "graphic_eq")
    widgetKey: "menu_ambient"
    active: root.menuOpen

    onClicked: {
        AmbientService.panelOpen = !root.menuOpen;
        MenuBarService.click(root.menuId, root.screenName);
    }
    onContainsMouseChanged: {
        if (root.containsMouse)
            MenuBarService.hoverSwitch(root.menuId, root.screenName);
    }

    PopupCard {
        id: ambientPopup
        anchorItem: root
        weldable: true
        open: root.menuOpen
        cardWidth: 420
        cardRadius: 16
        cardPadding: 12
        contentSpacing: 8
        onDismissed: {
            root.isSavingMix = false;
            AmbientService.panelOpen = false;
            MenuBarService.close(root.menuId, root.screenName);
        }

        content: [
            PopupHeader {
                icon: "graphic_eq"
                title: LocaleService.t("ambient.title", "Sound & Ambience")
                onCloseRequested: MenuBarService.closeAll()
            },

            // ── 1. Master Control & Pomodoro Card ──────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 100
                radius: 8
                color: Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.45)
                border.width: 1
                border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    // Master Play/Pause + Master Volume
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            implicitWidth: 36
                            implicitHeight: 36
                            radius: 18
                            color: AmbientService.isPlaying ? AppearanceService.colPrimary : Qt.alpha(AppearanceService.colOutlineVariant, 0.3)

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: AmbientService.isPlaying ? "pause" : "play_arrow"
                                iconSize: 22
                                color: AmbientService.isPlaying ? AppearanceService.colBackground : AppearanceService.colOnSurface
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: AmbientService.togglePlay()
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                StyledText {
                                    text: LocaleService.t("ambient.master_volume", "Master Volume")
                                    font.family: root.jetbrainsFont
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: AppearanceService.colOnSurface
                                }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    implicitWidth: 20
                                    implicitHeight: 20
                                    radius: 5
                                    color: masterMinusArea.containsMouse ? Qt.alpha(AppearanceService.colPrimary, 0.2) : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)
                                    StyledText {
                                        anchors.centerIn: parent
                                        text: "-"
                                        font.family: root.jetbrainsFont
                                        font.pixelSize: 13
                                        font.weight: Font.Bold
                                        color: AppearanceService.colOnSurface
                                    }
                                    MouseArea {
                                        id: masterMinusArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: AmbientService.setMaster(Math.max(0, AmbientService.masterVolume - 0.05))
                                    }
                                }
                                StyledText {
                                    text: Math.round(AmbientService.masterVolume * 100) + "%"
                                    font.family: root.jetbrainsFont
                                    font.pixelSize: 12
                                    color: AppearanceService.colPrimary
                                    Layout.minimumWidth: 34
                                    horizontalAlignment: Text.AlignHCenter
                                }
                                Rectangle {
                                    implicitWidth: 20
                                    implicitHeight: 20
                                    radius: 5
                                    color: masterPlusArea.containsMouse ? Qt.alpha(AppearanceService.colPrimary, 0.2) : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)
                                    StyledText {
                                        anchors.centerIn: parent
                                        text: "+"
                                        font.family: root.jetbrainsFont
                                        font.pixelSize: 13
                                        font.weight: Font.Bold
                                        color: AppearanceService.colOnSurface
                                    }
                                    MouseArea {
                                        id: masterPlusArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: AmbientService.setMaster(Math.min(1, AmbientService.masterVolume + 0.05))
                                    }
                                }
                            }

                            // Master slider track
                            Item {
                                id: masterSliderWrap
                                Layout.fillWidth: true
                                implicitHeight: 18

                                Rectangle {
                                    id: masterTrack
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 8
                                    radius: 4
                                    color: Qt.alpha(AppearanceService.colOutlineVariant, 0.3)

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        width: Math.max(0, Math.min(masterTrack.width, masterTrack.width * AmbientService.masterVolume))
                                        radius: 4
                                        color: AppearanceService.colPrimary
                                    }

                                    Rectangle {
                                        width: masterMouseArea.containsMouse || masterMouseArea.pressed ? 16 : 14
                                        height: width
                                        radius: width / 2
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: Math.max(0, Math.min(masterTrack.width - width, masterTrack.width * AmbientService.masterVolume - width / 2))
                                        color: AppearanceService.colPrimary
                                        border.width: 2
                                        border.color: AppearanceService.colBackground
                                    }
                                }

                                MouseArea {
                                    id: masterMouseArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    preventStealing: true
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: (mouse) => AmbientService.setMaster(Math.max(0, Math.min(1, mouse.x / masterTrack.width)))
                                    onPositionChanged: (mouse) => {
                                        if (pressed) AmbientService.setMaster(Math.max(0, Math.min(1, mouse.x / masterTrack.width)));
                                    }
                                    onWheel: (wheel) => {
                                        const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                                        AmbientService.setMaster(Math.max(0, Math.min(1, AmbientService.masterVolume + step)));
                                        wheel.accepted = true;
                                    }
                                }
                            }
                        }
                    }

                    // Pomodoro Row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            implicitWidth: 24
                            implicitHeight: 24
                            radius: 12
                            color: AmbientService.pomoActive ? Qt.alpha(AppearanceService.colPrimary, 0.2) : "transparent"

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "timer"
                                iconSize: 16
                                color: AmbientService.pomoActive ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                            }
                        }

                        StyledText {
                            text: AmbientService.pomoMode === "work"
                                ? LocaleService.t("ambient.pomo.work", "Focus")
                                : LocaleService.t("ambient.pomo.break", "Break")
                            font.family: root.jetbrainsFont
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: AmbientService.pomoActive ? AppearanceService.colPrimary : AppearanceService.colOnSurface
                        }

                        StyledText {
                            text: {
                                const m = Math.floor(AmbientService.pomoRemaining / 60);
                                const s = AmbientService.pomoRemaining % 60;
                                return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
                            }
                            font.family: root.jetbrainsFont
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            color: AppearanceService.colOnSurface
                        }

                        Item { Layout.fillWidth: true }

                        // Pomodoro Start / Pause Button
                        Rectangle {
                            implicitWidth: pomoBtnText.implicitWidth + 16
                            implicitHeight: 26
                            radius: 6
                            color: pomoBtnMouse.containsMouse ? Qt.alpha(AppearanceService.colOutlineVariant, 0.2) : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.35)
                            border.width: 1
                            border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                            StyledText {
                                id: pomoBtnText
                                anchors.centerIn: parent
                                text: AmbientService.pomoActive
                                    ? LocaleService.t("ambient.pomo.pause", "Pause")
                                    : LocaleService.t("ambient.pomo.start", "Start")
                                font.family: root.jetbrainsFont
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: AppearanceService.colOnSurface
                            }

                            MouseArea {
                                id: pomoBtnMouse
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: AmbientService.togglePomo()
                            }
                        }

                        // Pomodoro Reset Button
                        Rectangle {
                            implicitWidth: 26
                            implicitHeight: 26
                            radius: 6
                            color: pomoResetMouse.containsMouse ? Qt.alpha(AppearanceService.colOutlineVariant, 0.2) : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.25)
                            border.width: 1
                            border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "restart_alt"
                                iconSize: 14
                                color: AppearanceService.colOnSurfaceVariant
                            }

                            MouseArea {
                                id: pomoResetMouse
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: AmbientService.resetPomo()
                            }
                        }
                    }
                }
            },

            // ── 2. Presets Quick Chips & Custom Presets ──────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                // Header: Title + Save Mix button
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    StyledText {
                        text: LocaleService.t("ambient.presets_title", "Atmosphere Presets")
                        font.family: root.jetbrainsFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: AppearanceService.colOnSurfaceVariant
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitHeight: 22
                        implicitWidth: saveMixLabel.implicitWidth + 16
                        radius: 5
                        color: root.isSavingMix
                            ? Qt.alpha(AppearanceService.colPrimary, 0.22)
                            : (saveMixMouse.containsMouse ? Qt.alpha(AppearanceService.colOutlineVariant, 0.25) : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.4))
                        border.width: 1
                        border.color: root.isSavingMix ? Qt.alpha(AppearanceService.colPrimary, 0.5) : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 4
                            MaterialSymbol {
                                text: root.isSavingMix ? "close" : "bookmark_add"
                                iconSize: 13
                                color: root.isSavingMix ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                            }
                            StyledText {
                                id: saveMixLabel
                                text: root.isSavingMix
                                    ? LocaleService.t("ambient.cancel", "Cancel")
                                    : LocaleService.t("ambient.save_mix", "+ Save mix")
                                font.family: root.jetbrainsFont
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: root.isSavingMix ? AppearanceService.colPrimary : AppearanceService.colOnSurface
                            }
                        }

                        MouseArea {
                            id: saveMixMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.isSavingMix = !root.isSavingMix;
                                if (root.isSavingMix) {
                                    mixNameInput.text = "";
                                    mixNameInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }

                // Inline Save Box
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    visible: root.isSavingMix
                    radius: 6
                    color: Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.55)
                    border.width: 1
                    border.color: Qt.alpha(AppearanceService.colPrimary, 0.45)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 6
                        spacing: 6

                        MaterialSymbol {
                            text: "edit"
                            iconSize: 14
                            color: AppearanceService.colPrimary
                        }

                        TextInput {
                            id: mixNameInput
                            Layout.fillWidth: true
                            font.family: root.jetbrainsFont
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurface
                            clip: true
                            selectByMouse: true
                            onAccepted: saveConfirmBtn.triggerSave()

                            StyledText {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !mixNameInput.text && !mixNameInput.activeFocus
                                text: LocaleService.t("ambient.mix_placeholder", "Mix name...")
                                font.family: root.jetbrainsFont
                                font.pixelSize: 11
                                color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.5)
                            }
                        }

                        Rectangle {
                            id: saveConfirmBtn
                            implicitWidth: 24
                            implicitHeight: 24
                            radius: 4
                            color: saveConfirmMouse.containsMouse ? AppearanceService.colPrimary : Qt.alpha(AppearanceService.colPrimary, 0.2)

                            function triggerSave(): void {
                                const txt = mixNameInput.text.trim();
                                AmbientService.savePreset(txt.length > 0 ? txt : LocaleService.t("ambient.default_mix", "My mix"));
                                root.isSavingMix = false;
                            }

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "check"
                                iconSize: 15
                                color: saveConfirmMouse.containsMouse ? AppearanceService.colBackground : AppearanceService.colPrimary
                            }

                            MouseArea {
                                id: saveConfirmMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: saveConfirmBtn.triggerSave()
                            }
                        }
                    }
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 5

                    Repeater {
                        model: (AmbientService.presetList && AmbientService.presetList.length > 0)
                            ? AmbientService.presetList
                            : root.fallbackPresets

                        delegate: Rectangle {
                            id: chipItem
                            required property var modelData
                            readonly property bool isCur: AmbientService.activePreset === modelData.id
                            readonly property bool isCustom: Boolean(modelData.custom)

                            implicitWidth: chipRow.implicitWidth + (isCustom ? 18 : 16)
                            implicitHeight: 26
                            radius: 6
                            color: isCur
                                ? Qt.alpha(AppearanceService.colPrimary, 0.16)
                                : (chipMouse.containsMouse ? Qt.alpha(AppearanceService.colOutlineVariant, 0.2) : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.35))
                            border.width: 1
                            border.color: isCur
                                ? Qt.alpha(AppearanceService.colPrimary, 0.5)
                                : (isCustom ? Qt.alpha(AppearanceService.colPrimary, 0.25) : Qt.alpha(AppearanceService.colOutlineVariant, 0.25))

                            MouseArea {
                                id: chipMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: AmbientService.loadPreset(chipItem.modelData.id)
                            }

                            RowLayout {
                                id: chipRow
                                anchors.centerIn: parent
                                spacing: 4
                                z: 1

                                StyledText {
                                    text: root.getPresetLabel(chipItem.modelData)
                                    font.family: root.jetbrainsFont
                                    font.pixelSize: 11
                                    font.weight: chipItem.isCur ? Font.DemiBold : Font.Normal
                                    color: chipItem.isCur ? AppearanceService.colPrimary : AppearanceService.colOnSurface
                                }

                                Rectangle {
                                    id: delBtn
                                    visible: chipItem.isCustom
                                    z: 2
                                    implicitWidth: 16
                                    implicitHeight: 16
                                    radius: 8
                                    color: delMouse.containsMouse ? Qt.alpha(AppearanceService.colError, 0.25) : "transparent"

                                    MaterialSymbol {
                                        anchors.centerIn: parent
                                        text: "close"
                                        iconSize: 12
                                        color: delMouse.containsMouse ? AppearanceService.colError : AppearanceService.colOnSurfaceVariant
                                    }

                                    MouseArea {
                                        id: delMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: (mouse) => {
                                            mouse.accepted = true;
                                            AmbientService.deletePreset(chipItem.modelData.id);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            },

            MenuSeparator {},

            // ── 3. Sound Sliders Grid with Folders & Search ───────────────────
            ColumnLayout {
                id: slidersSection
                Layout.fillWidth: true
                spacing: 8

                property string selectedCategory: "all"
                property var collapsedCategories: ({})

                function isFolderCollapsed(catId: string): bool {
                    if (searchInput.text.trim().length > 0) return false;
                    if (selectedCategory !== "all") return false;
                    if (collapsedCategories[catId] !== undefined)
                        return Boolean(collapsedCategories[catId]);
                    return true;
                }

                function toggleFolder(catId: string): void {
                    const copy = Object.assign({}, collapsedCategories);
                    const current = isFolderCollapsed(catId);
                    copy[catId] = !current;
                    collapsedCategories = copy;
                }

                function getCategoryName(catId: string, fallback: string): string {
                    const key = "ambient.cat." + catId;
                    return LocaleService.t(key, fallback);
                }

                function getTrackName(trackId: string, fallback: string): string {
                    const key = "ambient.sound." + trackId;
                    return LocaleService.t(key, fallback);
                }

                readonly property var categories: [
                    { id: "all",       icon: "folder",        count: 13 },
                    { id: "nature",    icon: "forest",        count: 8  },
                    { id: "lofi",      icon: "headphones",    count: (AmbientService.lofiCount || 166) },
                    { id: "focus",     icon: "psychology",    count: 3  },
                    { id: "transport", icon: "train",         count: 1  }
                ]

                readonly property var allTracks: [
                    { id: "rain",     category: "nature",    icon: "water_drop", tags: "rain water дождь" },
                    { id: "snow",     category: "nature",    icon: "ac_unit", tags: "snow winter снег зима" },
                    { id: "blizzard", category: "nature",    icon: "air", tags: "blizzard snow метель пурга" },
                    { id: "thunder",  category: "nature",    icon: "thunderstorm", tags: "thunder storm гром гроза" },
                    { id: "campfire", category: "nature",    icon: "local_fire_department", tags: "fire campfire костер огонь" },
                    { id: "wind",     category: "nature",    icon: "air", tags: "wind air ветер кроны" },
                    { id: "forest",   category: "nature",    icon: "park", tags: "forest nature лес сверчки" },
                    { id: "waves",    category: "nature",    icon: "tsunami", tags: "ocean waves море волны прибой" },

                    { id: "lofi",     category: "lofi",      icon: "music_note", tags: "lofi chill beats лофи музыка бит" },

                    { id: "vinyl",    category: "focus",     icon: "album", tags: "vinyl record винил пластинка" },
                    { id: "alpha",    category: "focus",     icon: "psychology", tags: "alpha focus альфа волны" },
                    { id: "brown",    category: "focus",     icon: "graphic_eq", tags: "brown noise коричневый шум" },

                    { id: "train",    category: "transport", icon: "train", tags: "train rail поезд" }
                ]

                readonly property var visibleCategories: {
                    const list = categories.filter(c => c.id !== "all");
                    if (selectedCategory === "all") return list;
                    return list.filter(c => c.id === selectedCategory);
                }

                RowLayout {
                    Layout.fillWidth: true

                    StyledText {
                        text: LocaleService.t("ambient.mixer_title", "Sound folders & layers (mixer)")
                        font.family: root.jetbrainsFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: AppearanceService.colOnSurfaceVariant
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitHeight: 20
                        implicitWidth: fxRow.implicitWidth + 10
                        radius: 4
                        color: AmbientService.effectsEnabled
                            ? Qt.alpha(AppearanceService.colPrimary, 0.18)
                            : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.3)
                        border.width: 1
                        border.color: AmbientService.effectsEnabled
                            ? Qt.alpha(AppearanceService.colPrimary, 0.4)
                            : Qt.alpha(AppearanceService.colOutlineVariant, 0.2)

                        RowLayout {
                            id: fxRow
                            anchors.centerIn: parent
                            spacing: 3

                            MaterialSymbol {
                                text: AmbientService.effectsEnabled ? "visibility" : "visibility_off"
                                iconSize: 11
                                color: AmbientService.effectsEnabled ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                            }

                            StyledText {
                                text: AmbientService.effectsEnabled
                                    ? LocaleService.t("ambient.wallpaper_on", "Wallpaper: on")
                                    : LocaleService.t("ambient.wallpaper_off", "Wallpaper: off")
                                font.family: root.jetbrainsFont
                                font.pixelSize: 9
                                color: AmbientService.effectsEnabled ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AmbientService.toggleEffects()
                        }
                    }
                }

                // ── Interactive Search Box ────────────────────────────────────
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: 6
                    color: Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.4)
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
                            color: AppearanceService.colOnSurface
                            selectionColor: Qt.alpha(AppearanceService.colPrimary, 0.35)
                            font.family: root.jetbrainsFont
                            font.pixelSize: 11
                            clip: true

                            Text {
                                text: LocaleService.t("ambient.search_placeholder", "Search sound (rain, fire, lofi...)")
                                color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.5)
                                font.family: root.jetbrainsFont
                                font.pixelSize: 11
                                visible: !searchInput.text && !searchInput.activeFocus
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Rectangle {
                            implicitWidth: 16
                            implicitHeight: 16
                            radius: 8
                            color: clearMouse.containsMouse ? AppearanceService.colHover : "transparent"
                            visible: searchInput.text.length > 0

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "close"
                                iconSize: 11
                                color: AppearanceService.colOnSurfaceVariant
                            }

                            MouseArea {
                                id: clearMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: searchInput.text = ""
                            }
                        }
                    }
                }

                // ── Category Folder Filter Pills ──────────────────────────────
                Flow {
                    Layout.fillWidth: true
                    spacing: 5

                    Repeater {
                        model: slidersSection.categories

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool isSel: slidersSection.selectedCategory === modelData.id
                            implicitHeight: 26
                            implicitWidth: catLabel.implicitWidth + 16
                            radius: 6
                            color: isSel
                                ? Qt.alpha(AppearanceService.colPrimary, 0.16)
                                : (catMouse.containsMouse ? Qt.alpha(AppearanceService.colOutlineVariant, 0.2) : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.35))
                            border.width: 1
                            border.color: isSel
                                ? Qt.alpha(AppearanceService.colPrimary, 0.5)
                                : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                            RowLayout {
                                id: catLabel
                                anchors.centerIn: parent
                                spacing: 5

                                MaterialSymbol {
                                    text: modelData.icon
                                    iconSize: 12
                                    color: isSel ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                                }

                                StyledText {
                                    text: slidersSection.getCategoryName(modelData.id, modelData.id) + (modelData.id === "all" ? "" : " (" + modelData.count + ")")
                                    font.family: root.jetbrainsFont
                                    font.pixelSize: 11
                                    font.weight: isSel ? Font.DemiBold : Font.Normal
                                    color: isSel ? AppearanceService.colPrimary : AppearanceService.colOnSurface
                                }
                            }

                            MouseArea {
                                id: catMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: slidersSection.selectedCategory = modelData.id
                            }
                        }
                    }
                }

                // ── Scrollable Sounds Container ───────────────────────────────
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 275
                    radius: 8
                    color: Qt.alpha(AppearanceService.colBackground, 0.3)
                    border.width: 1
                    border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.25)
                    clip: true

                    Flickable {
                        id: soundsFlickable
                        anchors.fill: parent
                        anchors.margins: 4
                        contentWidth: width - (soundsScrollBar.visible ? 8 : 0)
                        contentHeight: tracksContainer.implicitHeight
                        flickableDirection: Flickable.VerticalFlick
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: false
                        clip: true

                        ScrollBar.vertical: ScrollBar {
                            id: soundsScrollBar
                            active: true
                            policy: ScrollBar.AsNeeded
                        }

                        ColumnLayout {
                            id: tracksContainer
                            width: soundsFlickable.contentWidth
                            spacing: 6

                            Repeater {
                                model: slidersSection.visibleCategories

                                delegate: ColumnLayout {
                                    id: folderSection
                                    required property var modelData
                                    Layout.fillWidth: true
                                    spacing: 4

                                    readonly property var catTracks: {
                                        const q = searchInput.text.trim().toLowerCase();
                                        return slidersSection.allTracks.filter(t => {
                                            if (t.category !== modelData.id) return false;
                                            if (!q) return true;
                                            const localizedName = slidersSection.getTrackName(t.id, t.id).toLowerCase();
                                            const baseMatch = localizedName.includes(q) || t.id.toLowerCase().includes(q) || t.tags.toLowerCase().includes(q);
                                            if (baseMatch) return true;
                                            if (t.id === "lofi" && Array.isArray(AmbientService.lofiCatalog)) {
                                                return AmbientService.lofiCatalog.some(song => song.title && song.title.toLowerCase().includes(q));
                                            }
                                            return false;
                                        });
                                    }

                                    visible: catTracks.length > 0

                                    // Count active tracks in this folder
                                    readonly property int activeCount: {
                                        let c = 0;
                                        const vols = AmbientService.volumes || ({});
                                        for (let i = 0; i < catTracks.length; i++) {
                                            if ((vols[catTracks[i].id] || 0) > 0.001) c++;
                                        }
                                        return c;
                                    }

                                    readonly property bool isCollapsed: {
                                        const _deps = slidersSection.collapsedCategories;
                                        return slidersSection.isFolderCollapsed(modelData.id);
                                    }

                            // ── Folder Header Row ─────────────────────────────
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 28
                                radius: 6
                                color: folderMouse.containsMouse
                                    ? Qt.alpha(AppearanceService.colOutlineVariant, 0.2)
                                    : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.3)
                                border.width: 1
                                border.color: folderSection.activeCount > 0
                                    ? Qt.alpha(AppearanceService.colPrimary, 0.4)
                                    : Qt.alpha(AppearanceService.colOutlineVariant, 0.22)

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 6

                                    MaterialSymbol {
                                        text: modelData.icon
                                        iconSize: 14
                                        color: folderSection.activeCount > 0 ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                                    }

                                    StyledText {
                                        text: slidersSection.getCategoryName(modelData.id, modelData.id)
                                        font.family: root.jetbrainsFont
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        color: folderSection.activeCount > 0 ? AppearanceService.colPrimary : AppearanceService.colOnSurface
                                    }

                                    StyledText {
                                        text: "(" + modelData.count + ")"
                                        font.family: root.jetbrainsFont
                                        font.pixelSize: 10
                                        color: AppearanceService.colOnSurfaceVariant
                                    }

                                    // Active badge if playing
                                    Rectangle {
                                        visible: folderSection.activeCount > 0
                                        implicitHeight: 16
                                        implicitWidth: actText.implicitWidth + 10
                                        radius: 4
                                        color: Qt.alpha(AppearanceService.colPrimary, 0.16)
                                        border.width: 1
                                        border.color: Qt.alpha(AppearanceService.colPrimary, 0.4)

                                        StyledText {
                                            id: actText
                                            anchors.centerIn: parent
                                            text: LocaleService.t("ambient.active_count", "%1 act.").replace("%1", folderSection.activeCount)
                                            font.family: root.jetbrainsFont
                                            font.pixelSize: 10
                                            font.weight: Font.DemiBold
                                            color: AppearanceService.colPrimary
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    MaterialSymbol {
                                        text: folderSection.isCollapsed ? "chevron_right" : "expand_more"
                                        iconSize: 14
                                        color: AppearanceService.colOnSurfaceVariant
                                    }
                                }

                                MouseArea {
                                    id: folderMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: slidersSection.toggleFolder(modelData.id)
                                }
                            }

                            // ── Folder Content (Tracks) ───────────────────────
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                visible: !folderSection.isCollapsed

                                Repeater {
                                    model: folderSection.catTracks

                        delegate: ColumnLayout {
                            id: trackRow
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 4

                            readonly property bool isLofi: modelData.id === "lofi"
                            readonly property real curVal: (AmbientService.volumes && typeof AmbientService.volumes[modelData.id] === "number")
                                ? AmbientService.volumes[modelData.id] : 0.0

                            property bool lofiPickerOpen: (slidersSection.selectedCategory === "lofi")
                            property bool userClosed: false
                            property string localLofiSearch: ""
                            readonly property bool drawerOpen: isLofi && ((lofiPickerOpen && !userClosed) || (slidersSection.selectedCategory === "lofi" && !userClosed) || searchInput.text.trim().length > 0 || localLofiSearch.trim().length > 0)

                            // ── Track Slider Row Container ─────────────────────────
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 36
                                radius: 6
                                color: curVal > 0.001
                                    ? Qt.alpha(AppearanceService.colPrimary, 0.08)
                                    : "transparent"
                                border.width: 0

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    // Track icon / mute button
                                    Rectangle {
                                        implicitWidth: 22
                                        implicitHeight: 22
                                        radius: 6
                                        color: curVal > 0.001 ? AppearanceService.colPrimary : "transparent"
                                        border.width: curVal > 0.001 ? 0 : 1
                                        border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                                        MaterialSymbol {
                                            anchors.centerIn: parent
                                            text: modelData.icon
                                            iconSize: 14
                                            color: curVal > 0.001 ? AppearanceService.colBackground : AppearanceService.colOnSurfaceVariant
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (curVal > 0.001) AmbientService.setVolume(modelData.id, 0.0);
                                                else AmbientService.setVolume(modelData.id, 0.5);
                                            }
                                        }
                                    }

                                    // Track name & slider
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 3

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 4

                                            StyledText {
                                                text: slidersSection.getTrackName(modelData.id, modelData.id)
                                                font.family: root.jetbrainsFont
                                                font.pixelSize: 12
                                                font.weight: curVal > 0.001 ? Font.DemiBold : Font.Normal
                                                color: curVal > 0.001 ? AppearanceService.colOnSurface : AppearanceService.colOnSurfaceVariant
                                                elide: Text.ElideRight
                                            }

                                            // Skip Prev button for Lo-Fi
                                            Rectangle {
                                                visible: trackRow.isLofi
                                                implicitWidth: 16
                                                implicitHeight: 16
                                                radius: 3
                                                color: prevMouse.containsMouse ? AppearanceService.colHover : "transparent"

                                                MaterialSymbol {
                                                    anchors.centerIn: parent
                                                    text: "skip_previous"
                                                    iconSize: 13
                                                    color: AppearanceService.colPrimary
                                                }

                                                MouseArea {
                                                    id: prevMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: AmbientService.prevLofi()
                                                }
                                            }

                                            // Skip Next button for Lo-Fi
                                            Rectangle {
                                                visible: trackRow.isLofi
                                                implicitWidth: 16
                                                implicitHeight: 16
                                                radius: 3
                                                color: nextMouse.containsMouse ? AppearanceService.colHover : "transparent"

                                                MaterialSymbol {
                                                    anchors.centerIn: parent
                                                    text: "skip_next"
                                                    iconSize: 13
                                                    color: AppearanceService.colPrimary
                                                }

                                                MouseArea {
                                                    id: nextMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: AmbientService.nextLofi()
                                                }
                                            }

                                            // Toggle tracklist/search button
                                            Rectangle {
                                                visible: trackRow.isLofi
                                                implicitHeight: 16
                                                implicitWidth: catToggleText.implicitWidth + 8
                                                radius: 3
                                                color: trackRow.drawerOpen
                                                    ? Qt.alpha(AppearanceService.colPrimary, 0.22)
                                                    : (catToggleHover.containsMouse ? Qt.alpha(AppearanceService.colOutlineVariant, 0.25) : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.4))
                                                border.width: 1
                                                border.color: trackRow.drawerOpen
                                                    ? Qt.alpha(AppearanceService.colPrimary, 0.5)
                                                    : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                                                StyledText {
                                                    id: catToggleText
                                                    anchors.centerIn: parent
                                                    text: trackRow.drawerOpen
                                                        ? LocaleService.t("ambient.tracks_open", "tracks ▲")
                                                        : LocaleService.t("ambient.tracks_count", "%1 ▾").replace("%1", (AmbientService.lofiCount || 166))
                                                    font.family: root.jetbrainsFont
                                                    font.pixelSize: 9
                                                    color: trackRow.drawerOpen ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                                                }

                                                MouseArea {
                                                    id: catToggleHover
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (trackRow.drawerOpen) {
                                                            trackRow.userClosed = true;
                                                            trackRow.lofiPickerOpen = false;
                                                        } else {
                                                            trackRow.userClosed = false;
                                                            trackRow.lofiPickerOpen = true;
                                                        }
                                                    }
                                                }
                                            }

                                            StyledText {
                                                visible: trackRow.isLofi && AmbientService.lofiTrack.length > 0
                                                text: AmbientService.lofiTrack
                                                font.family: root.jetbrainsFont
                                                font.pixelSize: 11
                                                color: AppearanceService.colPrimary
                                                elide: Text.ElideRight
                                                Layout.maximumWidth: 85
                                            }

                                            Item { Layout.fillWidth: true }
                                            StyledText {
                                                text: Math.round(curVal * 100) + "%"
                                                font.family: root.jetbrainsFont
                                                font.pixelSize: 11
                                                color: curVal > 0.001 ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                                            }
                                        }

                                        // Slider track
                                        Rectangle {
                                            id: rowTrack
                                            Layout.fillWidth: true
                                            implicitHeight: 5
                                            radius: 2.5
                                            color: Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                                            Rectangle {
                                                anchors.left: parent.left
                                                anchors.top: parent.top
                                                anchors.bottom: parent.bottom
                                                width: Math.max(0, Math.min(rowTrack.width, rowTrack.width * curVal))
                                                radius: 2.5
                                                color: curVal > 0.001 ? AppearanceService.colPrimary : AppearanceService.colOutlineVariant
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                anchors.margins: -6
                                                cursorShape: Qt.PointingHandCursor
                                                onPressed: (mouse) => AmbientService.setVolume(modelData.id, Math.max(0, Math.min(1, mouse.x / rowTrack.width)))
                                                onPositionChanged: (mouse) => {
                                                    if (pressed) AmbientService.setVolume(modelData.id, Math.max(0, Math.min(1, mouse.x / rowTrack.width)));
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // ── Lo-Fi Search & Tracklist Drawer ───────────────────
                            Rectangle {
                                id: lofiDrawer
                                visible: trackRow.drawerOpen
                                Layout.fillWidth: true
                                implicitHeight: lofiDrawerCol.implicitHeight + 12
                                radius: 6
                                color: Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.45)
                                border.width: 1
                                border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                                ColumnLayout {
                                    id: lofiDrawerCol
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    spacing: 6

                                    // Search bar for 166 Lo-Fi tracks
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: 26
                                        radius: 5
                                        color: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.5)
                                        border.width: 1
                                        border.color: lofiSearchInput.activeFocus
                                            ? Qt.alpha(AppearanceService.colPrimary, 0.6)
                                            : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 6
                                            anchors.rightMargin: 6
                                            spacing: 4

                                            MaterialSymbol {
                                                text: "search"
                                                iconSize: 13
                                                color: lofiSearchInput.activeFocus ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                                            }

                                            TextInput {
                                                id: lofiSearchInput
                                                Layout.fillWidth: true
                                                verticalAlignment: TextInput.AlignVCenter
                                                color: AppearanceService.colOnSurface
                                                selectionColor: Qt.alpha(AppearanceService.colPrimary, 0.35)
                                                font.family: root.jetbrainsFont
                                                font.pixelSize: 11
                                                clip: true
                                                text: trackRow.localLofiSearch
                                                onTextChanged: trackRow.localLofiSearch = text

                                                Text {
                                                    text: LocaleService.t("ambient.search_lofi_placeholder", "Search among %1 tracks...").replace("%1", (AmbientService.lofiCatalog ? AmbientService.lofiCatalog.length : 166))
                                                    color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.5)
                                                    font.family: root.jetbrainsFont
                                                    font.pixelSize: 11
                                                    visible: !lofiSearchInput.text && !lofiSearchInput.activeFocus
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }

                                            Rectangle {
                                                implicitWidth: 14
                                                implicitHeight: 14
                                                radius: 7
                                                color: clearLofiMouse.containsMouse ? AppearanceService.colHover : "transparent"
                                                visible: lofiSearchInput.text.length > 0

                                                MaterialSymbol {
                                                    anchors.centerIn: parent
                                                    text: "close"
                                                    iconSize: 10
                                                    color: AppearanceService.colOnSurfaceVariant
                                                }

                                                MouseArea {
                                                    id: clearLofiMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        lofiSearchInput.text = "";
                                                        trackRow.localLofiSearch = "";
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Results counter + Shuffle button
                                    RowLayout {
                                        id: statusRow
                                        Layout.fillWidth: true
                                        spacing: 6

                                        readonly property var filteredTracks: {
                                            const raw = AmbientService.lofiCatalog || [];
                                            const q = (trackRow.localLofiSearch.trim() || searchInput.text.trim()).toLowerCase();
                                            if (!q) return raw;
                                            return raw.filter(item => item.title && item.title.toLowerCase().includes(q));
                                        }

                                        StyledText {
                                            text: LocaleService.t("ambient.found_tracks", "Found: %1 of %2")
                                                .replace("%1", statusRow.filteredTracks.length)
                                                .replace("%2", (AmbientService.lofiCatalog ? AmbientService.lofiCatalog.length : 166))
                                            font.family: root.jetbrainsFont
                                            font.pixelSize: 10
                                            color: AppearanceService.colOnSurfaceVariant
                                        }

                                        Item { Layout.fillWidth: true }

                                        Rectangle {
                                            implicitHeight: 18
                                            implicitWidth: rndLabel.implicitWidth + 8
                                            radius: 4
                                            color: rndMouse.containsMouse ? Qt.alpha(AppearanceService.colPrimary, 0.18) : Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.4)
                                            border.width: 1
                                            border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                                            RowLayout {
                                                id: rndLabel
                                                anchors.centerIn: parent
                                                spacing: 3
                                                MaterialSymbol {
                                                    text: "shuffle"
                                                    iconSize: 11
                                                    color: AppearanceService.colPrimary
                                                }
                                                StyledText {
                                                    text: LocaleService.t("ambient.random", "Random")
                                                    font.family: root.jetbrainsFont
                                                    font.pixelSize: 9
                                                    color: AppearanceService.colPrimary
                                                }
                                            }

                                            MouseArea {
                                                id: rndMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: AmbientService.nextLofi()
                                            }
                                        }
                                    }

                                    // Scrollable track list
                                    Rectangle {
                                        id: listContainer
                                        Layout.fillWidth: true
                                        implicitHeight: Math.min(140, Math.max(40, displayedTracks.length * 26 + 6))
                                        radius: 4
                                        color: Qt.alpha(AppearanceService.colSurfaceContainerLowest, 0.4)
                                        border.width: 1
                                        border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.2)
                                        clip: true

                                        readonly property var displayedTracks: {
                                            const raw = AmbientService.lofiCatalog || [];
                                            const q = (trackRow.localLofiSearch.trim() || searchInput.text.trim()).toLowerCase();
                                            if (!q) return raw;
                                            return raw.filter(item => item.title && item.title.toLowerCase().includes(q));
                                        }

                                        ListView {
                                            id: lofiList
                                            anchors.fill: parent
                                            anchors.margins: 2
                                            model: listContainer.displayedTracks
                                            boundsBehavior: Flickable.StopAtBounds
                                            clip: true

                                            ScrollBar.vertical: ScrollBar {
                                                active: true
                                                policy: ScrollBar.AsNeeded
                                                width: 4
                                            }

                                            delegate: Rectangle {
                                                id: trackItem
                                                required property var modelData
                                                required property int index
                                                width: lofiList.width - 6
                                                implicitHeight: 24
                                                radius: 4

                                                readonly property bool isPlayingThis: {
                                                    if (AmbientService.lofiTrack && modelData.title) {
                                                        return AmbientService.lofiTrack.toLowerCase() === modelData.title.toLowerCase();
                                                    }
                                                    return false;
                                                }

                                                color: isPlayingThis
                                                    ? Qt.alpha(AppearanceService.colPrimary, 0.2)
                                                    : (itemHover.containsMouse ? Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.6) : "transparent")
                                                border.width: isPlayingThis ? 1 : 0
                                                border.color: Qt.alpha(AppearanceService.colPrimary, 0.4)

                                                RowLayout {
                                                    anchors.fill: parent
                                                    anchors.leftMargin: 6
                                                    anchors.rightMargin: 6
                                                    spacing: 6

                                                    MaterialSymbol {
                                                        text: trackItem.isPlayingThis ? "graphic_eq" : "play_arrow"
                                                        iconSize: 12
                                                        color: trackItem.isPlayingThis ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                                                    }

                                                    StyledText {
                                                        text: "#" + (modelData.index + 1)
                                                        font.family: root.jetbrainsFont
                                                        font.pixelSize: 10
                                                        color: trackItem.isPlayingThis ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                                                        Layout.preferredWidth: 26
                                                    }

                                                    StyledText {
                                                        text: modelData.title
                                                        font.family: root.jetbrainsFont
                                                        font.pixelSize: 11
                                                        font.weight: trackItem.isPlayingThis ? Font.DemiBold : Font.Normal
                                                        color: trackItem.isPlayingThis ? AppearanceService.colPrimary : AppearanceService.colOnSurface
                                                        elide: Text.ElideRight
                                                        Layout.fillWidth: true
                                                    }
                                                }

                                                MouseArea {
                                                    id: itemHover
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        AmbientService.selectLofi(modelData.index);
                                                    }
                                                }
                                            }

                                            Item {
                                                anchors.centerIn: parent
                                                visible: listContainer.displayedTracks.length === 0
                                                width: parent.width
                                                height: 40

                                                StyledText {
                                                    anchors.centerIn: parent
                                                    text: LocaleService.t("ambient.empty", "Nothing found")
                                                    font.family: root.jetbrainsFont
                                                    font.pixelSize: 11
                                                    color: AppearanceService.colOnSurfaceVariant
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
}
}
]
    }
}
