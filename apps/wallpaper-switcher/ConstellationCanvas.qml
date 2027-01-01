import QtQuick
import QtQuick.Controls

Item {
    id: canvasArea
    anchors.fill: parent

    property var wallpapers: []
    property var focusedItem: null
    property int focusedIndex: 0

    signal wallpaperSelected(var item)
    signal wallpaperFocused(var item, int index)

    // Pre-calculated astronomical constellation anchors (relative to screen center)
    readonly property var constellationAnchors: [
        // Left Wing (Orion / Cygnus)
        { relX: -0.42, relY: -0.32, hub: true, label: "ORION_HUB", color: "#00f0ff" },
        { relX: -0.30, relY: -0.22, hub: true, label: "ORION_HUB", color: "#00f0ff" },
        { relX: -0.45, relY: -0.05, hub: false, label: "ANDROMEDA_ARCH", color: "#00f0ff" },
        { relX: -0.35, relY: -0.08, hub: false, label: "CYGNUS_FLOW", color: "#ff0077" },
        { relX: -0.38, relY: 0.12, hub: false, label: "CYGNUS_PUB", color: "#ff0077" },
        { relX: -0.32, relY: 0.28, hub: false, label: "ANDROMEDA_ARCH", color: "#00f0ff" },
        { relX: -0.43, relY: 0.38, hub: false, label: "ORION_HUB", color: "#00f0ff" },
        { relX: -0.22, relY: 0.16, hub: true, label: "ORION_HUB", color: "#00f0ff" },
        { relX: -0.16, relY: 0.32, hub: false, label: "DELTA_FLOW", color: "#00f0ff" },
        { relX: -0.08, relY: 0.38, hub: false, label: "MUSIUMA", color: "#ff0077" },
        { relX: -0.16, relY: -0.38, hub: false, label: "CYGNUS_FLOW", color: "#00f0ff" },
        { relX: -0.06, relY: -0.30, hub: false, label: "ANDROMEDA_ARCH", color: "#00f0ff" },

        // Right Wing (Cygnus / Lyra)
        { relX: 0.08, relY: -0.38, hub: false, label: "CYGNUS_FLOW", color: "#ff0077" },
        { relX: 0.18, relY: -0.28, hub: false, label: "DONUNIS_FLOVN", color: "#00f0ff" },
        { relX: 0.22, relY: -0.22, hub: true, label: "CYGNUS_FLOW", color: "#00f0ff" },
        { relX: 0.38, relY: -0.32, hub: false, label: "CARKINGL_REBTT", color: "#00f0ff" },
        { relX: 0.44, relY: -0.18, hub: false, label: "CYGNUS_FLOW", color: "#00f0ff" },
        { relX: 0.46, relY: -0.08, hub: false, label: "CYGNUS_FLOW", color: "#ff0077" },
        { relX: 0.41, relY: 0.12, hub: true, label: "CYGNUS_FLOW", color: "#00f0ff" },
        { relX: 0.22, relY: 0.22, hub: true, label: "ANDROMEDA_ARCH", color: "#00f0ff" },
        { relX: 0.06, relY: 0.32, hub: false, label: "ORRAGNO_FLOW", color: "#ff0077" },
        { relX: 0.26, relY: 0.32, hub: false, label: "ONSCAI_BXM", color: "#00f0ff" },
        { relX: 0.42, relY: 0.32, hub: false, label: "CYGNUS_FLOW", color: "#00f0ff" },
        { relX: 0.46, relY: 0.36, hub: false, label: "CYGNUS_FLOW", color: "#00f0ff" }
    ]

    // Calculate absolute positions
    function getNodePos(index) {
        const cx = canvasArea.width / 2;
        const cy = canvasArea.height / 2;
        const anchor = constellationAnchors[index % constellationAnchors.length];
        
        // Add harmonic spiral offset if collection is larger than anchor list
        const loop = Math.floor(index / constellationAnchors.length);
        const spread = 1.0 + (loop * 0.12);

        return {
            x: cx + (anchor.relX * (canvasArea.width * 0.95) * spread),
            y: cy + (anchor.relY * (canvasArea.height * 0.85) * spread),
            hub: anchor.hub,
            label: anchor.label,
            color: anchor.color
        };
    }

    // Canvas for Glowing Constellation Vector Lines
    Canvas {
        id: lineCanvas
        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);

            const count = Math.min(canvasArea.wallpapers.length, canvasArea.constellationAnchors.length * 2);
            if (count < 2) return;

            // 1. Draw glowing background lines
            ctx.lineWidth = 1.5;
            ctx.lineCap = "round";

            for (let i = 0; i < count; i++) {
                const p1 = canvasArea.getNodePos(i);

                // Connect to next in cluster chain
                const nextIdx = (i + 1) % count;
                const p2 = canvasArea.getNodePos(nextIdx);

                // Glow shadow
                ctx.shadowColor = (i % 2 === 0) ? "#00f0ff" : "#ff0077";
                ctx.shadowBlur = 8;
                ctx.strokeStyle = (i % 2 === 0) ? "#00f0ffa0" : "#ff007790";

                ctx.beginPath();
                ctx.moveTo(p1.x, p1.y);
                ctx.lineTo(p2.x, p2.y);
                ctx.stroke();

                // Cross-connections to hubs for geometric web look
                if (p1.hub && (i + 3) < count) {
                    const p3 = canvasArea.getNodePos(i + 3);
                    ctx.shadowBlur = 4;
                    ctx.strokeStyle = "#7928ca60";
                    ctx.beginPath();
                    ctx.moveTo(p1.x, p1.y);
                    ctx.lineTo(p3.x, p3.y);
                    ctx.stroke();
                }
            }
        }
    }

    // Repaint lines on resize
    onWidthChanged: lineCanvas.requestPaint()
    onHeightChanged: lineCanvas.requestPaint()
    onWallpapersChanged: lineCanvas.requestPaint()

    // Interactive Star Nodes
    Repeater {
        id: nodeRepeater
        model: Math.min(canvasArea.wallpapers.length, canvasArea.constellationAnchors.length * 2)

        delegate: StarNode {
            id: nodeItem
            required property int index

            readonly property var pos: canvasArea.getNodePos(index)
            readonly property var itemData: canvasArea.wallpapers[index]

            x: pos.x - (width / 2)
            y: pos.y - (height / 2)

            wallpaperData: itemData
            isHub: pos.hub
            isFocused: index === canvasArea.focusedIndex
            starColor: (itemData && itemData.color) ? itemData.color : pos.color
            starLabel: pos.label

            onFocused: {
                canvasArea.focusedIndex = index;
                canvasArea.wallpaperFocused(itemData, index);
            }

            onSelected: {
                canvasArea.wallpaperSelected(itemData);
            }
        }
    }
}
