pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../../services"
import "../../widgets"

/**
 * ReadoutPopover.qml — the frame every bar readout opens into.
 *
 * One shell for all of them: same width, same corner, same arrival, same
 * header of icon, name and current value. What differs is the one thing under
 * the header that only that readout could show. A set of popovers that each
 * invented their own frame would read as eleven programs sharing a bar.
 */
PopupCard {
    id: root

    /// Material symbol for the header.
    property string symbol: "info"
    property string title: ""
    /// The current value, set large on the right of the header.
    property string headline: ""
    property string caption: ""

    /// 0..1 when the readout has a level worth showing; the header icon then
    /// wears it as a ring, so the card opens already saying how full the thing
    /// is before a single row is read.
    property real level: -1

    /// The part that is this readout's own.
    default property alias body: bodyColumn.data

    cardWidth: 300
    cardPadding: 14
    cardRadius: 16
    contentSpacing: 12
    centred: true
    weldable: true

    content: [
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Item {
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Qt.alpha(root.accent, 0.18)
                }

                // The ring is the level, drawn where the icon already is. It
                // costs no room and answers the question the card was opened
                // to ask.
                Shape {
                    anchors.fill: parent
                    visible: root.level >= 0
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: Qt.alpha(root.accent, 0.28)
                        strokeWidth: 2.5
                        PathAngleArc {
                            centerX: 17; centerY: 17; radiusX: 15.5; radiusY: 15.5
                            startAngle: 0; sweepAngle: 360
                        }
                    }

                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: root.accent
                        strokeWidth: 2.5
                        capStyle: ShapePath.RoundCap
                        PathAngleArc {
                            centerX: 17; centerY: 17; radiusX: 15.5; radiusY: 15.5
                            startAngle: -90
                            sweepAngle: 360 * Math.max(0, Math.min(1, root.level))

                            Behavior on sweepAngle {
                                NumberAnimation {
                                    duration: AppearanceService.anim.emphasized
                                    easing.type: Easing.Bezier
                                    easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                                }
                            }
                        }
                    }
                }

                MaterialSymbol {
                    anchors.centerIn: parent
                    iconSize: 16
                    text: root.symbol
                    color: root.accent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                StyledText {
                    text: root.title
                    font.pixelSize: AppearanceService.fontSize.medium
                    font.weight: AppearanceService.fontWeight.itemStrong
                    color: AppearanceService.colOnSurface
                }

                StyledText {
                    visible: root.caption !== ""
                    text: root.caption
                    font.pixelSize: AppearanceService.fontSize.small
                    color: AppearanceService.colOnSurfaceVariant
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            StyledText {
                visible: root.headline !== ""
                text: root.headline
                // Digits in the monospace face, like every other number in
                // this shell, so a changing value does not reflow the header.
                font.family: AppearanceService.fontFamilyMono
                font.pixelSize: AppearanceService.fontSize.huge
                font.weight: AppearanceService.fontWeight.cardTitle
                color: AppearanceService.colOnSurface
            }
        },

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: 2
            implicitHeight: 1
            // Fades out towards the edges rather than ruling a hard line
            // across the card.
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.alpha(root.accent, 0.35) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        },

        ColumnLayout {
            id: bodyColumn
            Layout.fillWidth: true
            Layout.topMargin: 2
            spacing: 10

            // The card arrives, then its contents do, a beat behind. Everything
            // landing at once reads as a picture being switched on; this reads
            // as something opening.
            opacity: root.effectiveOpen ? 1 : 0
            transform: Translate {
                y: root.effectiveOpen ? 0 : 10
                Behavior on y {
                    SequentialAnimation {
                        PauseAnimation { duration: root.effectiveOpen ? 80 : 0 }
                        NumberAnimation {
                            duration: AppearanceService.anim.emphasized
                            easing.type: Easing.Bezier
                            easing.bezierCurve: AppearanceService.anim.springCurve
                        }
                    }
                }
            }

            Behavior on opacity {
                SequentialAnimation {
                    PauseAnimation { duration: root.effectiveOpen ? 80 : 0 }
                    NumberAnimation {
                        duration: AppearanceService.anim.normal
                        easing.type: Easing.Bezier
                        easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                    }
                }
            }
        }
    ]
}
