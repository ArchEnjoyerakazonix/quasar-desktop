import QtQuick
import QtQuick.Controls

Item {
    id: deck
    anchors.fill: parent

    property var wallpapers: []
    property int currentIndex: 0
    property real visualOffset: 0.0

    signal itemActivated(var item)
    signal itemSelected(var item, int index)

    readonly property int cardWidth: 520
    readonly property int cardHeight: 320
    readonly property int totalCount: wallpapers.length

    // Single smooth master animator for the deck
    Behavior on visualOffset {
        NumberAnimation {
            duration: 280
            easing.type: Easing.OutCubic
        }
    }

    onCurrentIndexChanged: {
        visualOffset = currentIndex;
        if (wallpapers.length > 0 && currentIndex >= 0 && currentIndex < wallpapers.length) {
            deck.itemSelected(wallpapers[currentIndex], currentIndex);
        }
    }

    // Mouse Wheel / Trackpad Scroll Navigation
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true

        onWheel: (wheel) => {
            if (wheel.angleDelta.y < 0 || wheel.angleDelta.x < 0) {
                deck.stepNext();
            } else if (wheel.angleDelta.y > 0 || wheel.angleDelta.x > 0) {
                deck.stepPrev();
            }
        }
    }

    function stepNext() {
        if (deck.currentIndex < deck.totalCount - 1) {
            deck.currentIndex++;
        }
    }

    function stepPrev() {
        if (deck.currentIndex > 0) {
            deck.currentIndex--;
        }
    }

    // Mathematical continuous 3D coordinate function (Zero jumps, Zero glitches)
    function calcCardX(d) {
        const cx = (deck.width - deck.cardWidth) / 2;
        const centerSpan = deck.cardWidth * 0.54; // Spacing between center and first flanking card
        const deckFanStep = 75;                   // Tight cascading overlap for the right deck
        const leftFanStep = 160;                  // Spacing for left receding cards

        if (d >= 0) {
            // Center & Right cards
            const firstStep = Math.min(d, 1.0) * centerSpan;
            const extraSteps = Math.max(0.0, d - 1.0) * deckFanStep;
            return cx + firstStep + extraSteps;
        } else {
            // Left cards
            const firstStep = Math.max(d, -1.0) * centerSpan;
            const extraSteps = Math.min(0.0, d + 1.0) * leftFanStep;
            return cx + firstStep + extraSteps;
        }
    }

    // Virtualized Deck Renderer: only instantiate visible cards
    Repeater {
        id: cardRepeater
        model: deck.totalCount

        delegate: Item {
            id: cardDelegate
            required property int index

            readonly property var itemData: deck.wallpapers[index]
            readonly property real d: index - deck.visualOffset
            readonly property bool isFocal: Math.abs(d) < 0.5

            // Only render cards within active view frustum
            visible: d >= -4.5 && d <= 7.5

            width: deck.cardWidth
            height: deck.cardHeight

            // 1. Continuous smooth horizontal X coordinate
            x: deck.calcCardX(d)
            y: (deck.height - deck.cardHeight) / 2 + 10

            // 2. Strict Z-Order: center card is at 1000, cascading down symmetrically
            z: Math.round(1000 - Math.abs(d) * 100)

            // 3. Continuous 3D Perspective Rotation (Zero lag, directly bound to d)
            transform: [
                Rotation {
                    origin.x: d > 0 ? 0 : cardDelegate.width
                    origin.y: cardDelegate.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: {
                        const maxAngle = 44.0;
                        return Math.max(-maxAngle, Math.min(maxAngle, cardDelegate.d * maxAngle));
                    }
                },
                Scale {
                    origin.x: cardDelegate.width / 2
                    origin.y: cardDelegate.height / 2
                    xScale: Math.max(0.78, 1.0 - Math.abs(cardDelegate.d) * 0.04)
                    yScale: xScale
                }
            ]

            // Card Body Visual
            Rectangle {
                id: cardVisual
                anchors.fill: parent
                radius: 16
                color: "#0a0c14"
                clip: true
                border.color: cardDelegate.isFocal ? "#ffffff" : "#ffffff18"
                border.width: cardDelegate.isFocal ? 2.5 : 1

                // Drop shadow
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width + 14
                    height: parent.height + 14
                    radius: 20
                    color: "#000000"
                    opacity: cardDelegate.isFocal ? 0.65 : 0.35
                    z: -1
                }

                // Thumbnail Image
                Image {
                    anchors.fill: parent
                    source: cardDelegate.itemData ? cardDelegate.itemData.thumbUrl : ""
                    sourceSize.width: 720
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: cardDelegate.isFocal ? 1.0 : Math.max(0.45, 0.90 - Math.abs(cardDelegate.d) * 0.08)
                }

                // 3D Depth shading overlay (darkens as it recedes into deck)
                Rectangle {
                    anchors.fill: parent
                    radius: 16
                    color: "#000000"
                    opacity: cardDelegate.isFocal ? 0.0 : Math.min(0.55, Math.abs(cardDelegate.d) * 0.12)
                }

                // Video Badge
                Rectangle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 14
                    width: 26
                    height: 26
                    radius: 13
                    color: "#000000b0"
                    border.color: "#ffffff30"
                    border.width: 1
                    visible: cardDelegate.itemData && cardDelegate.itemData.isVideo

                    Text {
                        anchors.centerIn: parent
                        text: "▶"
                        font.pixelSize: 10
                        color: "#00f0ff"
                    }
                }
            }

            // Click Interaction
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (cardDelegate.isFocal) {
                        deck.itemActivated(cardDelegate.itemData);
                    } else {
                        deck.currentIndex = cardDelegate.index;
                    }
                }
            }
        }
    }
}
