// qml/components/SliderRow.qml
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App

SettingRow {
    id: r
    property alias value: slider.value
    property alias from: slider.from
    property alias to: slider.to
    property alias stepSize: slider.stepSize
    property string suffix: ""

    // Emitted only for user drags/keyboard changes, never when `value` is
    // updated from the store -- that would write the value straight back.
    signal moved()

    Text {
        text: slider.value.toFixed(slider.stepSize < 1 ? 2 : 0) + r.suffix
        color: Theme.onSurfaceVariantColor
        font.pixelSize: Theme.fsCaption
        horizontalAlignment: Text.AlignRight
        Layout.preferredWidth: 54
    }

    Slider {
        id: slider
        Layout.preferredWidth: 180
        Layout.rightMargin: 12

        onMoved: r.moved()

        background: Rectangle {
            x: slider.leftPadding
            y: slider.topPadding + slider.availableHeight / 2 - height / 2
            width: slider.availableWidth
            height: 4
            radius: 2
            color: Theme.surfaceContainerHighest

            Rectangle {
                width: slider.visualPosition * parent.width
                height: parent.height
                radius: 2
                color: Theme.primary
            }
        }
        handle: Rectangle {
            x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
            y: slider.topPadding + slider.availableHeight / 2 - height / 2
            width: 16; height: 16; radius: 8
            color: Theme.primary
            scale: slider.pressed ? 1.15 : 1.0
            Behavior on scale { NumberAnimation { duration: Theme.durShort } }
        }
    }
}
