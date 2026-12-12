pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../services"

Item {
    id: root

    readonly property bool hasActiveLayers: {
        const v = AmbientService.volumes;
        if (!v) return false;
        return (v.rain > 0.001 || v.thunder > 0.001 || v.campfire > 0.001 ||
                v.wind > 0.001 || v.forest > 0.001 || v.lofi > 0.001 ||
                v.vinyl > 0.001 || v.waves > 0.001 || v.alpha > 0.001 ||
                v.brown > 0.001 || v.snow > 0.001 || v.blizzard > 0.001);
    }

    readonly property bool isFullscreen: Boolean(Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.hasFullscreen)
    readonly property bool shouldRender: root.hasActiveLayers && !root.isFullscreen && AmbientService.effectsEnabled

    opacity: root.shouldRender ? 1.0 : 0.0
    visible: opacity > 0.001

    Behavior on opacity {
        NumberAnimation { duration: 800; easing.type: Easing.InOutQuad }
    }

    property real timeSeconds: 0.0
    NumberAnimation on timeSeconds {
        from: 0.0
        to: 36000.0
        duration: 36000000
        loops: Animation.Infinite
        running: root.visible
    }

    ShaderEffect {
        id: effect
        anchors.fill: parent

        property real u_time: root.timeSeconds
        property vector2d u_resolution: Qt.vector2d(root.width, root.height)

        property real u_rain: AmbientService.volumes ? (AmbientService.volumes.rain || 0.0) : 0.0
        property real u_thunder: AmbientService.volumes ? (AmbientService.volumes.thunder || 0.0) : 0.0
        property real u_fire: AmbientService.volumes ? (AmbientService.volumes.campfire || 0.0) : 0.0
        property real u_wind: AmbientService.volumes ? (AmbientService.volumes.wind || 0.0) : 0.0
        property real u_forest: AmbientService.volumes ? (AmbientService.volumes.forest || 0.0) : 0.0
        property real u_lofi: AmbientService.volumes ? Math.max(AmbientService.volumes.lofi || 0.0, (AmbientService.volumes.vinyl || 0.0) * 0.8) : 0.0
        property real u_waves: AmbientService.volumes ? (AmbientService.volumes.waves || 0.0) : 0.0
        property real u_alpha: AmbientService.volumes ? Math.max(AmbientService.volumes.alpha || 0.0, (AmbientService.volumes.brown || 0.0) * 0.7) : 0.0
        property real u_snow: AmbientService.volumes ? (AmbientService.volumes.snow || 0.0) : 0.0
        property real u_blizzard: AmbientService.volumes ? (AmbientService.volumes.blizzard || 0.0) : 0.0
        property real u_pad1: 0.0
        property real u_pad2: 0.0

        vertexShader: "shaders/ambient_canvas.vert.qsb"
        fragmentShader: "shaders/ambient_canvas.frag.qsb"

        Behavior on u_rain     { NumberAnimation { duration: 600 } }
        Behavior on u_thunder  { NumberAnimation { duration: 600 } }
        Behavior on u_fire     { NumberAnimation { duration: 600 } }
        Behavior on u_wind     { NumberAnimation { duration: 600 } }
        Behavior on u_forest   { NumberAnimation { duration: 600 } }
        Behavior on u_lofi     { NumberAnimation { duration: 600 } }
        Behavior on u_waves    { NumberAnimation { duration: 600 } }
        Behavior on u_alpha    { NumberAnimation { duration: 600 } }
        Behavior on u_snow     { NumberAnimation { duration: 600 } }
        Behavior on u_blizzard { NumberAnimation { duration: 600 } }
    }
}
