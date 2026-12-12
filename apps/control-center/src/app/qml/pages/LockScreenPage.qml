import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    readonly property bool usingShell: HyprlockConfigModel.engine === "quickshell"
    // Video and generated backdrops exist only in the shell's own lock surface.
    readonly property bool backdropIsShellOnly: HyprlockConfigModel.wallpaperType !== "image"

    Timer {
        id: clockTick
        interval: 1000
        running: true
        repeat: true
        property date now: new Date()
        onTriggered: now = new Date()
    }

    // -------------------------------------------------------------------------
    // Live preview
    // -------------------------------------------------------------------------
    SettingsGroup {
        title: qsTr("Preview")

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 236
            radius: Theme.radiusCard
            color: Theme.surfaceContainer
            clip: true

            Rectangle {
                id: stage
                anchors.fill: parent
                anchors.margins: 6
                radius: Theme.radiusCard - 2
                color: "#05070a"
                clip: true

                // Backdrop: the chosen picture, or a stand-in for the modes that
                // only the shell can draw.
                Image {
                    id: backdrop
                    anchors.fill: parent
                    visible: HyprlockConfigModel.wallpaperType === "image" && status === Image.Ready
                    source: HyprlockConfigModel.effectiveWallpaperPath.length > 0
                            ? "file://" + HyprlockConfigModel.effectiveWallpaperPath : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                }

                Rectangle {
                    anchors.fill: parent
                    visible: !backdrop.visible
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: Qt.rgba(0.04, 0.52, 1.0, 0.35) }
                        GradientStop { position: 0.5; color: Qt.rgba(0.48, 0.23, 0.93, 0.28) }
                        GradientStop { position: 1.0; color: "#05070a" }
                    }
                }

                // Blur is shown as a softening veil rather than a real blur pass:
                // the preview says how strong it is, the lock does the filtering.
                Rectangle {
                    anchors.fill: parent
                    color: "#0b1016"
                    opacity: HyprlockConfigModel.wallpaperBlur / 160.0
                }

                Rectangle {
                    anchors.fill: parent
                    color: "#000000"
                    opacity: HyprlockConfigModel.wallpaperDim / 100.0
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 3

                    // Clock, in the selected style.
                    Text {
                        visible: HyprlockConfigModel.showClock
                             && HyprlockConfigModel.clockStyle !== "split"
                             && HyprlockConfigModel.clockStyle !== "stacked"
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(clockTick.now,
                                                HyprlockConfigModel.clockFormat === "24h" ? "HH:mm" : "hh:mm AP")
                        color: "#FFFFFF"
                        font.pixelSize: Math.round(HyprlockConfigModel.clockFontSize * 0.45)
                        font.weight: HyprlockConfigModel.clockStyle === "bold" ? Font.Black : Font.Light
                        font.letterSpacing: HyprlockConfigModel.clockStyle === "bold" ? -1.5 : -0.5
                    }

                    RowLayout {
                        visible: HyprlockConfigModel.showClock && HyprlockConfigModel.clockStyle === "split"
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 2
                        Text {
                            text: Qt.formatDateTime(clockTick.now,
                                                    HyprlockConfigModel.clockFormat === "24h" ? "HH" : "hh")
                            color: "#FFFFFF"
                            font.pixelSize: Math.round(HyprlockConfigModel.clockFontSize * 0.45)
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: ":"
                            color: Theme.primary
                            font.pixelSize: Math.round(HyprlockConfigModel.clockFontSize * 0.45)
                            font.weight: Font.DemiBold
                        }
                        Text {
                            text: Qt.formatDateTime(clockTick.now, "mm")
                            color: Theme.primary
                            font.pixelSize: Math.round(HyprlockConfigModel.clockFontSize * 0.45)
                            font.weight: Font.DemiBold
                        }
                    }

                    ColumnLayout {
                        visible: HyprlockConfigModel.showClock && HyprlockConfigModel.clockStyle === "stacked"
                        Layout.alignment: Qt.AlignHCenter
                        spacing: -6
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: Qt.formatDateTime(clockTick.now,
                                                    HyprlockConfigModel.clockFormat === "24h" ? "HH" : "hh")
                            color: "#FFFFFF"
                            font.pixelSize: Math.round(HyprlockConfigModel.clockFontSize * 0.40)
                            font.weight: Font.Bold
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: Qt.formatDateTime(clockTick.now, "mm")
                            color: Qt.rgba(1, 1, 1, 0.7)
                            font.pixelSize: Math.round(HyprlockConfigModel.clockFontSize * 0.40)
                            font.weight: Font.Bold
                        }
                    }

                    Text {
                        visible: HyprlockConfigModel.showDate
                        Layout.alignment: Qt.AlignHCenter
                        text: Qt.formatDateTime(clockTick.now,
                                                HyprlockConfigModel.dateFormat === "full" ? "dddd, MMMM d" : "ddd, MMM d")
                        color: Qt.rgba(1, 1, 1, 0.75)
                        font.pixelSize: Theme.fsCaption
                    }

                    Text {
                        visible: HyprlockConfigModel.showGreeting
                        Layout.alignment: Qt.AlignHCenter
                        text: HyprlockConfigModel.greetingPreview()
                        color: Qt.rgba(1, 1, 1, 0.6)
                        font.pixelSize: Theme.fsSmall
                    }

                    Item { implicitHeight: 6 }

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 40
                        implicitHeight: 40
                        radius: HyprlockConfigModel.avatarShape === "circle" ? 20
                              : HyprlockConfigModel.avatarShape === "squircle" ? 12 : 8
                        color: Theme.primary
                        border.color: Qt.rgba(1, 1, 1, 0.6)
                        border.width: 1
                        clip: true

                        Image {
                            anchors.fill: parent
                            visible: status === Image.Ready
                            source: HyprlockConfigModel.userAvatarPath.length > 0
                                    ? "file://" + HyprlockConfigModel.userAvatarPath : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: HyprlockConfigModel.userAvatarPath.length === 0
                            text: (HyprlockConfigModel.resolvedUserName.charAt(0) || "?").toUpperCase()
                            color: Theme.onPrimaryColor
                            font.pixelSize: 17
                            font.weight: Font.DemiBold
                        }
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 132
                        implicitHeight: 22
                        radius: 11
                        color: Qt.rgba(1, 1, 1, HyprlockConfigModel.glassAcrylic ? 0.12 : 0.22)
                        border.color: Qt.rgba(1, 1, 1, 0.25)
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "••••••••"
                            color: Qt.rgba(1, 1, 1, 0.6)
                            font.pixelSize: 9
                        }
                    }
                }

                RowLayout {
                    visible: HyprlockConfigModel.showStatusPills
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 10
                    spacing: 6

                    Repeater {
                        model: [PowerModel.hasBattery ? PowerModel.batteryPercentage + "%" : "AC",
                                NetworkModel.activeSsid.length > 0 ? NetworkModel.activeSsid : qsTr("Offline"),
                                "US"]
                        delegate: Rectangle {
                            implicitWidth: pillText.implicitWidth + 14
                            implicitHeight: 18
                            radius: 9
                            color: Qt.rgba(1, 1, 1, 0.14)
                            Text {
                                id: pillText
                                anchors.centerIn: parent
                                text: modelData
                                color: Qt.rgba(1, 1, 1, 0.8)
                                font.pixelSize: 9
                            }
                        }
                    }
                }

                RowLayout {
                    visible: HyprlockConfigModel.showPowerButtons
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    anchors.margins: 10
                    spacing: 6

                    Repeater {
                        model: ["moon", "refresh-cw", "power"]
                        delegate: Rectangle {
                            implicitWidth: 20; implicitHeight: 20; radius: 10
                            color: Qt.rgba(1, 1, 1, 0.14)
                            GfIcon {
                                anchors.centerIn: parent
                                name: modelData
                                size: 11
                                color: Qt.rgba(1, 1, 1, 0.8)
                            }
                        }
                    }
                }

                Text {
                    visible: page.backdropIsShellOnly
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 10
                    text: HyprlockConfigModel.wallpaperType === "video"
                          ? qsTr("Video backdrop — shown live on the real lock screen")
                          : qsTr("Aurora backdrop — animated on the real lock screen")
                    color: Qt.rgba(1, 1, 1, 0.55)
                    font.pixelSize: 9
                }
            }
        }

        SettingRow {
            symbol: "lock"
            heading: qsTr("Try it")
            subtitle: page.usingShell
                      ? qsTr("Locks the session with the shell's own lock surface")
                      : qsTr("Locks the session with hyprlock")

            trailing: RowLayout {
                spacing: 8

                StatusPill {
                    visible: page.usingShell && !HyprlockConfigModel.isQuickshellLockAvailable
                    text: qsTr("Shell lock unavailable")
                    tone: "warning"
                }

                GfButton {
                    variant: "filled"
                    text: qsTr("Lock now")
                    enabled: !page.usingShell || HyprlockConfigModel.isQuickshellLockAvailable
                    onClicked: HyprlockConfigModel.testLock()
                }
            }
        }
    }

    // -------------------------------------------------------------------------
    // Engine
    // -------------------------------------------------------------------------
    SettingsGroup {
        title: qsTr("Lock screen engine")

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.cardGap

            EngineCard {
                Layout.fillWidth: true
                symbol: "sparkles"
                title: qsTr("Shell lock")
                description: qsTr("Video and animated backdrops, media, status pills and power buttons")
                selected: page.usingShell
                note: HyprlockConfigModel.isQuickshellLockAvailable
                      ? qsTr("Served by the running shell (%1)").arg(HyprlockConfigModel.shellConfigName)
                      : qsTr("No running shell is exposing a lock right now")
                onClicked: HyprlockConfigModel.engine = "quickshell"
            }

            EngineCard {
                Layout.fillWidth: true
                symbol: "lock"
                title: qsTr("Hyprlock")
                description: qsTr("The compositor's own locker, driven by a generated hyprlock.conf")
                selected: !page.usingShell
                note: HyprlockConfigModel.isHyprlockInstalled
                      ? qsTr("hyprlock is installed")
                      : qsTr("hyprlock is not installed")
                onClicked: HyprlockConfigModel.engine = "hyprlock"
            }
        }
    }

    // -------------------------------------------------------------------------
    // Backdrop
    // -------------------------------------------------------------------------
    SettingsGroup {
        title: qsTr("Backdrop")

        ComboBoxRow {
            highlightKey: "lockscreen.wallpaperType"
            symbol: "wallpaper"
            heading: qsTr("Backdrop type")
            subtitle: qsTr("A still picture, a looping video, or a generated aurora")
            model: [qsTr("Picture"), qsTr("Looping video"), qsTr("Aurora (generated)")]
            currentIndex: HyprlockConfigModel.wallpaperType === "video" ? 1
                        : HyprlockConfigModel.wallpaperType === "aurora" ? 2 : 0
            onActivated: index => {
                const types = ["image", "video", "aurora"]
                HyprlockConfigModel.wallpaperType = types[index]
            }
        }

        SettingRow {
            visible: page.backdropIsShellOnly && !page.usingShell
            symbol: "alert-circle"
            heading: qsTr("Hyprlock cannot draw this backdrop")
            subtitle: qsTr("It will fall back to the picture below. Switch to the shell lock for video and aurora.")
        }

        SettingRow {
            highlightKey: "lockscreen.wallpaperPath"
            visible: HyprlockConfigModel.wallpaperType !== "aurora"
            symbol: "image"
            heading: HyprlockConfigModel.wallpaperType === "video" ? qsTr("Video file") : qsTr("Picture")
            subtitle: HyprlockConfigModel.wallpaperPath.length > 0
                      ? HyprlockConfigModel.wallpaperPath
                      : (HyprlockConfigModel.effectiveWallpaperPath.length > 0
                         ? qsTr("Following the desktop wallpaper: %1").arg(HyprlockConfigModel.effectiveWallpaperPath)
                         : qsTr("Nothing chosen yet"))

            trailing: RowLayout {
                spacing: 8

                GfButton {
                    visible: HyprlockConfigModel.wallpaperType === "image"
                    text: qsTr("Use desktop wallpaper")
                    onClicked: HyprlockConfigModel.useCurrentDesktopWallpaper()
                }

                GfButton {
                    text: qsTr("Choose…")
                    onClicked: backdropDialog.open()
                }

                GfButton {
                    variant: "danger"
                    visible: HyprlockConfigModel.wallpaperPath.length > 0
                    text: qsTr("Clear")
                    onClicked: HyprlockConfigModel.wallpaperPath = ""
                }
            }
        }

        SliderRow {
            highlightKey: "lockscreen.wallpaperBlur"
            symbol: "sparkles"
            heading: qsTr("Blur")
            subtitle: qsTr("Softens the backdrop so anything behind it stays private")
            from: 0
            to: 64
            stepSize: 1
            value: HyprlockConfigModel.wallpaperBlur
            suffix: " px"
            onMoved: HyprlockConfigModel.wallpaperBlur = Math.round(value)
        }

        SliderRow {
            highlightKey: "lockscreen.wallpaperDim"
            symbol: "moon"
            heading: qsTr("Dimming")
            subtitle: qsTr("How far the backdrop is darkened behind the clock")
            from: 0
            to: 80
            stepSize: 1
            value: HyprlockConfigModel.wallpaperDim
            suffix: "%"
            onMoved: HyprlockConfigModel.wallpaperDim = Math.round(value)
        }
    }

    // -------------------------------------------------------------------------
    // Clock
    // -------------------------------------------------------------------------
    SettingsGroup {
        title: qsTr("Clock and date")

        SwitchRow {
            highlightKey: "lockscreen.showClock"
            symbol: "clock"
            heading: qsTr("Show the clock")
            subtitle: qsTr("The large time readout in the middle of the lock screen")
            checked: HyprlockConfigModel.showClock
            onToggled: HyprlockConfigModel.showClock = checked
        }

        ComboBoxRow {
            highlightKey: "lockscreen.clockStyle"
            visible: HyprlockConfigModel.showClock
            symbol: "type"
            heading: qsTr("Clock style")
            subtitle: qsTr("Only the shell lock renders these; hyprlock always uses one line")
            model: [qsTr("Modern light"), qsTr("Bold"), qsTr("Two-tone split"), qsTr("Stacked")]
            currentIndex: HyprlockConfigModel.clockStyle === "bold" ? 1
                        : HyprlockConfigModel.clockStyle === "split" ? 2
                        : HyprlockConfigModel.clockStyle === "stacked" ? 3 : 0
            onActivated: index => {
                const styles = ["modern", "bold", "split", "stacked"]
                HyprlockConfigModel.clockStyle = styles[index]
            }
        }

        ComboBoxRow {
            highlightKey: "lockscreen.clockFormat"
            visible: HyprlockConfigModel.showClock
            symbol: "clock"
            heading: qsTr("Time format")
            subtitle: qsTr("24-hour or 12-hour clock")
            model: [qsTr("24-hour"), qsTr("12-hour")]
            currentIndex: HyprlockConfigModel.clockFormat === "12h" ? 1 : 0
            onActivated: index => HyprlockConfigModel.clockFormat = (index === 1 ? "12h" : "24h")
        }

        SliderRow {
            highlightKey: "lockscreen.clockFontSize"
            visible: HyprlockConfigModel.showClock
            symbol: "ruler"
            heading: qsTr("Clock size")
            subtitle: qsTr("Height of the time readout")
            from: 48
            to: 120
            stepSize: 2
            value: HyprlockConfigModel.clockFontSize
            suffix: " px"
            onMoved: HyprlockConfigModel.clockFontSize = Math.round(value)
        }

        SwitchRow {
            highlightKey: "lockscreen.showDate"
            symbol: "calendar"
            heading: qsTr("Show the date")
            subtitle: qsTr("Under the clock")
            checked: HyprlockConfigModel.showDate
            onToggled: HyprlockConfigModel.showDate = checked
        }

        ComboBoxRow {
            highlightKey: "lockscreen.dateFormat"
            visible: HyprlockConfigModel.showDate
            symbol: "calendar"
            heading: qsTr("Date format")
            subtitle: Qt.formatDateTime(clockTick.now,
                                        HyprlockConfigModel.dateFormat === "full" ? "dddd, MMMM d" : "ddd, MMM d")
            model: [qsTr("Full (Monday, September 9)"), qsTr("Short (Mon, Sep 9)")]
            currentIndex: HyprlockConfigModel.dateFormat === "short" ? 1 : 0
            onActivated: index => HyprlockConfigModel.dateFormat = (index === 1 ? "short" : "full")
        }
    }

    // -------------------------------------------------------------------------
    // Greeting and identity
    // -------------------------------------------------------------------------
    SettingsGroup {
        title: qsTr("Greeting and identity")

        SwitchRow {
            highlightKey: "lockscreen.showGreeting"
            symbol: "message-circle"
            heading: qsTr("Show a greeting")
            subtitle: qsTr("A line of your own under the date")
            checked: HyprlockConfigModel.showGreeting
            onToggled: HyprlockConfigModel.showGreeting = checked
        }

        SettingRow {
            highlightKey: "lockscreen.greetingText"
            visible: HyprlockConfigModel.showGreeting
            symbol: "type"
            heading: qsTr("Greeting text")
            subtitle: qsTr("{user} is replaced with the name below — now reads “%1”")
                      .arg(HyprlockConfigModel.greetingPreview())

            trailing: GfTextField {
                Layout.preferredWidth: 240
                Layout.rightMargin: 12
                text: HyprlockConfigModel.greetingText
                placeholderText: qsTr("Welcome back, {user}")
                onEditingFinished: HyprlockConfigModel.greetingText = text
            }
        }

        SettingRow {
            highlightKey: "lockscreen.userDisplayName"
            symbol: "accounts"
            heading: qsTr("Name on the lock screen")
            subtitle: HyprlockConfigModel.userDisplayName.length > 0
                      ? qsTr("Overriding the account name")
                      : qsTr("Using the account name: %1").arg(HyprlockConfigModel.resolvedUserName)

            trailing: GfTextField {
                Layout.preferredWidth: 240
                Layout.rightMargin: 12
                text: HyprlockConfigModel.userDisplayName
                placeholderText: HyprlockConfigModel.resolvedUserName
                onEditingFinished: HyprlockConfigModel.userDisplayName = text
            }
        }

        SettingRow {
            highlightKey: "lockscreen.userAvatarPath"
            symbol: "image"
            heading: qsTr("Avatar")
            subtitle: HyprlockConfigModel.userAvatarPath.length > 0
                      ? HyprlockConfigModel.userAvatarPath
                      : qsTr("Showing the first letter of your name")

            trailing: RowLayout {
                spacing: 8

                GfButton {
                    text: qsTr("Choose…")
                    onClicked: avatarDialog.open()
                }

                GfButton {
                    variant: "danger"
                    visible: HyprlockConfigModel.userAvatarPath.length > 0
                    text: qsTr("Clear")
                    onClicked: HyprlockConfigModel.userAvatarPath = ""
                }
            }
        }

        ComboBoxRow {
            highlightKey: "lockscreen.avatarShape"
            symbol: "square"
            heading: qsTr("Avatar shape")
            subtitle: qsTr("How the picture is masked")
            model: [qsTr("Circle"), qsTr("Squircle"), qsTr("Rounded square")]
            currentIndex: HyprlockConfigModel.avatarShape === "squircle" ? 1
                        : HyprlockConfigModel.avatarShape === "rounded" ? 2 : 0
            onActivated: index => {
                const shapes = ["circle", "squircle", "rounded"]
                HyprlockConfigModel.avatarShape = shapes[index]
            }
        }
    }

    // -------------------------------------------------------------------------
    // Widgets
    // -------------------------------------------------------------------------
    SettingsGroup {
        title: qsTr("Widgets")

        SwitchRow {
            highlightKey: "lockscreen.showCapsLockWarning"
            symbol: "alert-circle"
            heading: qsTr("Caps Lock warning")
            subtitle: qsTr("Warns before a password fails for the obvious reason")
            checked: HyprlockConfigModel.showCapsLockWarning
            onToggled: HyprlockConfigModel.showCapsLockWarning = checked
        }

        SwitchRow {
            highlightKey: "lockscreen.showMedia"
            symbol: "sound"
            heading: qsTr("Media player")
            subtitle: qsTr("Track, artwork and playback controls while music is playing")
            checked: HyprlockConfigModel.showMedia
            onToggled: HyprlockConfigModel.showMedia = checked
        }

        SwitchRow {
            highlightKey: "lockscreen.showStatusPills"
            symbol: "wifi"
            heading: qsTr("Status pills")
            subtitle: qsTr("Battery, network and keyboard layout in the corner")
            enabled: page.usingShell
            checked: HyprlockConfigModel.showStatusPills
            onToggled: HyprlockConfigModel.showStatusPills = checked
        }

        SwitchRow {
            highlightKey: "lockscreen.showPowerButtons"
            symbol: "power"
            heading: qsTr("Power buttons")
            subtitle: qsTr("Sleep, restart and shut down without signing in")
            enabled: page.usingShell
            checked: HyprlockConfigModel.showPowerButtons
            onToggled: HyprlockConfigModel.showPowerButtons = checked
        }

        SwitchRow {
            highlightKey: "lockscreen.glassAcrylic"
            symbol: "sparkles"
            heading: qsTr("Acrylic panels")
            subtitle: qsTr("Frosted glass behind the password field and widgets")
            enabled: page.usingShell
            checked: HyprlockConfigModel.glassAcrylic
            onToggled: HyprlockConfigModel.glassAcrylic = checked
        }

        SettingRow {
            visible: !page.usingShell
            symbol: "info"
            heading: qsTr("Some widgets need the shell lock")
            subtitle: qsTr("Hyprlock draws the clock, date, greeting, media line and Caps Lock warning; the rest is drawn by the shell's lock surface.")
        }
    }

    // -------------------------------------------------------------------------
    // Idle
    // -------------------------------------------------------------------------
    SettingsGroup {
        title: qsTr("Automatic locking")

        ComboBoxRow {
            highlightKey: "lockscreen.idleLockMinutes"
            symbol: "clock"
            heading: qsTr("Lock after inactivity")
            subtitle: HyprlockConfigModel.isHypridleInstalled
                      ? qsTr("Handled by hypridle")
                      : qsTr("hypridle is not installed, so nothing will lock automatically")
            model: [qsTr("Never"), qsTr("5 minutes"), qsTr("10 minutes"), qsTr("15 minutes"), qsTr("30 minutes"), qsTr("1 hour")]
            currentIndex: {
                const minutes = HyprlockConfigModel.idleLockMinutes
                const options = [0, 5, 10, 15, 30, 60]
                const found = options.indexOf(minutes)
                return found >= 0 ? found : 2
            }
            onActivated: index => {
                const options = [0, 5, 10, 15, 30, 60]
                HyprlockConfigModel.idleLockMinutes = options[index]
            }
        }

        SettingRow {
            symbol: "rotate-ccw"
            heading: qsTr("Restore lock screen defaults")
            subtitle: qsTr("Resets every setting on this page. Nothing else is touched.")

            trailing: GfButton {
                variant: "danger"
                text: qsTr("Reset")
                onClicked: resetDialog.open()
            }
        }
    }

    // -------------------------------------------------------------------------
    FileDialog {
        id: backdropDialog
        title: HyprlockConfigModel.wallpaperType === "video"
               ? qsTr("Choose a looping video") : qsTr("Choose a picture")
        nameFilters: HyprlockConfigModel.wallpaperType === "video"
                     ? ["Video (*.mp4 *.webm *.mkv)"]
                     : ["Images (*.jpg *.jpeg *.png *.webp)"]
        onAccepted: HyprlockConfigModel.wallpaperPath = selectedFile
    }

    FileDialog {
        id: avatarDialog
        title: qsTr("Choose an avatar")
        nameFilters: ["Images (*.jpg *.jpeg *.png *.webp)"]
        onAccepted: HyprlockConfigModel.userAvatarPath = selectedFile
    }

    Dialog {
        id: resetDialog
        title: qsTr("Reset the lock screen?")
        modal: true
        anchors.centerIn: Overlay.overlay
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAccepted: HyprlockConfigModel.resetToDefaults()

        Text {
            width: 320
            wrapMode: Text.WordWrap
            color: Theme.onSurfaceColor
            text: qsTr("Backdrop, clock, greeting, widgets and the idle timer all go back to their defaults.")
        }
    }

    Connections {
        target: HyprlockConfigModel
        function onError(message) {
            Settings.showMessage(message, true)
        }
    }

    Component.onCompleted: HyprlockConfigModel.refreshCapabilities()
}
