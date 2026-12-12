import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

PageScaffold {
    id: page

    // ---- Live Clock Hero Card ----
    SettingsGroup {
        title: qsTr("Current time & synchronization")

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 96
            radius: Theme.radiusCard
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.outlineVariant

            RowLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 16

                Rectangle {
                    implicitWidth: 48
                    implicitHeight: 48
                    radius: 24
                    color: Theme.surfaceContainerHighest
                    border.width: 1
                    border.color: Theme.primary

                    GfIcon {
                        anchors.centerIn: parent
                        name: "clock"
                        size: 22
                        color: Theme.primary
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: `${DateTimeModel.currentTimeStr} · ${DateTimeModel.currentDateStr}`
                        color: Theme.onSurfaceColor
                        font.pixelSize: Theme.fsTitle
                        font.weight: Font.DemiBold
                    }

                    RowLayout {
                        spacing: 6

                        Text {
                            text: DateTimeModel.ntpSynchronized
                                ? qsTr("Synchronized with network time server (%1)").arg(DateTimeModel.timezone)
                                : qsTr("Time synchronization pending (%1)").arg(DateTimeModel.timezone)
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsCaption
                        }
                    }
                }


                GfButton {
                    text: qsTr("Sync now")
                    Layout.preferredHeight: 32
                    background: Rectangle {
                        radius: Theme.radiusCard
                        color: parent.down ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                        border.width: 1
                        border.color: Theme.outlineVariant
                    }
                    contentItem: Text {
                        text: parent.text
                        font.pixelSize: Theme.fsBody
                        font.bold: true
                        color: Theme.primary
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: DateTimeModel.syncTimeNow()
                }
            }
        }
    }

    // ---- Date & Time Configuration ----
    SettingsGroup {
        title: qsTr("Date & time settings")

        SwitchRow {
            symbol: "wifi"
            heading: qsTr("Set time automatically")
            subtitle: qsTr("Synchronize clock with NTP servers via systemd-timesyncd")
            checked: DateTimeModel.ntpEnabled
            onToggled: DateTimeModel.ntpEnabled = checked
        }

        ComboBoxRow {
            symbol: "globe"
            heading: qsTr("Time zone")
            subtitle: qsTr("Active system timezone: %1").arg(DateTimeModel.timezone)
            comboWidth: 260
            model: DateTimeModel.availableTimezones
            currentIndex: DateTimeModel.timezoneIndex
            onActivated: index => DateTimeModel.setTimezoneByIndex(index)
        }

        SwitchRow {
            symbol: "clock"
            heading: qsTr("24-hour time format")
            subtitle: qsTr("Display clock using 24-hour notation (e.g. 19:00 vs 7:00 PM)")
            checked: DateTimeModel.use24HourFormat
            onToggled: DateTimeModel.use24HourFormat = checked
        }

        SwitchRow {
            symbol: "alarm-clock"
            heading: qsTr("Show seconds on panel clock")
            subtitle: qsTr("Includes live seconds counter on the top bar")
            checked: DateTimeModel.showSeconds
            onToggled: DateTimeModel.showSeconds = checked
        }
    }

    // ---- Region & Formats ----
    SettingsGroup {
        title: qsTr("Region & formats")

        ComboBoxRow {
            symbol: "languages"
            heading: qsTr("System language (Locale)")
            subtitle: qsTr("Display language for desktop interface and CLI: %1").arg(DateTimeModel.currentLanguage)
            comboWidth: 280
            model: DateTimeModel.languageNames
            currentIndex: DateTimeModel.languageIndex
            onActivated: index => DateTimeModel.setLanguageByIndex(index)
        }

        ComboBoxRow {
            symbol: "calendar"
            heading: qsTr("First day of week")
            subtitle: qsTr("Calendar starting day notation")
            comboWidth: 200
            model: ["Monday (Standard)", "Sunday", "Saturday"]
            currentIndex: DateTimeModel.firstDayOfWeek
            onActivated: index => DateTimeModel.setFirstDayOfWeek(index)
        }

        ComboBoxRow {
            symbol: "calendar-clock"
            heading: qsTr("Date format")
            subtitle: qsTr("Regional date presentation: %1").arg(DateTimeModel.currentDateStr)
            comboWidth: 240
            model: ["DD.MM.YYYY (31.08.2026)", "YYYY-MM-DD (2026-08-31)", "MM/DD/YYYY (08/31/2026)"]
            currentIndex: DateTimeModel.dateFormatIndex
            onActivated: index => DateTimeModel.setDateFormatIndex(index)
        }
    }

    // ---- Hardware Clock & Dual-Boot ----
    SettingsGroup {
        title: qsTr("Hardware clock & compatibility")

        SwitchRow {
            symbol: "sliders"
            heading: qsTr("Hardware clock in local timezone")
            subtitle: qsTr("Maintain RTC in local timezone for Windows dual-boot compatibility (RTC: %1)").arg(DateTimeModel.isLocalRtc ? "Local" : "UTC")
            checked: DateTimeModel.isLocalRtc
            onToggled: DateTimeModel.isLocalRtc = checked
        }
    }
}
