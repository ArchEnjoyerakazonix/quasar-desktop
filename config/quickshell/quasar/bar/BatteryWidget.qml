pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../services"
import "../widgets"

RippleButton {
    id: root

    required property string screenName
    readonly property string menuId: "battery"
    readonly property bool menuOpen: MenuBarService.isOpen(root.menuId, root.screenName)

    // ▲▲▲ ADAPTER — System battery reading ▲▲▲
    property int batteryPercent: 100
    property bool isCharging: false
    property bool isLow: root.batteryPercent <= 20
    property int secondsRemaining: 0
    property string currentPowerProfile: "balanced"

    function humanTime(secs) {
        if (secs <= 0) return "";
        const h = Math.floor(secs / 3600);
        const m = Math.floor((secs % 3600) / 60);
        if (h > 0) return `${h} hr ${m} min`;
        return `${m} min`;
    }

    Timer {
        id: pollTimer
        // Здесь стартовал python3 — каждые три секунды, вечно. Запуск
        // интерпретатора стоит десятки миллисекунд процессорного времени, и
        // ради процента заряда, который за три секунды не меняется, это
        // двадцать запусков в минуту впустую.
        interval: 15000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: {
            pollBat.running = true;
            pollProfile.running = true;
        }
    }

    Process {
        id: pollBat
        command: ["python3", "-c", "
import glob, os, sys
paths = glob.glob('/sys/class/power_supply/BAT*')
if not paths:
    print('100,Discharging,0')
    sys.exit(0)
p = paths[0]
cap = '100'
stat = 'Discharging'
try:
    with open(os.path.join(p, 'capacity')) as f: cap = f.read().strip()
except Exception: pass
try:
    with open(os.path.join(p, 'status')) as f: stat = f.read().strip()
except Exception: pass
print(f'{cap},{stat},0')
"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parts = text.trim().split(",");
                    if (parts.length >= 2) {
                        root.batteryPercent = parseInt(parts[0]) || 100;
                        root.isCharging = (parts[1] === "Charging" || parts[1] === "Full");
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: pollProfile
        command: ["powerprofilesctl", "get"]
        stdout: StdioCollector {
            onStreamFinished: {
                const prof = text.trim();
                if (prof) root.currentPowerProfile = prof;
            }
        }
    }

    readonly property string batteryIconName: {
        if (root.isCharging) return "battery_charging_full";
        if (root.isLow) return "battery_alert";
        if (root.batteryPercent >= 90) return "battery_full";
        if (root.batteryPercent >= 75) return "battery_6_bar";
        if (root.batteryPercent >= 60) return "battery_5_bar";
        if (root.batteryPercent >= 45) return "battery_4_bar";
        if (root.batteryPercent >= 30) return "battery_3_bar";
        if (root.batteryPercent >= 15) return "battery_2_bar";
        return "battery_1_bar";
    }

    implicitHeight: 22
    implicitWidth: batLayout.implicitWidth + 8
    buttonRadius: 7
    colBackground: root.menuOpen
        ? Qt.alpha(AppearanceService.colPrimary, 0.18)
        : (root.containsMouse ? Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.55) : "transparent")
    colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.55)
    onClicked: MenuBarService.toggle(root.menuId, root.screenName)

    Behavior on colBackground { ColorAnimation { duration: AppearanceService.anim.fast } }

    RowLayout {
        id: batLayout
        anchors.centerIn: parent
        spacing: 4

        MaterialSymbol {
            id: batIcon
            text: root.batteryIconName
            iconSize: 15
            color: (root.isLow && !root.isCharging)
                ? AppearanceService.colError
                : (root.isCharging
                    ? AppearanceService.colPrimary
                    : ((root.containsMouse || root.menuOpen) ? AppearanceService.colPrimary : AppearanceService.colOnSurface))
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
        }

        // Slow distress pulse on the glyph when running low
        SequentialAnimation {
            running: root.isLow && !root.isCharging
            loops: Animation.Infinite
            alwaysRunToEnd: true

            NumberAnimation {
                target: batIcon
                property: "opacity"
                from: 1.0
                to: 0.35
                duration: 700
                easing.type: Easing.InOutQuad
            }
            NumberAnimation {
                target: batIcon
                property: "opacity"
                from: 0.35
                to: 1.0
                duration: 700
                easing.type: Easing.InOutQuad
            }
        }

        StyledText {
            text: root.batteryPercent + "%"
            font.family: AppearanceService.fontFamilyMono
            font.pixelSize: 10
            font.weight: Font.DemiBold
            color: (root.isLow && !root.isCharging)
                ? AppearanceService.colError
                : ((root.containsMouse || root.menuOpen) ? AppearanceService.colPrimary : AppearanceService.colOnSurface)
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
        }
    }


    PopupCard {
        anchorItem: root
        weldable: true
        open: root.menuOpen
        cardWidth: 296
        cardPadding: 12
        contentSpacing: 10
        onDismissed: MenuBarService.close(root.menuId, root.screenName)

        content: [
            PopupHeader {
                icon: "battery_full"
                title: "Battery & Power"
                onCloseRequested: MenuBarService.closeAll()
            },

            // ── Hero: progress ring + charge state ────────────────────────
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 88
                radius: 14
                color: Qt.alpha(AppearanceService.colSurfaceContainerLow, 0.60)
                border.width: 1
                border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.18)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    spacing: 14

                    // Circular progress ring with the live percentage inside
                    Item {
                        Layout.preferredWidth: 64
                        Layout.preferredHeight: 64
                        Layout.alignment: Qt.AlignVCenter

                        Canvas {
                            id: chargeRing
                            anchors.fill: parent
                            readonly property real progress: Math.max(0, Math.min(1, root.batteryPercent / 100))
                            readonly property color fillColor: root.isLow && !root.isCharging
                                ? AppearanceService.colError
                                : (root.isCharging ? AppearanceService.colPrimary : AppearanceService.colPrimary)

                            onProgressChanged: requestPaint()
                            onFillColorChanged: requestPaint()
                            Component.onCompleted: requestPaint()

                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                ctx.clearRect(0, 0, width, height);
                                const cx = width / 2, cy = height / 2, r = width / 2 - 5;
                                ctx.lineWidth = 5;
                                ctx.lineCap = "round";
                                // track
                                ctx.strokeStyle = Qt.rgba(AppearanceService.colOutlineVariant.r,
                                                          AppearanceService.colOutlineVariant.g,
                                                          AppearanceService.colOutlineVariant.b, 0.45);
                                ctx.beginPath();
                                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                ctx.stroke();
                                // fill
                                ctx.strokeStyle = Qt.rgba(fillColor.r, fillColor.g, fillColor.b, 1);
                                ctx.beginPath();
                                ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * progress);
                                ctx.stroke();
                            }
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 0

                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 1

                                StyledText {
                                    text: root.batteryPercent
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 16
                                    font.weight: Font.Bold
                                    color: (root.isLow && !root.isCharging) ? AppearanceService.colError : AppearanceService.colOnSurface
                                }

                                StyledText {
                                    text: "%"
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                    color: AppearanceService.colOnSurfaceVariant
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        StyledText {
                            text: root.isCharging ? "Charging" : (root.isLow ? "Battery Low" : "On Battery")
                            font.pixelSize: AppearanceService.fontSize.normal
                            font.weight: Font.DemiBold
                            color: (root.isLow && !root.isCharging) ? AppearanceService.colError : AppearanceService.colOnSurface
                        }

                        StyledText {
                            Layout.fillWidth: true
                            text: root.isCharging
                                ? "Connected to power adapter"
                                : (root.secondsRemaining > 0 ? `${root.humanTime(root.secondsRemaining)} remaining` : "Running on battery")
                            font.pixelSize: AppearanceService.fontSize.tiny + 1
                            color: AppearanceService.colOnSurfaceVariant
                            elide: Text.ElideRight
                        }

                        // Power profile summary chip
                        Rectangle {
                            implicitWidth: profileChipLabel.implicitWidth + 16
                            implicitHeight: 20
                            radius: 10
                            color: Qt.alpha(AppearanceService.colPrimary, 0.14)

                            StyledText {
                                id: profileChipLabel
                                anchors.centerIn: parent
                                text: root.currentPowerProfile
                                font.family: AppearanceService.fontFamilyMono
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                                color: AppearanceService.colPrimary
                            }
                        }
                    }
                }
            },

            // ── Power Profile segmented control ───────────────────────────
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                StyledText {
                    text: "Power Profile"
                    font.pixelSize: AppearanceService.fontSize.tiny + 1
                    font.weight: AppearanceService.fontWeight.sectionTitle
                    color: AppearanceService.colOnSurfaceVariant
                }

                // iOS-style segmented track: one glass rail, accent pill slides
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 36
                    radius: 11
                    color: Qt.alpha(AppearanceService.colSurfaceContainerLowest, 0.65)
                    border.width: 1
                    border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.20)

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 3

                        Repeater {
                            model: [
                                { profile: "power-saver", label: "Saver", icon: "eco" },
                                { profile: "balanced", label: "Balanced", icon: "balance" },
                                { profile: "performance", label: "Performance", icon: "speed" }
                            ]

                            delegate: RippleButton {
                                id: seg
                                required property var modelData
                                readonly property bool selected: root.currentPowerProfile === seg.modelData.profile

                                Layout.fillWidth: true
                                implicitHeight: 30
                                buttonRadius: 9
                                colBackground: seg.selected
                                    ? AppearanceService.colPrimary
                                    : "transparent"
                                colBackgroundHover: seg.selected
                                    ? Qt.lighter(AppearanceService.colPrimary, 1.08)
                                    : Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.55)

                                onClicked: {
                                    root.currentPowerProfile = seg.modelData.profile;
                                    Quickshell.execDetached(["powerprofilesctl", "set", seg.modelData.profile]);
                                }

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 5

                                    MaterialSymbol {
                                        text: seg.modelData.icon
                                        iconSize: 13
                                        color: seg.selected ? AppearanceService.colOnPrimary : AppearanceService.colOnSurfaceVariant
                                    }

                                    StyledText {
                                        text: seg.modelData.label
                                        font.pixelSize: AppearanceService.fontSize.small - 1
                                        font.weight: seg.selected ? Font.DemiBold : Font.Medium
                                        color: seg.selected ? AppearanceService.colOnPrimary : AppearanceService.colOnSurface
                                    }
                                }
                            }
                        }
                    }
                }
            },

            MenuSeparator {},

            MenuItemRow {
                icon: "bolt"
                label: "Power & Battery Settings..."
                onTriggered: {
                    MenuBarService.closeAll();
                    Quickshell.execDetached(["quasar-control-center", "quasar-settings://system/power"]);
                }
            }
        ]
    }
}
