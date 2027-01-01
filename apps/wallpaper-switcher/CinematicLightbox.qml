import QtQuick
import QtQuick.Controls

Item {
    id: lightbox
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    height: 260

    property var wallpapers: []
    property int currentIndex: 0
    property bool isLoading: false
    property bool isLiquidGlass: false
    property bool isDarkScheme: true

    signal itemAuditioned(var item, int index)
    signal itemActivated(var item)
    signal itemManageRequested(var item, int index)

    // Horizontal Track ListView - Pure floating cards without any shelf/box container
    ListView {
        id: trackView
        anchors.fill: parent
        orientation: ListView.Horizontal
        spacing: 22
        clip: false

        model: lightbox.wallpapers

        preferredHighlightBegin: (width - 340) / 2
        preferredHighlightEnd: (width - 340) / 2
        highlightRangeMode: ListView.StrictlyEnforceRange
        highlightMoveDuration: 240

        onModelChanged: Qt.callLater(() => lightbox.syncViewToCurrent(true))

        delegate: LightboxTile {
            id: tileDelegate
            required property var modelData
            required property int index

            itemData: modelData
            isFocused: index === trackView.currentIndex
            isLiquidGlass: lightbox.isLiquidGlass

            onAuditionRequested: {
                trackView.currentIndex = index;
                lightbox.currentIndex = index;
                lightbox.itemAuditioned(modelData, index);
            }

            onApplyRequested: {
                lightbox.itemActivated(modelData);
            }

            onManageRequested: {
                lightbox.itemManageRequested(modelData, index);
            }
        }


        // Mouse Wheel & Trackpad Scrolling with single-step guard
        property int wheelDeltaAccumulator: 0

        MouseArea {
            anchors.fill: parent
            z: -1
            onWheel: (wheel) => {
                wheel.accepted = true;
                const delta = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x;
                trackView.wheelDeltaAccumulator += delta;
                const threshold = 120;
                if (trackView.wheelDeltaAccumulator <= -threshold) {
                    lightbox.stepNext();
                    trackView.wheelDeltaAccumulator = 0;
                } else if (trackView.wheelDeltaAccumulator >= threshold) {
                    lightbox.stepPrev();
                    trackView.wheelDeltaAccumulator = 0;
                }
            }
        }
    }

    function syncViewToCurrent(instant) {
        if (!lightbox.wallpapers || lightbox.wallpapers.length === 0) {
            lightbox.currentIndex = 0;
            trackView.currentIndex = 0;
            return;
        }
        const target = Math.max(0, Math.min(lightbox.currentIndex, lightbox.wallpapers.length - 1));
        if (lightbox.currentIndex !== target) {
            lightbox.currentIndex = target;
        }
        if (instant)
            trackView.highlightMoveDuration = 0;
        trackView.currentIndex = target;
        trackView.positionViewAtIndex(target, ListView.Center);
        if (instant)
            Qt.callLater(() => { trackView.highlightMoveDuration = 240; });
        lightbox.triggerCurrentAudition();
    }

    onWallpapersChanged: {
        Qt.callLater(() => lightbox.syncViewToCurrent(true));
    }

    onCurrentIndexChanged: {
        if (lightbox.wallpapers && lightbox.currentIndex >= 0 && lightbox.currentIndex < lightbox.wallpapers.length) {
            if (trackView.currentIndex !== lightbox.currentIndex) {
                trackView.currentIndex = lightbox.currentIndex;
                trackView.positionViewAtIndex(lightbox.currentIndex, ListView.Center);
            }
            lightbox.triggerCurrentAudition();
        }
    }

    // Empty state indicator
    Rectangle {
        anchors.centerIn: parent
        width: 320
        height: 60
        radius: 16
        color: Qt.rgba(0.07, 0.08, 0.11, 0.9)
        border.color: Qt.rgba(1, 1, 1, 0.08)
        border.width: 1
        visible: (!lightbox.wallpapers || lightbox.wallpapers.length === 0) && !lightbox.isLoading

        Text {
            anchors.centerIn: parent
            text: "No wallpapers found"
            font.family: "JetBrains Mono, monospace"
            font.pixelSize: 13
            color: "#94a3b8"
        }
    }

    function stepNext() {
        if (trackView.currentIndex < lightbox.wallpapers.length - 1) {
            trackView.currentIndex++;
            lightbox.currentIndex = trackView.currentIndex;
            triggerCurrentAudition();
        }
    }

    function stepPrev() {
        if (trackView.currentIndex > 0) {
            trackView.currentIndex--;
            lightbox.currentIndex = trackView.currentIndex;
            triggerCurrentAudition();
        }
    }

    function triggerCurrentAudition() {
        if (lightbox.wallpapers && lightbox.wallpapers.length > 0 && lightbox.currentIndex >= 0 && lightbox.currentIndex < lightbox.wallpapers.length) {
            lightbox.itemAuditioned(lightbox.wallpapers[lightbox.currentIndex], lightbox.currentIndex);
        }
    }
}
