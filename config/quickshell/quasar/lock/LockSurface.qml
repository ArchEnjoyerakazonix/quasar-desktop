pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import QtMultimedia
import Quickshell
import Quickshell.Widgets
import Quickshell.Hyprland
import Quickshell.Services.UPower
import "../services"
import "../widgets"

/**
 * LockSurface.qml — High-fidelity, aesthetic lockscreen surface
 *
 * Implements:
 * 1. Live video loop, static wallpaper with blur/dim, or dynamic animated aurora glass mesh.
 * 2. Glancable typography with customizable clock styles, date, and personalized headline.
 * 3. Avatar, name and password field drawn straight on the wallpaper, with the
 *    CapsLock warning and PAM status beneath them.
 * 4. Interactive MPRIS media player card and quick system status/power controls.
 *
 * The chrome was taken out deliberately: what used to be a stack of framed
 * shapes down the middle of an empty wallpaper -- four status pills, a date
 * badge, a glass auth card, three filled button circles -- is now type and one
 * field. The only borders left are the field's hairline and the ring round the
 * avatar, and both of them carry the accent only while you are typing.
 */
Item {
    id: root

    required property var screenInfo

    property date currentTime: new Date()
    property bool showPassword: false
    property bool isCapsLock: false

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.currentTime = new Date()
    }

    // =========================================================================
    // Background Layer
    // =========================================================================

    // 1. Static Image Wallpaper
    Image {
        id: bgImage
        anchors.fill: parent
        visible: LockscreenService.wallpaperType === "image"

        // `visible: false` does not stop an Image from loading, so a lock
        // wallpaper pointing at a video (the same path the video player uses)
        // was handed to the image decoder anyway and logged "Unsupported image
        // format" on every start. Hand it nothing instead.
        readonly property bool pathIsVideo: {
            const p = String(LockscreenService.wallpaperPath || "").toLowerCase();
            return p.endsWith(".mp4") || p.endsWith(".mkv") || p.endsWith(".webm")
                || p.endsWith(".mov") || p.endsWith(".avi");
        }

        source: (LockscreenService.wallpaperPath && !bgImage.pathIsVideo)
            ? ("file://" + LockscreenService.wallpaperPath) : ""
        fillMode: Image.PreserveAspectCrop
        cache: true
        asynchronous: true
    }

    // Optional Blur for Static Image
    MultiEffect {
        anchors.fill: parent
        source: bgImage
        visible: LockscreenService.wallpaperType === "image" && LockscreenService.wallpaperBlur > 0
        blurEnabled: true
        blur: Math.min(1.0, LockscreenService.wallpaperBlur / 50.0)
        blurMax: 64
    }

    // 2. Live Video Wallpaper (QtMultimedia)
    MediaPlayer {
        id: videoPlayer
        source: (LockscreenService.wallpaperType === "video" && LockscreenService.wallpaperPath)
            ? ("file://" + LockscreenService.wallpaperPath) : ""
        loops: MediaPlayer.Infinite
        audioOutput: null
        videoOutput: videoOutputComponent
        Component.onCompleted: {
            if (LockscreenService.wallpaperType === "video") play();
        }
    }

    VideoOutput {
        id: videoOutputComponent
        anchors.fill: parent
        visible: LockscreenService.wallpaperType === "video"
        fillMode: VideoOutput.PreserveAspectCrop
    }

    // 3. Dynamic Animated Aurora Glass Mesh
    Rectangle {
        id: auroraCanvas
        anchors.fill: parent
        visible: LockscreenService.wallpaperType === "aurora"
        color: "#08090d"

        Item {
            anchors.fill: parent

            // Aurora Orb 1 (Apple Blue / Accent)
            Rectangle {
                width: 600; height: 600; radius: 300
                color: AppearanceService.colPrimary
                opacity: 0.28
                x: parent.width * 0.2 + Math.sin(orbAnim.phase) * 120
                y: parent.height * 0.15 + Math.cos(orbAnim.phase * 0.8) * 80
            }

            // Aurora Orb 2 (Deep Violet / Indigo)
            Rectangle {
                width: 700; height: 700; radius: 350
                color: "#7C3AED"
                opacity: 0.22
                x: parent.width * 0.55 + Math.cos(orbAnim.phase * 0.7) * 140
                y: parent.height * 0.35 + Math.sin(orbAnim.phase * 0.9) * 100
            }

            // Aurora Orb 3 (Cyan / Sky)
            Rectangle {
                width: 550; height: 550; radius: 275
                color: "#06B6D4"
                opacity: 0.20
                x: parent.width * 0.35 + Math.sin(orbAnim.phase * 1.1) * 110
                y: parent.height * 0.6 + Math.cos(orbAnim.phase * 0.6) * 90
            }

            // Aurora Orb 4 (Rose / Amber Accent)
            Rectangle {
                width: 500; height: 500; radius: 250
                color: "#F43F5E"
                opacity: 0.18
                x: parent.width * 0.7 + Math.sin(orbAnim.phase * 0.5) * 130
                y: parent.height * 0.2 + Math.cos(orbAnim.phase * 1.2) * 100
            }

            MultiEffect {
                anchors.fill: parent
                blurEnabled: true
                blur: 1.0
                blurMax: 80
            }

            NumberAnimation {
                id: orbAnim
                property real phase: 0.0
                target: orbAnim
                property: "phase"
                from: 0.0
                to: 6.283185
                duration: 24000
                loops: Animation.Infinite
                running: root.visible && LockscreenService.wallpaperType === "aurora"
            }
        }
    }

    // Scrim / Dimming Overlay
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: Math.max(0.15, LockscreenService.wallpaperDim / 100.0)
    }

    // Global Click-To-Focus Forwarder
    MouseArea {
        anchors.fill: parent
        onClicked: passwordInput.forceActiveFocus()
    }

    // =========================================================================
    // Top strip — a glance, not a toolbar.
    //
    // This used to be four pills: hostname, keyboard layout, network, battery,
    // each with its own fill and hairline. Four framed capsules on an otherwise
    // empty wallpaper is a toolbar, and a lock screen has nothing to do. The
    // same facts are now set in quiet type with no chrome at all, and the only
    // interactive one -- the layout, which you may need to switch before typing
    // a password -- lights up when the pointer finds it.
    // =========================================================================
    RowLayout {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 28
        anchors.rightMargin: 36
        spacing: 22
        visible: LockscreenService.showStatusPills

        // Keyboard layout
        RowLayout {
            spacing: 6
            opacity: layoutMouse.containsMouse ? 1.0 : 0.55
            Behavior on opacity { NumberAnimation { duration: 120 } }

            MaterialSymbol {
                iconSize: 14
                text: "keyboard"
                color: layoutMouse.containsMouse ? AppearanceService.colPrimary : "#FFFFFF"
            }

            Text {
                text: LockscreenService.activeLayoutCode
                color: layoutMouse.containsMouse ? AppearanceService.colPrimary : "#FFFFFF"
                font.family: AppearanceService.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
            }

            MouseArea {
                id: layoutMouse
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: LockscreenService.cycleLayout()
            }
        }

        // Network
        RowLayout {
            spacing: 6
            opacity: 0.55

            MaterialSymbol {
                iconSize: 15
                // The property this used to read, NetworkService.isWifiEnabled,
                // does not exist -- the service calls it `wifiEnabled` -- so the
                // test was always undefined and the lock screen showed a
                // crossed-out radio and the word "Offline" while connected.
                text: NetworkService.isEthernetConnected ? "lan"
                    : (NetworkService.activeSsid.length > 0 ? "wifi"
                        : (NetworkService.wifiEnabled ? "wifi_find" : "wifi_off"))
                color: "#FFFFFF"
            }

            Text {
                text: NetworkService.isEthernetConnected ? "Ethernet"
                    : (NetworkService.activeSsid || qsTr("Offline"))
                color: "#FFFFFF"
                font.family: AppearanceService.fontFamily
                font.pixelSize: 12
                Layout.maximumWidth: 140
                elide: Text.ElideRight
            }
        }

        // Battery
        RowLayout {
            spacing: 6
            visible: UPower.displayDevice.isPresent
            // Low battery is the one thing here worth raising your voice about.
            opacity: UPower.displayDevice.percentage < 0.2 ? 0.95 : 0.55

            MaterialSymbol {
                iconSize: 15
                text: UPower.displayDevice.state === UPowerDeviceState.Charging
                    ? "battery_charging_full" : "battery_full"
                color: UPower.displayDevice.percentage < 0.2 ? AppearanceService.colError : "#FFFFFF"
            }

            Text {
                text: Math.round(UPower.displayDevice.percentage * 100) + "%"
                color: UPower.displayDevice.percentage < 0.2 ? AppearanceService.colError : "#FFFFFF"
                font.family: AppearanceService.fontFamily
                font.pixelSize: 12
            }
        }
    }

    // =========================================================================
    // Center Content Container (Clock + Auth Card)
    // =========================================================================
    ColumnLayout {
        anchors.centerIn: parent
        // One clear break between "what time is it" and "who is typing".
        // 28 was tuned when a card sat below and needed room to breathe; with
        // the card gone it left a hole in the middle of the composition.
        spacing: 40
        width: Math.min(parent.width - 48, 480)

        // ---------------------------------------------------------------------
        // Glanceable Typography & Clock
        // ---------------------------------------------------------------------
        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 4

            // Time Renderers by Style
            Item {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: clockLoader.implicitWidth
                implicitHeight: clockLoader.implicitHeight

                Loader {
                    id: clockLoader
                    anchors.centerIn: parent
                    sourceComponent: {
                        switch (LockscreenService.clockStyle) {
                            case "bold": return boldClockComponent;
                            case "split": return splitClockComponent;
                            case "stacked": return stackedClockComponent;
                            default: return modernClockComponent;
                        }
                    }
                }

                Component {
                    id: modernClockComponent
                    Text {
                        text: Qt.formatDateTime(root.currentTime, LockscreenService.clockFormat === "24h" ? "HH:mm" : "hh:mm A")
                        color: "#FFFFFF"
                        font.pixelSize: LockscreenService.clockFontSize
                        font.weight: Font.Light
                        font.letterSpacing: -1
                        renderType: Text.NativeRendering
                    }
                }

                Component {
                    id: boldClockComponent
                    Text {
                        text: Qt.formatDateTime(root.currentTime, LockscreenService.clockFormat === "24h" ? "HH:mm" : "hh:mm")
                        color: "#FFFFFF"
                        font.pixelSize: LockscreenService.clockFontSize + 8
                        font.weight: Font.Black
                        font.letterSpacing: -2
                        renderType: Text.NativeRendering
                    }
                }

                Component {
                    id: splitClockComponent
                    RowLayout {
                        spacing: 2
                        Text {
                            text: Qt.formatDateTime(root.currentTime, "HH")
                            color: AppearanceService.colPrimary
                            font.pixelSize: LockscreenService.clockFontSize
                            font.weight: Font.Bold
                        }
                        Text {
                            text: ":"
                            color: Qt.rgba(1, 1, 1, 0.4)
                            font.pixelSize: LockscreenService.clockFontSize
                            font.weight: Font.Bold
                        }
                        Text {
                            text: Qt.formatDateTime(root.currentTime, "mm")
                            color: "#FFFFFF"
                            font.pixelSize: LockscreenService.clockFontSize
                            font.weight: Font.Bold
                        }
                    }
                }

                Component {
                    id: stackedClockComponent
                    ColumnLayout {
                        spacing: -16
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: Qt.formatDateTime(root.currentTime, "HH")
                            color: AppearanceService.colPrimary
                            font.pixelSize: LockscreenService.clockFontSize * 0.75
                            font.weight: Font.Black
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: Qt.formatDateTime(root.currentTime, "mm")
                            color: "#FFFFFF"
                            font.pixelSize: LockscreenService.clockFontSize * 0.75
                            font.weight: Font.Black
                        }
                    }
                }
            }

            // Date. A date is a caption under the clock, not a badge: the
            // capsule it used to sit in framed three words for no reason and
            // put a second hard edge directly under the largest type on screen.
            Text {
                id: dateText
                visible: LockscreenService.showDate
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 2
                text: Qt.formatDateTime(root.currentTime,
                                        LockscreenService.dateFormat === "full"
                                            ? "dddd, MMMM d" : "ddd, MMM d")
                color: Qt.rgba(1, 1, 1, 0.62)
                font.family: AppearanceService.fontFamily
                font.pixelSize: 14
                font.weight: Font.Normal
                font.letterSpacing: 0.3
            }

            // Personalized Headline / Greeting
            Text {
                visible: LockscreenService.showGreeting && LockscreenService.greetingText.length > 0
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 4
                text: {
                    let t = LockscreenService.greetingText;
                    return t.replace("{user}", LockscreenService.userDisplayName);
                }
                color: Qt.rgba(1, 1, 1, 0.45)
                font.family: AppearanceService.fontFamily
                font.pixelSize: 13
                font.weight: Font.Normal
            }
        }

        // ---------------------------------------------------------------------
        // Acrylic Glassmorphism Auth Card
        // ---------------------------------------------------------------------
        // The authentication column, with nothing drawn behind it.
        //
        // It used to sit inside a 360x220 glass card with its own fill and
        // hairline, stacked under a date badge and over a row of button
        // circles -- five framed shapes down the middle of an empty wallpaper.
        // The avatar, the name and the field are enough to read as a group;
        // the card only added an edge for the eye to trip over.
        Item {
            id: authCard
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 340
            implicitHeight: cardCol.implicitHeight

            // Shake Animation on Authentication Failure
            transform: Translate {
                id: shakeTranslate
                x: 0
            }

            SequentialAnimation {
                id: shakeAnimation
                running: LockscreenService.authFailedShake
                loops: 1
                NumberAnimation { target: shakeTranslate; property: "x"; to: -14; duration: 40; easing.type: Easing.OutQuad }
                NumberAnimation { target: shakeTranslate; property: "x"; to: 14; duration: 50; easing.type: Easing.InOutQuad }
                NumberAnimation { target: shakeTranslate; property: "x"; to: -10; duration: 45; easing.type: Easing.InOutQuad }
                NumberAnimation { target: shakeTranslate; property: "x"; to: 10; duration: 45; easing.type: Easing.InOutQuad }
                NumberAnimation { target: shakeTranslate; property: "x"; to: -4; duration: 40; easing.type: Easing.InOutQuad }
                NumberAnimation { target: shakeTranslate; property: "x"; to: 0; duration: 40; easing.type: Easing.OutQuad }
            }

            ColumnLayout {
                id: cardCol
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 12

                // User avatar
                Item {
                    Layout.alignment: Qt.AlignHCenter
                    width: 70
                    height: 70

                    // A single hairline, and it only carries the accent while
                    // you are typing. The ring used to breathe in and out for
                    // ever: motion with nothing to say, on the one screen where
                    // the user is waiting rather than working.
                    Rectangle {
                        anchors.centerIn: parent
                        width: 70
                        height: 70
                        radius: LockscreenService.avatarShape === "circle" ? 35
                              : (LockscreenService.avatarShape === "squircle" ? 22 : 14)
                        color: "transparent"
                        border.width: 1
                        border.color: passwordInput.activeFocus
                            ? Qt.alpha(AppearanceService.colPrimary, 0.9)
                            : Qt.rgba(1, 1, 1, 0.22)
                        Behavior on border.color { ColorAnimation { duration: 160 } }
                    }

                    // Avatar Base Container
                    Rectangle {
                        anchors.centerIn: parent
                        width: 64
                        height: 64
                        radius: LockscreenService.avatarShape === "circle" ? 32
                              : (LockscreenService.avatarShape === "squircle" ? 20 : 12)
                        color: Qt.rgba(1, 1, 1, 0.08)
                        clip: true

                        Image {
                            anchors.fill: parent
                            visible: LockscreenService.userAvatarPath && LockscreenService.userAvatarPath.length > 0
                            source: LockscreenService.userAvatarPath ? ("file://" + LockscreenService.userAvatarPath) : ""
                            fillMode: Image.PreserveAspectCrop
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !LockscreenService.userAvatarPath || LockscreenService.userAvatarPath.length === 0
                            text: (LockscreenService.userDisplayName.charAt(0) || "A").toUpperCase()
                            color: Qt.rgba(1, 1, 1, 0.9)
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 24
                            font.weight: Font.Medium
                        }
                    }
                }

                // Display Name
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: LockscreenService.userDisplayName || Quickshell.env("USER")
                    color: Qt.rgba(1, 1, 1, 0.88)
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 14
                    font.weight: Font.Medium
                }

                // Password Input Field
                Rectangle {
                    id: inputContainer
                    Layout.fillWidth: true
                    height: 46
                    radius: 23
                    color: Qt.rgba(1, 1, 1, 0.07)
                    // One hairline either way. Doubling the border on focus
                    // made the field jump a pixel and shout at the only person
                    // already looking at it.
                    border.color: passwordInput.activeFocus
                        ? Qt.alpha(AppearanceService.colPrimary, 0.8)
                        : Qt.rgba(1, 1, 1, 0.16)
                    border.width: 1
                    Behavior on border.color { ColorAnimation { duration: 160 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 6
                        spacing: 8

                        MaterialSymbol {
                            iconSize: 18
                            text: "lock"
                            color: passwordInput.activeFocus ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                        }

                        TextInput {
                            id: passwordInput
                            Layout.fillWidth: true
                            echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                            passwordCharacter: "•"
                            color: "#FFFFFF"
                            font.pixelSize: 15
                            focus: true
                            clip: true

                            Text {
                                anchors.fill: parent
                                visible: !passwordInput.text && !passwordInput.inputMethodComposing
                                text: "Enter password..."
                                color: Qt.rgba(1, 1, 1, 0.40)
                                font.pixelSize: 14
                                verticalAlignment: Text.AlignVCenter
                            }

                            Keys.onPressed: event => {
                                // Detect CapsLock
                                if (event.key === Qt.Key_CapsLock) {
                                    root.isCapsLock = !root.isCapsLock;
                                }
                                if (event.modifiers & Qt.ShiftModifier) {
                                    // shift modifier active
                                }
                            }

                            onAccepted: {
                                if (passwordInput.text.length > 0) {
                                    LockscreenService.tryAuthenticate(passwordInput.text);
                                }
                            }
                        }

                        // Toggle Password Visibility Eye
                        RippleButton {
                            implicitWidth: 32
                            implicitHeight: 32
                            buttonRadius: 16
                            colBackground: "transparent"
                            colBackgroundHover: Qt.rgba(1, 1, 1, 0.12)
                            onClicked: root.showPassword = !root.showPassword

                            MaterialSymbol {
                                anchors.centerIn: parent
                                iconSize: 16
                                text: root.showPassword ? "visibility_off" : "visibility"
                                color: AppearanceService.colOnSurfaceVariant
                            }
                        }

                        // Submit Arrow Button
                        RippleButton {
                            implicitWidth: 34
                            implicitHeight: 34
                            buttonRadius: 17
                            colBackground: passwordInput.text.length > 0 ? AppearanceService.colPrimary : Qt.rgba(1, 1, 1, 0.12)
                            colBackgroundHover: passwordInput.text.length > 0 ? Qt.lighter(AppearanceService.colPrimary, 1.15) : Qt.rgba(1, 1, 1, 0.20)
                            enabled: !LockscreenService.authenticating
                            onClicked: {
                                if (passwordInput.text.length > 0) {
                                    LockscreenService.tryAuthenticate(passwordInput.text);
                                }
                            }

                            MaterialSymbol {
                                anchors.centerIn: parent
                                iconSize: 18
                                text: "arrow_forward"
                                color: passwordInput.text.length > 0 ? AppearanceService.colOnPrimary : Qt.rgba(1, 1, 1, 0.4)
                            }
                        }
                    }
                }

                // CapsLock Warning Badge
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.isCapsLock && LockscreenService.showCapsLockWarning
                    spacing: 6

                    MaterialSymbol {
                        iconSize: 14
                        text: "keyboard_capslock"
                        color: "#F59E0B"
                    }

                    Text {
                        text: "Caps Lock is ON"
                        color: "#F59E0B"
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                }

                // Authenticating Spinner / Error Status
                Item {
                    Layout.fillWidth: true
                    height: 20

                    // Authenticating Spinner
                    RowLayout {
                        anchors.centerIn: parent
                        visible: LockscreenService.authenticating
                        spacing: 8

                        Text {
                            text: "Authenticating..."
                            color: Qt.rgba(1, 1, 1, 0.7)
                            font.pixelSize: 12
                        }
                    }

                    // Auth Error Message
                    Text {
                        anchors.centerIn: parent
                        visible: !LockscreenService.authenticating && LockscreenService.authError.length > 0
                        text: LockscreenService.authError
                        color: "#EF4444"
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }
                }
            }
        }
    }

    // Clear password input on auth failure
    Connections {
        target: LockscreenService
        function onAuthFailedShakeChanged() {
            if (LockscreenService.authFailedShake) {
                passwordInput.text = "";
                passwordInput.forceActiveFocus();
            }
        }
    }

    // Auto-focus password input when surface becomes visible
    onVisibleChanged: {
        if (visible) {
            passwordInput.text = "";
            passwordInput.forceActiveFocus();
        }
    }

    // =========================================================================
    // Bottom Section: Media Player Card & Power Controls
    // =========================================================================
    RowLayout {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottomMargin: 28
        anchors.leftMargin: 36
        anchors.rightMargin: 36
        spacing: 16

        // MPRIS Media Card (Bottom-Left)
        Rectangle {
            visible: LockscreenService.showMedia && MprisService.hasPlayer
            implicitHeight: 52
            implicitWidth: mediaRow.implicitWidth + 24
            radius: 26
            color: Qt.rgba(0.08, 0.09, 0.13, 0.65)
            border.color: Qt.rgba(1, 1, 1, 0.12)
            border.width: 1

            RowLayout {
                id: mediaRow
                anchors.centerIn: parent
                spacing: 12

                // Album Art
                Rectangle {
                    width: 36; height: 36; radius: 18
                    color: Qt.rgba(1, 1, 1, 0.1)
                    clip: true

                    Image {
                        anchors.fill: parent
                        visible: MprisService.trackArtUrl && MprisService.trackArtUrl.length > 0
                        source: MprisService.trackArtUrl
                        fillMode: Image.PreserveAspectCrop
                    }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        visible: !MprisService.trackArtUrl || MprisService.trackArtUrl.length === 0
                        iconSize: 18
                        text: "music_note"
                        color: AppearanceService.colPrimary
                    }
                }

                // Track Info
                ColumnLayout {
                    spacing: 1
                    Layout.maximumWidth: 160

                    Text {
                        text: MprisService.trackTitle || "No Track"
                        color: "#FFFFFF"
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: MprisService.trackArtist || "Unknown Artist"
                        color: Qt.rgba(1, 1, 1, 0.6)
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                // Media Controls
                RowLayout {
                    spacing: 4

                    RippleButton {
                        implicitWidth: 30; implicitHeight: 30; buttonRadius: 15
                        colBackground: "transparent"
                        colBackgroundHover: Qt.rgba(1, 1, 1, 0.12)
                        onClicked: MprisService.previous()
                        MaterialSymbol { anchors.centerIn: parent; iconSize: 16; text: "skip_previous"; color: "#FFFFFF" }
                    }

                    RippleButton {
                        implicitWidth: 32; implicitHeight: 32; buttonRadius: 16
                        colBackground: AppearanceService.colPrimary
                        colBackgroundHover: Qt.lighter(AppearanceService.colPrimary, 1.15)
                        onClicked: MprisService.playPause()
                        MaterialSymbol { anchors.centerIn: parent; iconSize: 16; text: MprisService.isPlaying ? "pause" : "play_arrow"; color: AppearanceService.colOnPrimary }
                    }

                    RippleButton {
                        implicitWidth: 30; implicitHeight: 30; buttonRadius: 15
                        colBackground: "transparent"
                        colBackgroundHover: Qt.rgba(1, 1, 1, 0.12)
                        onClicked: MprisService.next()
                        MaterialSymbol { anchors.centerIn: parent; iconSize: 16; text: "skip_next"; color: "#FFFFFF" }
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        // Power actions.
        //
        // Three filled circles parked in the corner read as a control panel;
        // these are things you touch once a week. They are bare glyphs until
        // the pointer arrives, and only then does a target appear under it.
        // Shutdown takes the accent's error colour on hover, because it is the
        // one of the three you cannot take back.
        RowLayout {
            visible: LockscreenService.showPowerButtons
            spacing: 4

            Repeater {
                model: [
                    { glyph: "bedtime",             cmd: "suspend",  danger: false },
                    { glyph: "restart_alt",         cmd: "reboot",   danger: false },
                    { glyph: "power_settings_new",  cmd: "poweroff", danger: true }
                ]

                delegate: Rectangle {
                    id: powerBtn

                    required property var modelData

                    implicitWidth: 38
                    implicitHeight: 38
                    radius: 19
                    color: powerHover.hovered
                        ? (powerBtn.modelData.danger
                            ? Qt.alpha(AppearanceService.colError, 0.18)
                            : Qt.rgba(1, 1, 1, 0.12))
                        : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }

                    MaterialSymbol {
                        anchors.centerIn: parent
                        iconSize: 17
                        text: powerBtn.modelData.glyph
                        color: powerHover.hovered
                            ? (powerBtn.modelData.danger ? AppearanceService.colError : "#FFFFFF")
                            : Qt.rgba(1, 1, 1, 0.5)
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }

                    HoverHandler { id: powerHover }
                    TapHandler {
                        onTapped: Quickshell.execDetached(["systemctl", powerBtn.modelData.cmd])
                    }
                }
            }
        }
    }
}
