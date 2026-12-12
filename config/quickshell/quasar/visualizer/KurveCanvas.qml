import QtQuick
import "../services"

Item {
    id: root

    property int mode: 0 // 0..5
    property string palette: "rainbow" // "rainbow", "sunset", "ice"
    property var rawValues: CavaService.values
    property int barCount: 24

    // Smoothed values buffer for buttery 60 FPS transitions
    property var smoothValues: []

    onRawValuesChanged: {
        if (!rawValues || rawValues.length === 0) return;
        if (typeof GlobalService !== "undefined" && !GlobalService.leftCenterOpen && !CavaService.widgetVisible) return;
        const n = rawValues.length;
        if (!smoothValues || smoothValues.length !== n) {
            smoothValues = new Array(n).fill(0);
        }
        for (let i = 0; i < n; i++) {
            const target = rawValues[i] || 0;
            const current = smoothValues[i] || 0;
            if (target >= current) {
                // Quick attack
                smoothValues[i] = current * 0.25 + target * 0.75;
            } else {
                // Smooth decay
                smoothValues[i] = current * 0.78 + target * 0.22;
            }
        }
        canvas.requestPaint();
    }

    Timer {
        id: idleDecayTimer
        interval: 33
        repeat: true
        running: CavaService.isIdle && smoothValues.some(v => v > 0.5)
        onTriggered: {
            let changed = false;
            for (let i = 0; i < smoothValues.length; i++) {
                if (smoothValues[i] > 0.1) {
                    smoothValues[i] *= 0.85;
                    changed = true;
                } else {
                    smoothValues[i] = 0;
                }
            }
            if (changed) canvas.requestPaint();
        }
    }

    Canvas {
        id: canvas
        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();

            const w = width;
            const h = height;
            if (w <= 0 || h <= 0) return;

            const n = root.smoothValues.length > 0 ? root.smoothValues.length : root.barCount;
            const vals = root.smoothValues.length === n ? root.smoothValues : new Array(n).fill(0);

            // Gradients definition
            let gradStroke;
            let gradFill;

            if (root.palette === "accent" || root.palette === "mono") {
                gradStroke = ctx.createLinearGradient(0, 0, w, 0);
                gradStroke.addColorStop(0.00, AppearanceService.colPrimary);
                gradStroke.addColorStop(1.00, AppearanceService.colPrimaryContainer || AppearanceService.colPrimary);

                gradFill = ctx.createLinearGradient(0, 0, 0, h);
                gradFill.addColorStop(0.00, Qt.alpha(AppearanceService.colPrimary, 0.45));
                gradFill.addColorStop(1.00, Qt.alpha(AppearanceService.colPrimary, 0.05));
            } else if (root.palette === "sunset") {
                gradStroke = ctx.createLinearGradient(0, 0, w, 0);
                gradStroke.addColorStop(0.00, "#FF520D");
                gradStroke.addColorStop(0.50, "#D11559");
                gradStroke.addColorStop(1.00, "#52128C");

                gradFill = ctx.createLinearGradient(0, 0, 0, h);
                gradFill.addColorStop(0.00, "rgba(255, 82, 13, 0.45)");
                gradFill.addColorStop(0.60, "rgba(209, 21, 89, 0.30)");
                gradFill.addColorStop(1.00, "rgba(82, 18, 140, 0.10)");
            } else if (root.palette === "ice") {
                gradStroke = ctx.createLinearGradient(0, 0, w, 0);
                gradStroke.addColorStop(0.00, "#E0F7FA");
                gradStroke.addColorStop(0.50, "#B2EBF2");
                gradStroke.addColorStop(1.00, "#80DEEA");

                gradFill = ctx.createLinearGradient(0, 0, 0, h);
                gradFill.addColorStop(0.00, "rgba(178, 235, 242, 0.35)");
                gradFill.addColorStop(1.00, "rgba(128, 222, 234, 0.05)");
            } else {
                // Rainbow Spectrum (Exact match with KDE Kurve screenshot)
                gradStroke = ctx.createLinearGradient(0, 0, w, 0);
                gradStroke.addColorStop(0.00, "#FF6E40"); // Warm orange
                gradStroke.addColorStop(0.20, "#FFD54F"); // Yellow
                gradStroke.addColorStop(0.40, "#69F0AE"); // Lime/green
                gradStroke.addColorStop(0.60, "#40C4FF"); // Cyan
                gradStroke.addColorStop(0.80, "#7C4DFF"); // Purple
                gradStroke.addColorStop(1.00, "#FF4081"); // Pink

                gradFill = ctx.createLinearGradient(0, 0, 0, h);
                gradFill.addColorStop(0.00, "rgba(64, 196, 255, 0.40)");
                gradFill.addColorStop(0.50, "rgba(124, 77, 255, 0.25)");
                gradFill.addColorStop(1.00, "rgba(255, 64, 129, 0.08)");
            }

            const spacing = 3.5;
            const barW = Math.max(2, (w - (n - 1) * spacing) / n);
            const radius = barW / 2;

            // ── Mode 0: Mirrored Rainbow Capsules (Top-Left) ────────────────
            if (root.mode === 0) {
                ctx.lineCap = "round";
                ctx.lineWidth = barW;
                ctx.strokeStyle = gradStroke;

                const cy = h / 2;
                for (let i = 0; i < n; i++) {
                    const norm = Math.min(1.0, (vals[i] || 0) / 100.0);
                    const bh = Math.max(radius, norm * (cy - radius - 2));
                    const x = i * (barW + spacing) + radius;

                    ctx.beginPath();
                    ctx.moveTo(x, cy - bh);
                    ctx.lineTo(x, cy + bh);
                    ctx.stroke();
                }
            }

            // ── Mode 1: Bottom Rainbow Bars (Top-Right) ────────────────────
            else if (root.mode === 1) {
                ctx.lineCap = "round";
                ctx.lineWidth = barW;
                ctx.strokeStyle = gradStroke;

                const yBot = h - radius;
                for (let i = 0; i < n; i++) {
                    const norm = Math.min(1.0, (vals[i] || 0) / 100.0);
                    const bh = Math.max(radius, norm * (h - barW - 4));
                    const x = i * (barW + spacing) + radius;

                    ctx.beginPath();
                    ctx.moveTo(x, yBot);
                    ctx.lineTo(x, yBot - bh);
                    ctx.stroke();
                }
            }

            // ── Mode 2: Monochrome Ice Bars (Mid-Left) ─────────────────────
            else if (root.mode === 2) {
                ctx.lineCap = "round";
                ctx.lineWidth = barW;
                ctx.strokeStyle = "#C8EBFF";

                const yBot = h - radius;
                for (let i = 0; i < n; i++) {
                    const norm = Math.min(1.0, (vals[i] || 0) / 100.0);
                    const bh = Math.max(radius, norm * (h - barW - 4));
                    const x = i * (barW + spacing) + radius;

                    ctx.beginPath();
                    ctx.moveTo(x, yBot);
                    ctx.lineTo(x, yBot - bh);
                    ctx.stroke();
                }
            }

            // ── Mode 3: Smooth Spline + Translucent Fill (Mid-Right) ───────
            else if (root.mode === 3) {
                const pts = [];
                for (let i = 0; i < n; i++) {
                    const x = i * (w / (n - 1));
                    const norm = Math.min(1.0, (vals[i] || 0) / 100.0);
                    const y = (h - 2) - norm * (h - 10);
                    pts.push({ x: x, y: y });
                }

                // Fill polygon
                ctx.beginPath();
                ctx.moveTo(pts[0].x, pts[0].y);
                for (let i = 1; i < n; i++) {
                    const midX = (pts[i-1].x + pts[i].x) / 2;
                    const midY = (pts[i-1].y + pts[i].y) / 2;
                    ctx.quadraticCurveTo(pts[i-1].x, pts[i-1].y, midX, midY);
                }
                ctx.lineTo(pts[n-1].x, pts[n-1].y);
                ctx.lineTo(w, h);
                ctx.lineTo(0, h);
                ctx.closePath();
                ctx.fillStyle = gradFill;
                ctx.fill();

                // Stroke curve
                ctx.beginPath();
                ctx.moveTo(pts[0].x, pts[0].y);
                for (let i = 1; i < n; i++) {
                    const midX = (pts[i-1].x + pts[i].x) / 2;
                    const midY = (pts[i-1].y + pts[i].y) / 2;
                    ctx.quadraticCurveTo(pts[i-1].x, pts[i-1].y, midX, midY);
                }
                ctx.lineTo(pts[n-1].x, pts[n-1].y);
                ctx.lineWidth = 3.0;
                ctx.strokeStyle = gradStroke;
                ctx.stroke();
            }

            // ── Mode 4: Minimalist Single Wave Line (Bottom-Left) ───────────
            else if (root.mode === 4) {
                const pts = [];
                for (let i = 0; i < n; i++) {
                    const x = i * (w / (n - 1));
                    const norm = Math.min(1.0, (vals[i] || 0) / 100.0);
                    const y = (h - 2) - norm * (h - 10);
                    pts.push({ x: x, y: y });
                }

                ctx.beginPath();
                ctx.moveTo(pts[0].x, pts[0].y);
                for (let i = 1; i < n; i++) {
                    const midX = (pts[i-1].x + pts[i].x) / 2;
                    const midY = (pts[i-1].y + pts[i].y) / 2;
                    ctx.quadraticCurveTo(pts[i-1].x, pts[i-1].y, midX, midY);
                }
                ctx.lineTo(pts[n-1].x, pts[n-1].y);
                ctx.lineWidth = 2.8;
                ctx.strokeStyle = "#8CD7FF";
                ctx.stroke();
            }

            // ── Mode 5: Filled Wave / Mountain (Bottom-Right) ──────────────
            else if (root.mode === 5) {
                const pts = [];
                for (let i = 0; i < n; i++) {
                    const x = i * (w / (n - 1));
                    const norm = Math.min(1.0, (vals[i] || 0) / 100.0);
                    const y = (h - 2) - norm * (h - 8);
                    pts.push({ x: x, y: y });
                }

                // Vibrant horizontal rainbow fill
                ctx.beginPath();
                ctx.moveTo(pts[0].x, pts[0].y);
                for (let i = 1; i < n; i++) {
                    const midX = (pts[i-1].x + pts[i].x) / 2;
                    const midY = (pts[i-1].y + pts[i].y) / 2;
                    ctx.quadraticCurveTo(pts[i-1].x, pts[i-1].y, midX, midY);
                }
                ctx.lineTo(pts[n-1].x, pts[n-1].y);
                ctx.lineTo(w, h);
                ctx.lineTo(0, h);
                ctx.closePath();
                ctx.fillStyle = gradStroke;
                ctx.fill();

                // Bright crest line
                ctx.beginPath();
                ctx.moveTo(pts[0].x, pts[0].y);
                for (let i = 1; i < n; i++) {
                    const midX = (pts[i-1].x + pts[i].x) / 2;
                    const midY = (pts[i-1].y + pts[i].y) / 2;
                    ctx.quadraticCurveTo(pts[i-1].x, pts[i-1].y, midX, midY);
                }
                ctx.lineTo(pts[n-1].x, pts[n-1].y);
                ctx.lineWidth = 2.2;
                ctx.strokeStyle = "rgba(255, 255, 255, 0.85)";
                ctx.stroke();
            }
        }
    }
}
