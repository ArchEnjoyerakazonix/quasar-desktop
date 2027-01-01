pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * SliderControl.qml — Aurora Glass slider.
 *
 * Inset glass track with hairline, vertical accent gradient fill, knocked-out
 * leading glyph and a mono percentage readout.
 */
Item {
    id: root

    property string icon: ""
    property real value: 0.0
    property real minValue: 0.0
    property real maxValue: 1.0
    property real step: 0.01
    property bool isMuted: false
    property string label: ""
    property bool iconInteractive: true

    signal moved(real val)
    signal iconClicked()
    /// Emitted when the label is clicked. Used by the audio sliders to open
    /// their device picker: the device belongs to the control that sets its
    /// volume, not to a separate row underneath it.
    signal labelClicked()

    /// Shows the chevron and makes the label a target.
    property bool labelExpandable: false
    property bool labelExpanded: false

    readonly property real span: Math.max(0.0001, root.maxValue - root.minValue)
    readonly property real position: Math.max(0.0, Math.min(1.0, (root.value - root.minValue) / root.span))
    readonly property int percent: Math.round(root.value * 100)

    implicitWidth: 280
    implicitHeight: 52

    ColumnLayout {
        anchors.fill: parent
        // The caption belongs to the track under it, not to the slider above:
        // tightening this is what stops each label from floating in the middle
        // of the gap between two controls.
        spacing: 2

        // Top Row: Label + Percentage
        RowLayout {
            Layout.fillWidth: true
            visible: root.label !== ""

            Item {
                Layout.fillWidth: true
                implicitHeight: labelRow.implicitHeight

                RowLayout {
                    id: labelRow
                    anchors.fill: parent
                    spacing: 3

                    StyledText {
                        text: root.label
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        color: (root.labelExpandable && labelArea.containsMouse)
                            ? CCTheme.textPrimary : CCTheme.textSecondary
                        elide: Text.ElideRight
                        Behavior on color { ColorAnimation { duration: CCTheme.durFast } }
                    }

                    MaterialSymbol {
                        visible: root.labelExpandable
                        iconSize: 13
                        text: root.labelExpanded ? "expand_less" : "expand_more"
                        color: labelArea.containsMouse ? CCTheme.textPrimary : CCTheme.textTertiary
                    }

                    Item { Layout.fillWidth: true }
                }

                MouseArea {
                    id: labelArea
                    anchors.fill: parent
                    enabled: root.labelExpandable
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.labelClicked()
                }
            }

            StyledText {
                text: root.isMuted ? "Muted" : `${root.percent}%`
                font.family: AppearanceService.fontFamilyMono
                // A hair under the label: the readout is a confirmation of the
                // track under it, not a second heading competing with the name.
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: root.isMuted ? AppearanceService.colError : (root.percent > 0 ? CCTheme.textPrimary : CCTheme.textTertiary)
            }
        }

        // Sleek Glass Slider Bar
        Rectangle {
            id: track
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            radius: 15
            antialiasing: true
            clip: true
            color: sliderMouse.containsMouse ? CCTheme.sliderTrackHover : CCTheme.sliderTrack
            border.width: AppearanceService.isLiquidGlass ? 1 : 0
            border.color: AppearanceService.glassRimSoft

            Behavior on color { ColorAnimation { duration: CCTheme.durFast } }

            LiquidGlassOverlay {
                radius: track.radius
                sheenOpacity: 0.14
                showBorder: false
            }

            // Fill Bar — sleek neutral frosted pill (Apple/macOS CC style)
            Rectangle {
                id: fill
                height: parent.height
                width: Math.max(30, root.position * track.width)
                radius: track.radius
                antialiasing: true
                color: root.isMuted ? CCTheme.sliderFillMuted : CCTheme.sliderFill

                Behavior on color { ColorAnimation { duration: CCTheme.durFast } }
            }

            // Glyph Icon badge on left
            Rectangle {
                id: iconBtn
                anchors.left: parent.left
                anchors.leftMargin: 3
                anchors.verticalCenter: parent.verticalCenter
                width: 24
                height: 24
                radius: 12
                color: root.isMuted ? Qt.rgba(1, 1, 1, 0.25) : (root.position > 0.15 ? Qt.rgba(0, 0, 0, 0.08) : (iconMouse.containsMouse ? CCTheme.hoverStrong : CCTheme.controlOff))
                border.width: 0

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: root.icon
                    iconSize: 14
                    color: root.isMuted ? "#FFFFFF" : (root.position > 0.15 ? CCTheme.sliderGlyphOn : CCTheme.textSecondary)
                }

                MouseArea {
                    id: iconMouse
                    anchors.fill: parent
                    enabled: root.iconInteractive
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.iconClicked();
                    }
                }
            }

            // Interactive Drag Area
            MouseArea {
                id: sliderMouse
                anchors.fill: parent
                anchors.leftMargin: 28
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                function updateFromX(mouseX) {
                    var availableW = track.width;
                    var ratio = Math.max(0.0, Math.min(1.0, mouseX / availableW));
                    var newVal = root.minValue + ratio * root.span;
                    root.moved(newVal);
                }

                onPressed: (mouse) => updateFromX(mouse.x + 28)
                onPositionChanged: (mouse) => {
                    if (pressed) updateFromX(mouse.x + 28);
                }
                onWheel: (wheel) => {
                    var delta = (wheel.angleDelta.y > 0 ? 0.04 : -0.04) * root.span;
                    var target = Math.max(root.minValue, Math.min(root.maxValue, root.value + delta));
                    root.moved(target);
                }
            }
        }
    }
}
