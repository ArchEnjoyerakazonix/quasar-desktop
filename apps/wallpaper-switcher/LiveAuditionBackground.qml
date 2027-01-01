import QtQuick
import QtQuick.Controls

Item {
    id: audition
    anchors.fill: parent

    property string previewSource: ""

    // Dual-buffered crossfade for seamless live wallpaper auditioning
    property string activeSourceA: ""
    property string activeSourceB: ""
    property bool showingA: true
    property bool pendingSwapToB: false
    property bool pendingSwapToA: false

    Timer {
        id: debounceTimer
        interval: 40
        repeat: false
        onTriggered: audition.commitSource()
    }

    onPreviewSourceChanged: {
        if (!previewSource || previewSource.length === 0) return;
        debounceTimer.restart();
    }

    function commitSource() {
        if (!previewSource || previewSource.length === 0) return;
        if (showingA) {
            pendingSwapToB = true;
            activeSourceB = previewSource;
            if (imageB.status === Image.Ready) {
                showingA = false;
                pendingSwapToB = false;
            }
        } else {
            pendingSwapToA = true;
            activeSourceA = previewSource;
            if (imageA.status === Image.Ready) {
                showingA = true;
                pendingSwapToA = false;
            }
        }
    }

    // Layer A
    Image {
        id: imageA
        anchors.fill: parent
        source: audition.activeSourceA
        sourceSize.width: 3840
        sourceSize.height: 2160
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        opacity: audition.showingA ? 1.0 : 0.0

        onStatusChanged: {
            if (status === Image.Ready && audition.pendingSwapToA) {
                audition.showingA = true;
                audition.pendingSwapToA = false;
            } else if (status === Image.Error) {
                audition.pendingSwapToA = false;
            }
        }

        Behavior on opacity {
            NumberAnimation { duration: 280; easing.type: Easing.InOutQuad }
        }
    }

    // Layer B
    Image {
        id: imageB
        anchors.fill: parent
        source: audition.activeSourceB
        sourceSize.width: 3840
        sourceSize.height: 2160
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        opacity: audition.showingA ? 0.0 : 1.0

        onStatusChanged: {
            if (status === Image.Ready && audition.pendingSwapToB) {
                audition.showingA = false;
                audition.pendingSwapToB = false;
            } else if (status === Image.Error) {
                audition.pendingSwapToB = false;
            }
        }

        Behavior on opacity {
            NumberAnimation { duration: 280; easing.type: Easing.InOutQuad }
        }
    }
}
