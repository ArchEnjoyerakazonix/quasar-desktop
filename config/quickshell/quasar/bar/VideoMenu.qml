pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../services"
import "../widgets"

/**
 * VideoMenu.qml — Quasar Video bar widget & Continue Watching popup.
 *
 * Reads ~/.local/share/Quasar/quasar-video/state.json directly via FileView
 * (zero polling, zero extra background daemon) and adapts automatically to
 * Default and Liquid Glass themes.
 */
BarTextButton {
    id: root

    required property string screenName
    readonly property string menuId: "video"
    readonly property bool menuOpen: root.visible && MenuBarService.isOpen(root.menuId, root.screenName)

    property string lastVideoPath: ""
    property string lastVideoTitle: ""
    property string lastVideoFolder: ""
    property real lastPos: 0
    property real lastDuration: 0
    property int watchedCount: 0
    property int totalTrackedCount: 0
    property real playerSpeed: 1.0
    property int playerVolume: 100
    property var recentFolders: []

    readonly property real lastProgress: root.lastDuration > 0
        ? Math.max(0, Math.min(1, root.lastPos / root.lastDuration))
        : 0

    function baseName(path: string): string {
        if (!path) return "";
        const parts = path.split("/");
        const file = parts[parts.length - 1] || "";
        return file.replace(/\.(mp4|mkv|webm|mov|avi|mpeg|ogg)$/i, "");
    }

    function parentFolderName(path: string): string {
        if (!path) return "";
        const parts = path.split("/");
        if (parts.length < 2) return "";
        return parts[parts.length - 2] || "";
    }

    function formatTime(sec: real): string {
        const s = Math.max(0, Math.floor(sec || 0));
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const r = s % 60;
        const mm = m < 10 && h > 0 ? "0" + m : "" + m;
        const rr = r < 10 ? "0" + r : "" + r;
        return h > 0 ? (h + ":" + mm + ":" + rr) : (mm + ":" + rr);
    }

    function parseState(): void {
        try {
            const raw = stateFile.text();
            if (!raw || raw.trim().length === 0) return;
            const d = JSON.parse(raw);
            root.lastVideoPath = String(d.lastVideoPath || "");
            root.lastVideoTitle = root.baseName(root.lastVideoPath);
            root.lastVideoFolder = root.parentFolderName(root.lastVideoPath);
            root.playerSpeed = Number(d.speed) || 1.0;
            root.playerVolume = d.volume !== undefined ? Math.round(Number(d.volume)) : 100;
            root.recentFolders = Array.isArray(d.recentFolders) ? d.recentFolders.slice(0, 5) : [];

            const videos = d.videos || {};
            const info = root.lastVideoPath && videos[root.lastVideoPath] ? videos[root.lastVideoPath] : null;
            root.lastPos = info ? (Number(info.pos) || 0) : 0;
            root.lastDuration = info ? (Number(info.duration) || 0) : 0;

            let w = 0;
            let t = 0;
            const prefix = d.rootFolder ? String(d.rootFolder) : "";
            for (const k in videos) {
                if (prefix && k.indexOf(prefix) !== 0) continue;
                t++;
                if (videos[k] && videos[k].watched) w++;
            }
            root.watchedCount = w;
            root.totalTrackedCount = t;
        } catch (e) {
            console.warn("[VideoMenu] failed to parse state.json:", e);
        }
    }

    function launchVideo(targetPath: string): void {
        MenuBarService.closeAll();
        if (targetPath && targetPath.length > 0) {
            Quickshell.execDetached(["quasar-video", targetPath]);
        } else {
            Quickshell.execDetached(["quasar-video"]);
        }
    }

    FileView {
        id: stateFile
        path: Quickshell.env("HOME") + "/.local/share/Quasar/quasar-video/state.json"
        watchChanges: true
        preload: true
        onFileChanged: stateFile.reload()
        onTextChanged: root.parseState()
        Component.onCompleted: root.parseState()
    }

    title: LocaleService.t("video.bar_label", "Video")
    icon: "smart_display"
    widgetKey: "menu_video"
    active: root.menuOpen

    onClicked: {
        stateFile.reload();
        MenuBarService.click(root.menuId, root.screenName);
    }
    onContainsMouseChanged: {
        if (root.containsMouse)
            MenuBarService.hoverSwitch(root.menuId, root.screenName);
    }

    PopupCard {
        id: videoPopup
        anchorItem: root
        weldable: true
        open: root.menuOpen
        cardWidth: 376
        cardRadius: AppearanceService.isLiquidGlass ? 20 : 16
        cardPadding: 12
        contentSpacing: 10
        onDismissed: MenuBarService.close(root.menuId, root.screenName)

        content: [
            PopupHeader {
                icon: "smart_display"
                title: "Quasar Video"
                onCloseRequested: MenuBarService.closeAll()
            },

            // ── Continue Watching Hero Card ────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                visible: root.lastVideoPath.length > 0
                implicitHeight: heroCol.implicitHeight + 20
                radius: AppearanceService.isLiquidGlass ? 16 : 12
                color: AppearanceService.isLiquidGlass
                    ? AppearanceService.glassCardFill
                    : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.65)
                border.width: 1
                border.color: AppearanceService.isLiquidGlass
                    ? AppearanceService.glassRimSoft
                    : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)
                clip: true

                LiquidGlassOverlay {
                    radius: parent.radius
                    sheenOpacity: 0.14
                    showBorder: false
                }

                ColumnLayout {
                    id: heroCol
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        // Play circle
                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            radius: 19
                            color: resumeHover.hovered
                                ? Qt.lighter(AppearanceService.colPrimary, 1.12)
                                : AppearanceService.colPrimary

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "play_arrow"
                                iconSize: 22
                                color: AppearanceService.colOnPrimary
                            }

                            HoverHandler { id: resumeHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: root.launchVideo(root.lastVideoPath) }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                text: root.lastVideoTitle || "Last Video"
                                color: AppearanceService.colOnSurface
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.lastVideoFolder
                                color: AppearanceService.colOnSurfaceVariant
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 11
                                elide: Text.ElideRight
                            }
                        }
                    }

                    // Progress bar + time readout
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 5
                            radius: 2.5
                            color: Qt.alpha(AppearanceService.colOnSurface, 0.12)
                            clip: true

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: parent.width * root.lastProgress
                                radius: 2.5
                                color: AppearanceService.colPrimary
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: root.formatTime(root.lastPos) + " / " + root.formatTime(root.lastDuration)
                                color: AppearanceService.colOnSurfaceVariant
                                font.family: AppearanceService.fontFamilyMono
                                font.pixelSize: 10
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: Math.round(root.lastProgress * 100) + "%"
                                color: AppearanceService.colPrimary
                                font.family: AppearanceService.fontFamilyMono
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    z: -1
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.launchVideo(root.lastVideoPath)
                }
            },

            // ── Stats Pills Row ────────────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 14
                    color: AppearanceService.isLiquidGlass
                        ? AppearanceService.glassPillFill
                        : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.5)
                    border.width: 1
                    border.color: AppearanceService.isLiquidGlass
                        ? AppearanceService.glassRimSoft
                        : Qt.alpha(AppearanceService.colOutlineVariant, 0.2)

                    Text {
                        anchors.centerIn: parent
                        text: root.totalTrackedCount > 0
                            ? ("Watched " + root.watchedCount + "/" + root.totalTrackedCount)
                            : "No history"
                        color: AppearanceService.colOnSurface
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                }

                Rectangle {
                    implicitWidth: 68
                    implicitHeight: 28
                    radius: 14
                    color: AppearanceService.isLiquidGlass
                        ? AppearanceService.glassPillFill
                        : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.5)
                    border.width: 1
                    border.color: AppearanceService.isLiquidGlass
                        ? AppearanceService.glassRimSoft
                        : Qt.alpha(AppearanceService.colOutlineVariant, 0.2)

                    Text {
                        anchors.centerIn: parent
                        text: root.playerSpeed.toFixed(1) + "×"
                        color: AppearanceService.colOnSurface
                        font.family: AppearanceService.fontFamilyMono
                        font.pixelSize: 11
                    }
                }

                Rectangle {
                    implicitWidth: 68
                    implicitHeight: 28
                    radius: 14
                    color: AppearanceService.isLiquidGlass
                        ? AppearanceService.glassPillFill
                        : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.5)
                    border.width: 1
                    border.color: AppearanceService.isLiquidGlass
                        ? AppearanceService.glassRimSoft
                        : Qt.alpha(AppearanceService.colOutlineVariant, 0.2)

                    Text {
                        anchors.centerIn: parent
                        text: "Vol " + root.playerVolume + "%"
                        color: AppearanceService.colOnSurface
                        font.family: AppearanceService.fontFamilyMono
                        font.pixelSize: 11
                    }
                }
            },

            // ── Recent Courses / Folders ───────────────────────────────────
            Text {
                visible: root.recentFolders.length > 0
                text: "RECENT FOLDERS"
                color: AppearanceService.colOnSurfaceVariant
                font.family: AppearanceService.fontFamily
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 0.6
                Layout.leftMargin: 2
            },

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                visible: root.recentFolders.length > 0

                Repeater {
                    model: root.recentFolders

                    delegate: Rectangle {
                        id: folderRow
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 36
                        radius: AppearanceService.isLiquidGlass ? 12 : 8
                        color: fHover.hovered
                            ? (AppearanceService.isLiquidGlass
                                ? AppearanceService.glassCardHover
                                : Qt.alpha(AppearanceService.colPrimary, 0.14))
                            : (AppearanceService.isLiquidGlass
                                ? AppearanceService.glassCardFill
                                : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.35))
                        border.width: 1
                        border.color: AppearanceService.isLiquidGlass
                            ? AppearanceService.glassRimSoft
                            : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            MaterialSymbol {
                                text: "folder_open"
                                iconSize: 16
                                color: AppearanceService.colPrimary
                            }

                            Text {
                                Layout.fillWidth: true
                                text: folderRow.modelData.name || ""
                                color: AppearanceService.colOnSurface
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 12
                                elide: Text.ElideRight
                            }

                            Text {
                                text: (folderRow.modelData.videoCount || 0) + ""
                                color: AppearanceService.colOnSurfaceVariant
                                font.family: AppearanceService.fontFamilyMono
                                font.pixelSize: 10
                            }
                        }

                        HoverHandler { id: fHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.launchVideo(folderRow.modelData.path || "") }
                    }
                }
            },

            // ── Quick Action Buttons ───────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 32
                    radius: 16
                    color: openHover.hovered
                        ? Qt.alpha(AppearanceService.colPrimary, 0.28)
                        : Qt.alpha(AppearanceService.colPrimary, 0.18)
                    border.width: 1
                    border.color: Qt.alpha(AppearanceService.colPrimary, 0.45)

                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        MaterialSymbol {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "open_in_new"
                            iconSize: 14
                            color: AppearanceService.colOnSurface
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Open Player"
                            color: AppearanceService.colOnSurface
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }
                    }

                    HoverHandler { id: openHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.launchVideo("") }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 32
                    radius: 16
                    color: dlFolderHover.hovered
                        ? (AppearanceService.isLiquidGlass
                            ? AppearanceService.glassCardHover
                            : Qt.alpha(AppearanceService.colOnSurface, 0.14))
                        : (AppearanceService.isLiquidGlass
                            ? AppearanceService.glassPillFill
                            : Qt.alpha(AppearanceService.colOnSurface, 0.08))
                    border.width: 1
                    border.color: AppearanceService.isLiquidGlass
                        ? AppearanceService.glassRimSoft
                        : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        MaterialSymbol {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "video_library"
                            iconSize: 14
                            color: AppearanceService.colOnSurface
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Downloads"
                            color: AppearanceService.colOnSurface
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 12
                        }
                    }

                    HoverHandler { id: dlFolderHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.launchVideo(Quickshell.env("HOME") + "/Downloads") }
                }
            }
        ]
    }
}
