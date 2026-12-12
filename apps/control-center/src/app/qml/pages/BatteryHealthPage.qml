import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

PageScaffold {
    id: page

    // =========================================================================
    // 1. Hero Health Status - Volumetric Circular Gauge & Capacity Details
    // =========================================================================
    SettingsGroup {
        title: qsTr("Battery health status")

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: heroLayout.implicitHeight + 36
            radius: 12
            color: Theme.surfaceContainer
            border.color: Theme.outlineVariant
            border.width: 1

            // Subtle top highlight border for tactile volume
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: 1
                color: "#ffffff"
                opacity: 0.08
                radius: 12
            }

            RowLayout {
                id: heroLayout
                anchors.fill: parent
                anchors.margins: 18
                spacing: 24

                // Circular Progress Gauge
                Item {
                    implicitWidth: 100
                    implicitHeight: 100
                    Layout.alignment: Qt.AlignVCenter

                    // Ambient glow background
                    Rectangle {
                        anchors.centerIn: parent
                        width: 74
                        height: 74
                        radius: 37
                        color: Theme.primary
                        opacity: 0.12
                    }

                    Canvas {
                        id: gaugeCanvas
                        anchors.fill: parent
                        antialiasing: true

                        property real percentage: PowerModel.healthPercentage

                        onPercentageChanged: requestPaint()

                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.reset();

                            var cx = width / 2;
                            var cy = height / 2;
                            var radius = width / 2 - 8;
                            var startAngle = -Math.PI / 2;
                            var endAngle = startAngle + (Math.PI * 2 * (percentage / 100.0));

                            // Background Track
                            ctx.beginPath();
                            ctx.arc(cx, cy, radius, 0, Math.PI * 2);
                            ctx.lineWidth = 7;
                            ctx.strokeStyle = "#23262a";
                            ctx.stroke();

                            // Active Progress Arc
                            ctx.beginPath();
                            ctx.arc(cx, cy, radius, startAngle, endAngle);
                            ctx.lineWidth = 7;
                            ctx.lineCap = "round";
                            ctx.strokeStyle = percentage >= 80 ? "#4ade80" : "#f59e0b";
                            ctx.stroke();
                        }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 0
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: PowerModel.healthPercentage + "%"
                            color: Theme.onSurfaceColor
                            font.pixelSize: 18
                            font.weight: Font.Bold
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: qsTr("HEALTH")
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: 8
                            font.weight: Font.Bold
                            opacity: 0.7
                        }
                    }
                }

                // Capacity info & Visual Health Scale
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    RowLayout {
                        spacing: 10
                        Text {
                            text: qsTr("Maximum Capacity")
                            color: Theme.onSurfaceColor
                            font.pixelSize: 15
                            font.weight: Font.Bold
                        }

                        Rectangle {
                            implicitHeight: 22
                            implicitWidth: badgeTxt.implicitWidth + 14
                            radius: 11
                            color: PowerModel.healthPercentage >= 80 ? "#122a1c" : "#2d2410"
                            border.color: PowerModel.healthPercentage >= 80 ? "#22c55e" : "#eab308"
                            border.width: 1

                            Text {
                                id: badgeTxt
                                anchors.centerIn: parent
                                text: PowerModel.healthPercentage >= 85 ? qsTr("Good condition") : qsTr("Normal degradation")
                                color: PowerModel.healthPercentage >= 80 ? "#4ade80" : "#fbbf24"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    Text {
                        text: qsTr("This is a measure of battery capacity relative to when it was brand new. Lower capacity results in fewer hours of usage between charges.")
                        color: Theme.onSurfaceVariantColor
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                        lineHeight: 1.3
                        Layout.fillWidth: true
                    }

                    // Energy Capacity Bar
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: qsTr("Full charge capacity: %1 Wh").arg(PowerModel.energyFullWh.toFixed(1))
                                color: Theme.onSurfaceColor
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: qsTr("Design: %1 Wh").arg(PowerModel.energyDesignWh.toFixed(1))
                                color: Theme.onSurfaceVariantColor
                                font.pixelSize: 11
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 6
                            radius: 3
                            color: "#181a1d"

                            Rectangle {
                                width: parent.width * Math.min(1.0, Math.max(0.05, PowerModel.healthPercentage / 100.0))
                                height: parent.height
                                radius: 3
                                color: PowerModel.healthPercentage >= 80 ? "#22c55e" : "#eab308"
                            }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 2. Volumetric Live Telemetry Grid (Tactile Cards with depth & icons)
    // =========================================================================
    SettingsGroup {
        title: qsTr("Live telemetry & diagnostics")

        GridLayout {
            Layout.fillWidth: true
            columns: 3
            rowSpacing: 10
            columnSpacing: 10

            // Metric 1: Cycle Count
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 74
                radius: 10
                color: Theme.surfaceContainer
                border.color: Theme.outlineVariant
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Rectangle {
                        implicitWidth: 36
                        implicitHeight: 36
                        radius: 18
                        color: Theme.surfaceContainerHighest
                        GfIcon { anchors.centerIn: parent; name: "motion"; size: 16; color: Theme.primary }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: qsTr("Cycle count"); color: Theme.onSurfaceVariantColor; font.pixelSize: 11 }
                        Text { text: PowerModel.cycleCount + qsTr(" cycles"); color: Theme.onSurfaceColor; font.pixelSize: 13; font.weight: Font.Bold }
                        Text { text: qsTr("~19% of rated lifecycle"); color: Theme.onSurfaceVariantColor; font.pixelSize: 10; opacity: 0.8 }
                    }
                }
            }

            // Metric 2: Power Draw
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 74
                radius: 10
                color: Theme.surfaceContainer
                border.color: Theme.outlineVariant
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Rectangle {
                        implicitWidth: 36
                        implicitHeight: 36
                        radius: 18
                        color: Theme.surfaceContainerHighest
                        GfIcon { anchors.centerIn: parent; name: "power"; size: 16; color: Theme.primary }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: qsTr("Current power draw"); color: Theme.onSurfaceVariantColor; font.pixelSize: 11 }
                        Text { text: PowerModel.energyRateW.toFixed(1) + " W"; color: Theme.onSurfaceColor; font.pixelSize: 13; font.weight: Font.Bold }
                        Text { text: PowerModel.batteryState === "charging" ? qsTr("Charging rate") : qsTr("Discharge rate"); color: Theme.onSurfaceVariantColor; font.pixelSize: 10; opacity: 0.8 }
                    }
                }
            }

            // Metric 3: Voltage
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 74
                radius: 10
                color: Theme.surfaceContainer
                border.color: Theme.outlineVariant
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Rectangle {
                        implicitWidth: 36
                        implicitHeight: 36
                        radius: 18
                        color: Theme.surfaceContainerHighest
                        GfIcon { anchors.centerIn: parent; name: "sparkles"; size: 16; color: Theme.primary }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: qsTr("Pack voltage"); color: Theme.onSurfaceVariantColor; font.pixelSize: 11 }
                        Text { text: PowerModel.voltageV.toFixed(2) + " V"; color: Theme.onSurfaceColor; font.pixelSize: 13; font.weight: Font.Bold }
                        Text { text: qsTr("Nominal 4-cell pack"); color: Theme.onSurfaceVariantColor; font.pixelSize: 10; opacity: 0.8 }
                    }
                }
            }

            // Metric 4: Technology & Chemistry
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 74
                radius: 10
                color: Theme.surfaceContainer
                border.color: Theme.outlineVariant
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Rectangle {
                        implicitWidth: 36
                        implicitHeight: 36
                        radius: 18
                        color: Theme.surfaceContainerHighest
                        GfIcon { anchors.centerIn: parent; name: "cpu"; size: 16; color: Theme.primary }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: qsTr("Technology & Vendor"); color: Theme.onSurfaceVariantColor; font.pixelSize: 11 }
                        Text { text: PowerModel.technology; color: Theme.onSurfaceColor; font.pixelSize: 13; font.weight: Font.Bold }
                        Text { text: PowerModel.vendor; color: Theme.onSurfaceVariantColor; font.pixelSize: 10; opacity: 0.8 }
                    }
                }
            }

            // Metric 5: Estimated Lifespan
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 74
                radius: 10
                color: Theme.surfaceContainer
                border.color: Theme.outlineVariant
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Rectangle {
                        implicitWidth: 36
                        implicitHeight: 36
                        radius: 18
                        color: Theme.surfaceContainerHighest
                        GfIcon { anchors.centerIn: parent; name: "moon"; size: 16; color: Theme.primary }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: qsTr("Expected lifespan"); color: Theme.onSurfaceVariantColor; font.pixelSize: 11 }
                        Text { text: qsTr("~2+ years"); color: Theme.onSurfaceColor; font.pixelSize: 13; font.weight: Font.Bold }
                        Text { text: qsTr("Healthy cell chemistry"); color: Theme.onSurfaceVariantColor; font.pixelSize: 10; opacity: 0.8 }
                    }
                }
            }

            // Metric 6: Hardware Limit
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 74
                radius: 10
                color: Theme.surfaceContainer
                border.color: Theme.outlineVariant
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    Rectangle {
                        implicitWidth: 36
                        implicitHeight: 36
                        radius: 18
                        color: Theme.surfaceContainerHighest
                        GfIcon { anchors.centerIn: parent; name: "sliders"; size: 16; color: Theme.primary }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text { text: qsTr("Hardware charge limit"); color: Theme.onSurfaceVariantColor; font.pixelSize: 11 }
                        Text { text: PowerModel.chargeLimit + "%"; color: Theme.onSurfaceColor; font.pixelSize: 13; font.weight: Font.Bold }
                        Text { text: PowerModel.chargeLimit === 80 ? qsTr("Battery care active") : qsTr("Full charge mode"); color: Theme.onSurfaceVariantColor; font.pixelSize: 10; opacity: 0.8 }
                    }
                }
            }
        }
    }

    // =========================================================================
    // 3. Volumetric Battery Protection Switch
    // =========================================================================
    SettingsGroup {
        title: qsTr("Hardware protection")

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: protectRow.implicitHeight + 28
            radius: 12
            color: Theme.surfaceContainer
            border.color: PowerModel.chargeLimit === 80 ? Theme.primary : Theme.outlineVariant
            border.width: 1

            Behavior on border.color { ColorAnimation { duration: 150 } }

            RowLayout {
                id: protectRow
                anchors.fill: parent
                anchors.margins: 16
                spacing: 16

                Rectangle {
                    implicitWidth: 42
                    implicitHeight: 42
                    radius: 21
                    color: PowerModel.chargeLimit === 80 ? "#122a1c" : Theme.surfaceContainerHighest
                    border.color: PowerModel.chargeLimit === 80 ? "#22c55e" : Theme.outlineVariant
                    border.width: 1

                    GfIcon {
                        anchors.centerIn: parent
                        name: "power"
                        size: 20
                        color: PowerModel.chargeLimit === 80 ? "#4ade80" : Theme.onSurfaceColor
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    Text {
                        text: qsTr("Battery Care (Limit charging to 80%)")
                        color: Theme.onSurfaceColor
                        font.pixelSize: 14
                        font.weight: Font.Bold
                    }

                    Text {
                        text: qsTr("Stops charging at 80% to protect the battery chemistry from sustained high voltage stress when plugged in.")
                        color: Theme.onSurfaceVariantColor
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                GfSwitch {
                    checked: PowerModel.chargeLimit === 80
                    onToggled: {
                        PowerModel.chargeLimit = checked ? 80 : 100
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        PowerModel.refresh()
    }
}
