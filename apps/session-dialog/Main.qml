import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Window

// Quasar session overlay.
//
// A full-screen sheet rather than a small dialog: the session is ending, so the
// screen belongs to this one decision. The desktop stays visible underneath,
// dimmed, which makes it read as a state the machine is in rather than another
// window that happened to open.
//
// Every action is one ring. The ring is the hit target, the focus indicator and
// the colour carrier at once, so there is nothing else to decorate. Colour does
// the grading: shutting down is red, restarting amber, and the reversible
// actions cool towards teal and slate.
ApplicationWindow {
    id: window

    visible: true
    width: Screen.width
    height: Screen.height
    title: "Quasar Session"
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.Dialog

    // ---- model ------------------------------------------------------------
    readonly property var actions: [
        { name: "Shut Down", icon: "power",     key: "",  accent: "#FF4A44" },
        { name: "Restart",   icon: "restart",   key: "",  accent: "#FFA23A" },
        { name: "Sleep",     icon: "sleep",     key: "Z", accent: "#7AA2FF" },
        { name: "Hibernate", icon: "hibernate", key: "H", accent: "#B48CFF" },
        { name: "Lock",      icon: "lock",      key: "L", accent: "#5FD8B4" },
        { name: "Log Out",   icon: "logout",    key: "",  accent: "#9AA6B2" }
    ]

    property int current: 4          // Lock: the one action that costs nothing
    property int armedAction: -1
    property bool shown: false
    property var now: new Date()

    readonly property color accent: actions[current].accent

    Timer {
        id: armResetTimer
        interval: 4000
        repeat: false
        onTriggered: window.armedAction = -1
    }

    function isDestructive(i) {
        return i === 0 || i === 1 || i === 5
    }

    function step(delta) {
        current = (current + delta + actions.length) % actions.length
        if (window.armedAction !== -1 && window.armedAction !== current) {
            window.armedAction = -1
            armResetTimer.stop()
        }
    }

    function run(i) {
        current = i
        if (window.isDestructive(i) && window.armedAction !== i) {
            window.armedAction = i
            armResetTimer.restart()
            return
        }
        window.armedAction = -1
        armResetTimer.stop()
        switch (i) {
        case 0: Session.powerOff(); break
        case 1: Session.reboot(); break
        case 2: Session.suspend(); break
        case 3: Session.hibernate(); break
        case 4: Session.lock(); break
        case 5: Session.logout(); break
        }
    }

    function runByKey(k) {
        // Never allow instant single-key shortcuts for destructive actions (S/R/O)
        if (k === "S" || k === "R" || k === "O" || k.length === 0)
            return
        for (let i = 0; i < actions.length; ++i) {
            if (actions[i].key === k) {
                if (!window.isDestructive(i))
                    run(i)
                return
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: window.now = new Date()
    }

    // Everything animates from this one flag, so the sheet arrives as a single
    // gesture instead of six separate ones.
    Component.onCompleted: window.shown = true

    // ---- backdrop ----------------------------------------------------------
    Rectangle {
        anchors.fill: parent
        color: "#05070A"
        opacity: window.shown ? 0.82 : 0.0
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    }

    // A wash of the selected action's colour along the bottom. It is what makes
    // moving between actions feel like changing the mood of the whole screen.
    Rectangle {
        anchors.fill: parent
        opacity: window.shown ? 1.0 : 0.0
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.55; color: "transparent" }
            GradientStop {
                position: 1.0
                color: Qt.rgba(window.accent.r, window.accent.g, window.accent.b, 0.22)
                Behavior on color { ColorAnimation { duration: 260 } }
            }
        }
        Behavior on opacity { NumberAnimation { duration: 320 } }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Session.cancel()
    }

    // ---- keyboard ----------------------------------------------------------
    Item {
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            switch (event.key) {
            case Qt.Key_Left:
            case Qt.Key_Up:
            case Qt.Key_Backtab:
                window.step(-1); event.accepted = true; break
            case Qt.Key_Right:
            case Qt.Key_Down:
            case Qt.Key_Tab:
                window.step(1); event.accepted = true; break
            case Qt.Key_Home:
                window.current = 0; event.accepted = true; break
            case Qt.Key_End:
                window.current = window.actions.length - 1; event.accepted = true; break
            case Qt.Key_Return:
            case Qt.Key_Enter:
            case Qt.Key_Space:
                window.run(window.current); event.accepted = true; break
            case Qt.Key_Escape:
                Session.cancel(); event.accepted = true; break
            default:
                if (event.text.length === 1) {
                    window.runByKey(event.text.toUpperCase())
                    event.accepted = true
                }
            }
        }
    }

    // ---- the sheet ---------------------------------------------------------
    Column {
        anchors.centerIn: parent
        spacing: 0
        opacity: window.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

        // The clock: the one thing that stays true whatever you pick.
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(window.now, "HH:mm")
            color: "#FFFFFF"
            font.pixelSize: 96
            font.weight: Font.Thin
            font.letterSpacing: 2
            opacity: 0.95
        }

        Item { width: 1; height: 6 }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDate(window.now, "dddd, d MMMM").toUpperCase()
            color: "#FFFFFF"
            opacity: 0.40
            font.pixelSize: 13
            font.letterSpacing: 4
        }

        Item { width: 1; height: 14 }

        // Session identity, on one quiet line.
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10

            Text {
                text: Session.userName + "@" + Session.hostName
                color: "#FFFFFF"
                opacity: 0.55
                font.pixelSize: 13
            }

            Text {
                text: "·"
                color: "#FFFFFF"
                opacity: 0.25
                font.pixelSize: 13
            }

            Text {
                text: Session.uptimeStr
                color: "#FFFFFF"
                opacity: 0.55
                font.pixelSize: 13
            }
        }

        Item { width: 1; height: 58 }

        // ---- the rings -----------------------------------------------------
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 28

            Repeater {
                model: window.actions

                delegate: Item {
                    id: slot

                    required property int index
                    required property var modelData

                    readonly property bool active: slot.index === window.current
                    readonly property color tone: slot.modelData.accent

                    width: 120
                    height: 152

                    // Staggered entrance: the row assembles left to right.
                    opacity: 0
                    y: 26
                    Component.onCompleted: stagger.start()

                    Timer {
                        id: stagger
                        interval: 45 * slot.index
                        onTriggered: { slot.opacity = 1; slot.y = 0 }
                    }

                    Behavior on opacity {
                        NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                    }
                    Behavior on y {
                        NumberAnimation {
                            duration: 440
                            easing.type: Easing.OutBack
                            easing.overshoot: 1.15
                        }
                    }

                    Item {
                        id: ringBox

                        width: 96
                        height: 96
                        anchors.horizontalCenter: parent.horizontalCenter

                        scale: slot.active ? 1.06 : 1.0
                        Behavior on scale {
                            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                        }

                        // The glow is the selection, drawn from the ring itself
                        // so it always follows the ring's shape.
                        MultiEffect {
                            anchors.fill: ring
                            source: ring
                            visible: slot.active
                            shadowEnabled: true
                            shadowColor: slot.tone
                            shadowBlur: 1.0
                            shadowOpacity: 0.8
                        }

                        Rectangle {
                            id: ring

                            readonly property bool isArmed: window.armedAction === slot.index

                            anchors.fill: parent
                            radius: width / 2
                            color: ring.isArmed ? Qt.rgba(slot.tone.r, slot.tone.g, slot.tone.b, 0.34)
                                 : (slot.active ? Qt.rgba(slot.tone.r, slot.tone.g, slot.tone.b, 0.16)
                                                : Qt.rgba(1, 1, 1, 0.045))
                            border.width: ring.isArmed ? 3 : (slot.active ? 2 : 1)
                            border.color: ring.isArmed ? "#FFFFFF"
                                        : (slot.active ? slot.tone : Qt.rgba(1, 1, 1, 0.14))

                            Behavior on color { ColorAnimation { duration: 180 } }
                            Behavior on border.color { ColorAnimation { duration: 180 } }

                            VectorIcon {
                                anchors.centerIn: parent
                                name: slot.modelData.icon
                                size: 34
                                strokeWidth: slot.active ? 2.1 : 1.8
                                color: slot.active ? slot.tone : Qt.rgba(1, 1, 1, 0.72)
                                Behavior on color { ColorAnimation { duration: 180 } }
                            }
                        }

                        HoverHandler {
                            onHoveredChanged: if (hovered) window.current = slot.index
                        }

                        TapHandler {
                            onTapped: window.run(slot.index)
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 108
                        text: slot.modelData.name
                        color: slot.active ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.6)
                        font.pixelSize: 13
                        font.weight: slot.active ? Font.DemiBold : Font.Normal
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }

                    // The shortcut, drawn as the key cap it actually is.
                    Rectangle {
                        visible: slot.modelData.key.length > 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 130
                        width: 20
                        height: 18
                        radius: 5
                        color: slot.active ? Qt.rgba(slot.tone.r, slot.tone.g, slot.tone.b, 0.18)
                                           : Qt.rgba(1, 1, 1, 0.05)
                        border.width: 1
                        border.color: slot.active ? Qt.rgba(slot.tone.r, slot.tone.g, slot.tone.b, 0.5)
                                                  : Qt.rgba(1, 1, 1, 0.10)
                        Behavior on color { ColorAnimation { duration: 180 } }

                        Text {
                            anchors.centerIn: parent
                            text: slot.modelData.key
                            color: slot.active ? slot.tone : Qt.rgba(1, 1, 1, 0.45)
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            Behavior on color { ColorAnimation { duration: 180 } }
                        }
                    }
                }
            }
        }

        Item { width: 1; height: 22 }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: window.armedAction >= 0
            text: window.armedAction >= 0
                ? ("Confirm " + window.actions[window.armedAction].name + "? Click or press Enter again")
                : ""
            color: window.armedAction >= 0 ? window.actions[window.armedAction].accent : "#FFFFFF"
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }

    }
}
