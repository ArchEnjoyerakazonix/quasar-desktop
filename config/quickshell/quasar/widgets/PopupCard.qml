pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"
import "../screenshot"

/**
 * PopupCard.qml — Aurora Glass popup card.
 *
 * Vertical gradient glass fill, 1px top specular highlight, hairline outline
 * and a real blurred drop shadow (StyledShadow). The window is inflated by
 * shadowMargin on every side so the blur has room; a Region mask keeps input
 * bound to the card itself.
 */
PopupWindow {
    id: root

    // ── Public API ───────────────────────────────────────────────────
    required property Item anchorItem
    property bool open: false                                        // bind, never assign from inside
    property int cardWidth: AppearanceService.popup.menuWidth
    property int cardPadding: AppearanceService.popup.padding
    property int cardRadius: 16
    property int gap: 10
    property int shadowMargin: 0
    /// Centre the card on the item it came from instead of aligning their left
    /// edges. A menu hangs from the left of its button; a readout's card
    /// belongs over the middle of the number that opened it.
    property bool centred: false
    /// Tint for the card's head, so each one has an identity at a glance.
    property color accent: AppearanceService.colPrimary

    /// Ask to grow out of the bar rather than float beside it.
    ///
    /// The card then meets the bar's face with no gap, squares off the two
    /// corners on that side, unrolls out of it instead of fading in, and fills
    /// the two outside corners of the junction concavely -- so it reads as the
    /// bar swelling to hold the card rather than as a second window that
    /// happens to be nearby.
    ///
    /// It is a request, not a command: there has to be a bar surface to weld
    /// to. A transparent bar, a hidden one, or a vertical one (which this card
    /// does not hang off) all fall back to the detached card.
    property bool weldable: false
    property int weldFillet: 16
    property alias content: contentCol.data                          // assign an array of Items
    property alias contentSpacing: contentCol.spacing
    signal dismissed()

    readonly property int cardHeight: contentCol.implicitHeight + root.cardPadding * 2
    /// How far the card travels on its way in. The window carries this much
    /// spare height so the card is not clipped while it is moving.
    readonly property int slide: 14

    // ── Weld ─────────────────────────────────────────────────────────────
    /// Welding for real, as opposed to having been asked for.
    readonly property bool welded: root.weldable && GlobalService.barSurfaceVisible

    /// Приварка к прозрачному бару.
    ///
    /// Настоящая приварка рисует скругления, которыми карточка сливается с
    /// корпусом. Корпуса нет — сливаться не с чем, и галтели повисли бы в
    /// воздухе. Но карточка всё равно должна выходить из бара, а не висеть
    /// рядом: она прижимается к его нижней грани и срезает себе верхние углы.
    /// Отступ в шесть точек читался как «кто-то положил её рядом».
    readonly property bool grownFromBar: root.weldable && BarSurface.followsIsland
    /// Distance from the anchor's near edge to the bar hull's outer face.
    ///
    /// Everything in the bar is centred across its thickness, so this follows
    /// from the anchor's own size across the bar and the two numbers the bar
    /// publishes -- no mapping through the scene graph, and it re-evaluates by
    /// itself when the bar changes thickness or the readout changes size.
    readonly property real weldReach: {
        const thickness = GlobalService.barWindowThickness;
        if (thickness <= 0) return 0;
        const across = !root.anchorItem ? 0
                     : (root.isVertical ? root.anchorItem.width : root.anchorItem.height);
        return Math.max(0, (thickness - across) / 2 - GlobalService.barSurfaceInset);
    }

    /// Which of the card's own corners meet the bar, and are therefore squared.
    readonly property bool joined: root.welded
    readonly property bool squareTop:    root.joined && !root.isVertical && !root.isBottom
    readonly property bool squareBottom: root.joined && !root.isVertical && root.isBottom
    readonly property bool squareLeft:   root.joined && root.isVertical && !root.barIsRight
    readonly property bool squareRight:  root.joined && root.isVertical && root.barIsRight
    /// How far the card sits inside the bar's face.
    ///
    /// Deep enough to bury the hull's own outline and the specular line just
    /// inside it: a rule drawn straight across the joint is the one thing that
    /// would still say these are two surfaces.
    readonly property int weldOverlap: Math.ceil(GlobalService.barSurfaceBorder) + 2
    /// The bar's own surface, so the fillets continue it rather than the card.
    readonly property color weldColour: Qt.rgba(GlobalService.barSurfaceColour.r,
                                                GlobalService.barSurfaceColour.g,
                                                GlobalService.barSurfaceColour.b,
                                                GlobalService.barSurfaceOpacity)
    /// Материал карточки — тот же, что у корпуса бара, а не свой собственный.
    /// Пока они отличались, стык приходилось маскировать: вогнутые уголки
    /// заливались цветом бара и торчали из карточки теми самыми чёрточками,
    /// а по линии стыка шла полоска, закрывающая обводку. Одинаковый материал
    /// снимает нужду и в том, и в другом.
    readonly property bool followsBar: BarSurface.followsBar
    readonly property color cardMaterial: BarSurface.material
    readonly property real cardBorderWidth: BarSurface.borderWidth
    readonly property color cardBorderColour: BarSurface.borderColour
    readonly property real effectiveRadius: BarSurface.radiusOr(root.cardRadius)


    // Room beside the card for the two fillets, and for the travel of a card
    // that is not welded -- across the bar in both cases.
    implicitWidth: root.isVertical
        ? root.cardWidth + root.slide
        : root.cardWidth + (root.welded ? root.weldFillet * 2 : 0)
    implicitHeight: root.isVertical
        ? root.cardHeight + (root.welded ? root.weldFillet * 2 : 0)
        : root.cardHeight + root.slide

    color: "transparent"

    // Check that anchor item is visible
    readonly property bool anchorVisible: !root.anchorItem || root.anchorItem.visible
    readonly property bool effectiveOpen: root.open && root.anchorVisible

    // Keep the surface mapped long enough for the exit animation to render.
    visible: root.effectiveOpen || closeGuard.running

    Timer {
        id: closeGuard
        interval: AppearanceService.anim.fast + 40
    }

    readonly property bool isBottom: AppearanceService.barPosition === "bottom"
    readonly property bool barIsRight: AppearanceService.barPosition === "right"
    /// A bar down one side of the screen. The card then comes out sideways,
    /// centred on the readout, instead of hanging below or above it.
    readonly property bool isVertical: root.barIsRight
                                    || AppearanceService.barPosition === "left"
    property bool grabArmed: false

    Timer {
        id: grabArmTimer
        interval: 80
        onTriggered: root.grabArmed = true
    }

    onEffectiveOpenChanged: {
        if (root.effectiveOpen) {
            root.grabArmed = false;
            grabArmTimer.restart();
        } else {
            root.grabArmed = false;
            grabArmTimer.stop();
            closeGuard.restart();
        }
    }

    /// How far the card's near edge sits from the anchor: the reach across the
    /// bar when welded, the plain gap when floating.
    /// Сколько карточка отступает от своего якоря.
    ///
    /// У приваренной к корпусу — глубина корпуса минус нахлёст, чтобы шва не
    /// было видно. У выросшей из капсулы — ноль: она начинается там же, где
    /// кончается сама капсула.
    ///
    /// Здесь стоял weldReach и для второго случая, то есть карточка уезжала к
    /// внешней грани бара. При прозрачном фоне корпуса нет, капсула виджета
    /// ниже этой грани, и между значком и карточкой оставалась полоса голого
    /// стола — на баре в 28 точек и капсуле в 13 это ровно девять точек
    /// пустоты. Из иконки при этом ничего не вырастало: рядом простолежала
    /// отдельная плашка.
    readonly property real standoff: root.welded ? root.weldReach : root.gap

    /// На сколько кнопка торчит из собственной подложки.
    ///
    /// Кнопки меню — 22 точки, а подложка группы — sz(24), на обычном баре
    /// 19. Кнопка выступает за край подложки на полторы точки, и карточка,
    /// пристыкованная к низу кнопки, висела ниже подложки: между ними
    /// просвечивала полоска стола. Стыкуем к подложке — заходим внутрь кнопки
    /// на этот выступ и ещё на точку: край подложки кончается на полупикселе
    /// и сглаживается, и без запаса эта строка просвечивает. Тот же приём,
    /// что weldOverlap у приваренных.
    readonly property real islandOverhang: {
        const island = GlobalService.barIslandHeight;
        if (island <= 0 || !root.anchorItem) return 0;
        const across = root.isVertical ? root.anchorItem.width : root.anchorItem.height;
        return Math.max(0, Math.ceil((across - island) / 2)) + 1;
    }

    anchor {
        item: root.anchorItem
        // A left-aligned card is pinned by the window's left edge, which the
        // fillet column has just moved outwards; pull it back so the card
        // itself still lines up with the readout.
        rect.x: root.isVertical
            ? (root.barIsRight ? -root.standoff : root.standoff)
            : (root.welded && !root.centred ? -root.weldFillet : 0)
        rect.y: root.isVertical
            ? 0
            : (root.isBottom ? -root.standoff
                             : ((root.anchorItem ? root.anchorItem.height : 22) + root.standoff))
        rect.width: root.anchorItem ? root.anchorItem.width : 0
        rect.height: root.isVertical ? (root.anchorItem ? root.anchorItem.height : 0) : 0
        // Leaving an axis out of both anchor and gravity is what centres the
        // surface on the rect along that axis; naming an edge in either pins
        // it. A side card is always centred on its readout, so its vertical
        // edges are left out entirely.
        edges: root.isVertical
            ? (root.barIsRight ? Edges.Left : Edges.Right)
            : (root.centred
                ? (root.isBottom ? Edges.Top : Edges.Bottom)
                : (root.isBottom ? (Edges.Top | Edges.Left) : (Edges.Bottom | Edges.Left)))
        gravity: root.isVertical
            ? (root.barIsRight ? Edges.Left : Edges.Right)
            : (root.centred
                ? (root.isBottom ? Edges.Top : Edges.Bottom)
                : (root.isBottom ? (Edges.Top | Edges.Right) : (Edges.Bottom | Edges.Right)))
        adjustment: PopupAdjustment.Slide
            | (root.isVertical ? PopupAdjustment.FlipX : PopupAdjustment.FlipY)
    }

    // macOS click-away / focus-loss dismissal.
    HyprlandFocusGrab {
        id: focusGrab
        active: root.effectiveOpen
        windows: {
            var list = [root];
            if (root.anchorItem && root.anchorItem.Window && root.anchorItem.Window.window) {
                list.push(root.anchorItem.Window.window);
            }
            return list;
        }
        onCleared: {
            const smBusy = (typeof ScreenshotManager !== "undefined") && ScreenshotManager.isBusyOrRecent;
            if (smBusy) return;
            if (root.effectiveOpen && root.grabArmed) {
                root.dismissed();
            }
        }
    }

    Connections {
        target: (typeof ScreenshotManager !== "undefined") ? ScreenshotManager : null
        function onCaptureCompleted(tempPath) { root.rearmFocusGrab(); }
        function onCaptureCancelled(reason) { root.rearmFocusGrab(); }
        function onCaptureFailed(reason) { root.rearmFocusGrab(); }
    }

    Timer {
        id: grabRearmTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (root.effectiveOpen) {
                focusGrab.active = true;
                grabArmTimer.restart();
            }
        }
    }

    function rearmFocusGrab() {
        if (!root.effectiveOpen) return;
        focusGrab.active = false;
        root.grabArmed = false;
        grabRearmTimer.restart();
    }



    mask: Region { item: card }

    // Вогнутых уголков на стыке больше нет. Они заливались цветом бара, чтобы
    // кромка карточки перетекала в него, и имели смысл, только пока материалы
    // различались. При одинаковом материале стыка не видно вовсе, а уголки
    // оставались торчать из карточки короткими чёрточками.

    Rectangle {
        id: card

        // Welded, it unrolls out of the bar rather than fading in, and the
        // dimension across the bar is the animation -- so the fillets placed
        // against its edges stay welded to it the whole way instead of
        // drifting off a scale transform.
        readonly property bool unrolling: root.welded && !root.effectiveOpen

        width: root.isVertical ? (card.unrolling ? 0 : root.cardWidth) : root.cardWidth
        height: root.isVertical ? root.cardHeight : (card.unrolling ? 0 : root.cardHeight)

        x: {
            if (!root.isVertical) return root.welded ? root.weldFillet : 0;
            // Приваренная и выросшая из капсулы держатся за бар одинаково:
            // край, которым они касаются бара, не двигается. Уезжать от бара
            // — повадка только отдельной, «плавающей» карточки.
            if (root.joined) return root.barIsRight ? (root.width - card.width) : 0;
            // Floating: it travels away from the bar it came from.
            return root.barIsRight ? (root.effectiveOpen ? 0 : root.slide)
                                   : (root.effectiveOpen ? root.slide : 0);
        }

        radius: root.effectiveRadius
        // Square where it meets the bar, rounded everywhere it does not.
        topLeftRadius:     (root.squareTop || root.squareLeft)     ? 0 : root.effectiveRadius
        topRightRadius:    (root.squareTop || root.squareRight)    ? 0 : root.effectiveRadius
        bottomLeftRadius:  (root.squareBottom || root.squareLeft)  ? 0 : root.effectiveRadius
        bottomRightRadius: (root.squareBottom || root.squareRight) ? 0 : root.effectiveRadius
        clip: true

        // The card's own material comes from the palette, with the accent
        // bled into the top edge: the head of the card is the only place a
        // readout gets to say which one it is before you read a word.
        color: root.cardMaterial

        border.width: root.cardBorderWidth
        border.color: root.cardBorderColour

        // Arrival: it grows out of the readout it belongs to, rising as it
        // goes. Fading alone reads as a card that was always there.
        // Grows out of the edge it came from, whichever edge that is.
        transformOrigin: root.isVertical
            ? (root.barIsRight ? Item.Right : Item.Left)
            : (root.isBottom ? Item.Bottom : Item.Top)
        opacity: root.effectiveOpen ? 1 : 0
        scale: root.welded ? 1 : (root.effectiveOpen ? 1 : 0.97)
        y: {
            if (root.isVertical) return root.welded ? root.weldFillet : 0;
            if (root.welded) return root.isBottom ? root.cardHeight + root.slide - card.height : 0;
            return 0;
        }

        Behavior on height {
            enabled: root.welded && !root.isVertical
            NumberAnimation {
                duration: AppearanceService.anim.emphasized
                easing.type: Easing.Bezier
                easing.bezierCurve: AppearanceService.anim.emphasizedCurve
            }
        }

        Behavior on width {
            enabled: root.welded && root.isVertical
            NumberAnimation {
                duration: AppearanceService.anim.emphasized
                easing.type: Easing.Bezier
                easing.bezierCurve: AppearanceService.anim.emphasizedCurve
            }
        }

        Behavior on x {
            enabled: !root.welded && root.isVertical
            NumberAnimation {
                duration: AppearanceService.anim.emphasized
                easing.type: Easing.Bezier
                easing.bezierCurve: AppearanceService.anim.springCurve
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 140
                easing.type: Easing.OutCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: 160
                easing.type: Easing.OutCubic
            }
        }
        Behavior on y {
            enabled: root.welded
            NumberAnimation {
                duration: AppearanceService.anim.emphasized
                easing.type: Easing.Bezier
                easing.bezierCurve: AppearanceService.anim.emphasizedCurve
            }
        }

        DotGridTexture {
            anchors.fill: parent
            visible: !AppearanceService.isLiquidGlass
            dotSpacing: 16
            dotOpacity: AppearanceService.dotOpacityCard
        }

        LiquidGlassOverlay {
            topLeftRadius: card.topLeftRadius
            topRightRadius: card.topRightRadius
            bottomLeftRadius: card.bottomLeftRadius
            bottomRightRadius: card.bottomRightRadius
            sheenOpacity: 0.14
            showBorder: false
        }

        // Полосок, закрывавших обводку вдоль стыка, тоже нет: обводка теперь
        // той же толщины и цвета, что у корпуса бара, и поперёк стыка ничего
        // лишнего не рисует.


        ColumnLayout {
            id: contentCol
            // Pinned to the edge the card is growing away from, so the rows
            // are uncovered in the direction the card is travelling, and given
            // a width of its own rather than one derived from two anchors: an
            // unrolling card would otherwise reflow its text every frame.
            width: root.cardWidth - root.cardPadding * 2
            anchors {
                top: root.squareBottom ? undefined : parent.top
                bottom: root.squareBottom ? parent.bottom : undefined
                left: root.squareRight ? undefined : parent.left
                right: root.squareRight ? parent.right : undefined
                margins: root.cardPadding
            }
            spacing: 2
        }
    }
}
