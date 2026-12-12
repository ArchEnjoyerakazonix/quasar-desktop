import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

PageScaffold {
    id: page

    // Track which items are expanded
    property var expandedMap: ({})

    function isItemExpanded(idx) {
        return !!expandedMap[idx];
    }

    function toggleItem(idx) {
        let copy = Object.assign({}, expandedMap);
        copy[idx] = !copy[idx];
        expandedMap = copy;
    }

    // =========================================================================
    // Frequently Asked Questions & Best Practices (Readable Typography & Spacing)
    // =========================================================================
    SettingsGroup {
        title: qsTr("Frequently asked questions")

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10

            Repeater {
                model: [
                    {
                        q: qsTr("How can I maximize my laptop battery's total lifespan?"),
                        a: qsTr("Enable «Battery Care» (80% charge limit). Lithium-ion battery cells experience minimal chemical degradation when maintained between 20% and 80% state of charge, doubling the long-term cycle life of the battery.")
                    },
                    {
                        q: qsTr("Is it harmful to leave the laptop constantly plugged into AC power?"),
                        a: qsTr("At a 100% full charge, constant AC voltage creates high cell potential (~4.25V) and parasitic thermal stress, accelerating capacity loss. Enabling the 80% charge limit relieves cell tension and makes continuous AC operation completely safe.")
                    },
                    {
                        q: qsTr("Should I ever discharge the battery to 0% to calibrate it?"),
                        a: qsTr("No. Modern lithium-ion batteries do not suffer from the «memory effect». Deep discharges to 0% cause severe anode stress and can trigger emergency low-voltage lockouts. Always plug in before reaching 15–20%.")
                    },
                    {
                        q: qsTr("How do high temperatures and cooling affect battery wear?"),
                        a: qsTr("Heat above 35°C during intense workloads (gaming, rendering, compiling) breaks down the electrolyte exponentially faster. Ensure intake and exhaust vents are unblocked and avoid using the laptop on soft bedding or carpets.")
                    },
                    {
                        q: qsTr("Does fast charging degrade the battery faster?"),
                        a: qsTr("Yes, ultra-fast charging creates higher internal thermal resistance and accelerates lithium plating. For daily plugged-in laptop use, standard rate charging combined with the 80% threshold provides maximum longevity.")
                    },
                    {
                        q: qsTr("What is the best way to store a laptop not in use for months?"),
                        a: qsTr("Discharge or charge the battery to around 50–60%, shut the device down completely, and store it in a cool, dry place (~15–20°C). Never store a laptop at 0% or 100% for long durations.")
                    },
                    {
                        q: qsTr("How do Linux CPU power profiles interact with battery runtime?"),
                        a: qsTr("Switching to «Power Saver» activates Energy Performance Preference (EPP) power scaling in intel_pstate, reduces background boosting, limits aggressive turbo states, and extends runtime by 35–45%.")
                    },
                    {
                        q: qsTr("Is it safe to use third-party USB-C PD chargers?"),
                        a: qsTr("Yes, provided the charger supports USB Power Delivery 3.0/3.1 and matches your laptop's required wattage (typically 65W–100W). Avoid low-quality non-certified adapters with noisy voltage ripples.")
                    },
                    {
                        q: qsTr("Why does battery capacity percentage fluctuate slightly over time?"),
                        a: qsTr("The battery fuel-gauge IC estimates capacity based on voltage curves, impedance tracking, and thermal readings. Minor variations (1–2%) across reboots and temperature shifts are completely normal.")
                    }
                ]

                delegate: Rectangle {
                    id: itemCard
                    required property var modelData
                    required property int index

                    readonly property bool expanded: page.isItemExpanded(index)

                    Layout.fillWidth: true
                    radius: Theme.radiusCard
                    color: Theme.surfaceContainer
                    border.color: expanded ? Theme.primary : Theme.outlineVariant
                    border.width: 1
                    clip: true

                    implicitHeight: cardCol.implicitHeight

                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    ColumnLayout {
                        id: cardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        spacing: 0

                        // Question Header Row (52px height, readable medium font)
                        Item {
                            Layout.fillWidth: true
                            implicitHeight: 52

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.toggleItem(itemCard.index)

                                Rectangle {
                                    anchors.fill: parent
                                    color: parent.containsMouse ? Theme.hoverLayer : "transparent"
                                    radius: Theme.radiusCard
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 18
                                spacing: 14

                                Text {
                                    text: itemCard.modelData.q
                                    color: Theme.onSurfaceColor
                                    font.pixelSize: 13
                                    font.weight: Font.Medium
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: "›"
                                    color: itemCard.expanded ? Theme.primary : Theme.onSurfaceVariantColor
                                    font.pixelSize: 20
                                    font.weight: Font.Normal
                                    rotation: itemCard.expanded ? 90 : 0
                                    Behavior on rotation { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                }
                            }
                        }

                        // Divider line when expanded
                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Theme.outlineVariant
                            opacity: 0.5
                            visible: itemCard.expanded
                        }

                        // Expandable Answer Body
                        Item {
                            Layout.fillWidth: true
                            implicitHeight: itemCard.expanded ? (answerText.implicitHeight + 28) : 0
                            clip: true
                            visible: implicitHeight > 0

                            Behavior on implicitHeight {
                                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                            }

                            Text {
                                id: answerText
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: 18
                                text: itemCard.modelData.a
                                color: Theme.onSurfaceVariantColor
                                font.pixelSize: 12
                                lineHeight: 1.4
                                wrapMode: Text.WordWrap
                                opacity: itemCard.expanded ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 150 } }
                            }
                        }
                    }
                }
            }
        }
    }
}
