pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

ColumnLayout {
    id: root

    Layout.fillWidth: true
    spacing: 8

    // ── Helper Title & Artist Formatters ──────────────────────────────────────
    readonly property string displayTitle: {
        const raw = MprisService.trackTitle || "";
        if (!raw || raw === "No Media Playing") return LocaleService.t("media.no_media", "No Media Playing");
        // Clean filename patterns like Chapter_543.mp3 -> Chapter / Глава / 第 543
        const m = raw.match(/^[Cc]hapter_(\d+)\.mp3$/i);
        if (m) return LocaleService.t("audiobook.bar_chapter", "Ch. ") + parseInt(m[1]);
        return raw;
    }

    readonly property bool isAudiobookTrack: (typeof AudiobookService !== "undefined" && MprisService.activePlayer && MprisService.activePlayer.toLowerCase().indexOf("bookd") !== -1)

    readonly property string displayArtist: {
        const raw = MprisService.trackArtist || "";
        if (!raw || raw === "Unknown Artist") {
            if (root.isAudiobookTrack) return LocaleService.t("audiobook.book_subtitle", "Reverend Insanity • Audiobook");
            return (MprisService.activePlayer || LocaleService.t("media.player", "Media Player")).replace(/^Mozilla\s+/i, "");
        }
        return raw;
    }

    readonly property real currentPosition: (root.isAudiobookTrack && typeof AudiobookService !== "undefined" && AudiobookService.position > 0)
        ? AudiobookService.position
        : MprisService.position

    readonly property real totalLength: (root.isAudiobookTrack && typeof AudiobookService !== "undefined" && AudiobookService.duration > 0)
        ? AudiobookService.duration
        : MprisService.length

    readonly property real progress: root.totalLength > 0
        ? Math.max(0, Math.min(1, root.currentPosition / root.totalLength))
        : 0

    // ── Внешний заголовок секции (как в Web) ──────────────────────────────
    RowLayout {
        Layout.fillWidth: true

        Text {
            Layout.fillWidth: true
            text: "Media Player"
            font.family: AppearanceService.fontFamily
            font.pixelSize: 13
            font.weight: Font.DemiBold
            color: AppearanceService.colOnSurface
        }

        // Переключатель активного источника звука (Zen, Spotify, bookd), если запущено несколько
        Rectangle {
            visible: MprisService.availablePlayers.length > 1
            implicitHeight: 20
            implicitWidth: playerBadgeRow.implicitWidth + 14
            radius: 10
            color: playerBadgeHover.hovered ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)

            RowLayout {
                id: playerBadgeRow
                anchors.centerIn: parent
                spacing: 4

                MaterialSymbol {
                    text: "swap_horiz"
                    iconSize: 12
                    color: AppearanceService.colPrimary
                }

                Text {
                    text: (MprisService.activePlayer || "Media").replace(/^Mozilla\s+/i, "")
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    color: AppearanceService.colOnSurface
                }
            }

            HoverHandler { id: playerBadgeHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: MprisService.cyclePlayer() }
        }
    }

    // ── Тело карточки ─────────────────────────────────────────────────────
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 122
        radius: AppearanceService.isLiquidGlass ? 20 : 16
        clip: true
        antialiasing: true
        color: AppearanceService.isLiquidGlass ? AppearanceService.glassCardFill : AppearanceService.colSurfaceContainerHigh
        border.width: 1
        border.color: AppearanceService.isLiquidGlass ? AppearanceService.glassRimSoft : Qt.rgba(1, 1, 1, 0.06)

        LiquidGlassOverlay {
            radius: parent.radius
            sheenOpacity: 0.12
            showBorder: false
        }

        // ── Background Cover Art Blur & Gradient ──────────────────────────────────
        Image {
            anchors.fill: parent
            source: MprisService.trackArtUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            sourceSize.width: 420
            opacity: 0.12
            visible: status === Image.Ready && MprisService.trackArtUrl.length > 0
        }

        // ── Main Layout ───────────────────────────────────────────────────────────
        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.topMargin: 8
            anchors.bottomMargin: 8
            spacing: 3

        // Upper row: Cover Art + Info + Player Badge
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // Album Cover Thumbnail with Glow
            Rectangle {
                id: coverContainer
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                Layout.alignment: Qt.AlignVCenter
                radius: 8
                clip: true
                readonly property bool hasValidCover: coverImg.status === Image.Ready && MprisService.trackArtUrl.length > 0
                color: hasValidCover ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                border.width: hasValidCover ? 1 : 0
                border.color: MprisService.isPlaying ? AppearanceService.colPrimary : Qt.rgba(255, 255, 255, 0.12)

                Image {
                    id: coverImg
                    anchors.fill: parent
                    source: MprisService.trackArtUrl
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    sourceSize.width: 100
                    visible: status === Image.Ready && MprisService.trackArtUrl.length > 0
                }

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: root.isAudiobookTrack ? "headphones" : "music_note"
                    iconSize: 20
                    color: AppearanceService.colPrimary
                    visible: !coverContainer.hasValidCover
                }
            }

            // Track & Artist Typography
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: root.displayArtist
                    elide: Text.ElideRight
                    font.pixelSize: 10
                    font.family: AppearanceService.fontFamily
                    color: Qt.rgba(255, 255, 255, 0.65)
                }

                Text {
                    Layout.fillWidth: true
                    text: root.displayTitle
                    elide: Text.ElideRight
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    font.family: AppearanceService.fontFamily
                    color: "#ffffff"
                }
            }

            // Live Mini-Equalizer Spectrum
            AudioVisualizer {
                Layout.alignment: Qt.AlignVCenter
                active: MprisService.isPlaying || (typeof AudiobookService !== "undefined" && AudiobookService.isPlaying && root.isAudiobookTrack)
                barColor: AppearanceService.colPrimary
                maxHeight: 15
                barWidth: 3
                barSpacing: 2
            }
        }

        // Middle: Interactive Scrubber Progress Bar + Time Readouts
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            // Interactive Progress Bar
            Item {
                Layout.fillWidth: true
                implicitHeight: 10

                // Background track
                Rectangle {
                    id: progressTrack
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: scrubberMouse.containsMouse || scrubberMouse.pressed ? 5 : 3
                    radius: height / 2
                    color: Qt.rgba(255, 255, 255, 0.18)
                    Behavior on height { NumberAnimation { duration: 100 } }

                    // Active fill
                    Rectangle {
                        width: parent.width * root.progress
                        height: parent.height
                        radius: parent.radius
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: AppearanceService.colPrimary }
                            GradientStop { position: 1.0; color: AppearanceService.colSecondary }
                        }
                    }

                    // Scrubber knob handle
                    Rectangle {
                        visible: scrubberMouse.containsMouse || scrubberMouse.pressed
                        x: Math.max(0, Math.min(parent.width - width, parent.width * root.progress - width / 2))
                        anchors.verticalCenter: parent.verticalCenter
                        width: 8
                        height: 8
                        radius: 4
                        color: "#ffffff"
                        border.width: 2
                        border.color: AppearanceService.colPrimary
                    }
                }

                MouseArea {
                    id: scrubberMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    preventStealing: true

                    function handleSeek(mouse: var) {
                        if (root.totalLength <= 0) return;
                        const pct = Math.max(0.0, Math.min(1.0, mouse.x / width));
                        const targetSec = pct * root.totalLength;
                        if (root.isAudiobookTrack) {
                            AudiobookService.seek(targetSec.toFixed(1));
                        } else {
                            MprisService.seek(targetSec);
                        }
                    }

                    onClicked: (mouse) => handleSeek(mouse)
                    onPositionChanged: (mouse) => {
                        if (pressed) handleSeek(mouse);
                    }
                }
            }

            // Timestamps
            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: root.clock(root.currentPosition)
                    font.pixelSize: 9
                    font.family: AppearanceService.fontFamilyMono
                    color: Qt.rgba(255, 255, 255, 0.65)
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: root.clock(root.totalLength)
                    font.pixelSize: 9
                    font.family: AppearanceService.fontFamilyMono
                    color: Qt.rgba(255, 255, 255, 0.65)
                }
            }
        }

        // Bottom: Media Controls Row (Prev, -10s, Play/Pause, +30s, Next)
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            Layout.alignment: Qt.AlignVCenter
            spacing: 10

            Item { Layout.fillWidth: true }

            // Previous Track Button
            Rectangle {
                implicitWidth: 26
                implicitHeight: 26
                radius: 13
                color: prevHover.hovered ? Qt.rgba(255, 255, 255, 0.15) : "transparent"
                opacity: (MprisService.canGoPrevious || root.isAudiobookTrack) ? 1 : 0.35

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "skip_previous"
                    iconSize: 16
                    color: "#ffffff"
                }

                HoverHandler { id: prevHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    enabled: MprisService.canGoPrevious || root.isAudiobookTrack
                    onTapped: {
                        if (root.isAudiobookTrack) {
                            AudiobookService.prevChapter();
                        } else {
                            MprisService.previous();
                        }
                    }
                }
                Behavior on color { ColorAnimation { duration: 100 } }
            }

            // Rewind -10s Button
            Rectangle {
                implicitWidth: 26
                implicitHeight: 26
                radius: 13
                color: rwdHover.hovered ? Qt.rgba(255, 255, 255, 0.15) : "transparent"

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "replay_10"
                    iconSize: 15
                    color: AppearanceService.colOnSurface
                }

                HoverHandler { id: rwdHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: root.seekOffset(-10)
                }
                Behavior on color { ColorAnimation { duration: 100 } }
            }

            // Central Play / Pause Button (Hero Circle)
            Rectangle {
                implicitWidth: 30
                implicitHeight: 30
                radius: 15
                color: playHover.hovered ? AppearanceService.colSecondary : AppearanceService.colPrimary
                scale: playTap.pressed ? 0.92 : (playHover.hovered ? 1.06 : 1.0)
                Behavior on scale { NumberAnimation { duration: 100 } }
                Behavior on color { ColorAnimation { duration: 120 } }

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: (MprisService.isPlaying || (typeof AudiobookService !== "undefined" && AudiobookService.isPlaying && root.isAudiobookTrack)) ? "pause" : "play_arrow"
                    iconSize: 17
                    color: AppearanceService.colBackground
                }

                HoverHandler { id: playHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    id: playTap
                    onTapped: {
                        if (root.isAudiobookTrack) {
                            AudiobookService.togglePlay();
                        } else {
                            MprisService.playPause();
                        }
                    }
                }
            }

            // Fast Forward +30s Button
            Rectangle {
                implicitWidth: 26
                implicitHeight: 26
                radius: 13
                color: fwdHover.hovered ? Qt.rgba(255, 255, 255, 0.15) : "transparent"

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "forward_30"
                    iconSize: 15
                    color: AppearanceService.colOnSurface
                }

                HoverHandler { id: fwdHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: root.seekOffset(30)
                }
                Behavior on color { ColorAnimation { duration: 100 } }
            }

            // Next Track Button
            Rectangle {
                implicitWidth: 26
                implicitHeight: 26
                radius: 13
                color: nextHover.hovered ? Qt.rgba(255, 255, 255, 0.15) : "transparent"
                opacity: (MprisService.canGoNext || root.isAudiobookTrack) ? 1 : 0.35

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "skip_next"
                    iconSize: 16
                    color: "#ffffff"
                }

                HoverHandler { id: nextHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    enabled: MprisService.canGoNext || root.isAudiobookTrack
                    onTapped: {
                        if (root.isAudiobookTrack) {
                            AudiobookService.nextChapter();
                        } else {
                            MprisService.next();
                        }
                    }
                }
                Behavior on color { ColorAnimation { duration: 100 } }
            }

            Item { Layout.fillWidth: true }
        }
    }
}

    // ── Helper Transport Methods ──────────────────────────────────────────────
    function seekOffset(seconds: real): void {
        if (root.isAudiobookTrack) {
            AudiobookService.seek(seconds > 0 ? ("+" + seconds) : seconds.toString());
        } else {
            MprisService.seekRelative(seconds);
        }
    }

    function clock(seconds: real): string {
        const total = Math.max(0, Math.floor(seconds || 0));
        const m = Math.floor(total / 60);
        const s = total % 60;
        return m + ":" + (s < 10 ? "0" : "") + s;
    }
}
