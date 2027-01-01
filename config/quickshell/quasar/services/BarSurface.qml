pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "."

/**
 * BarSurface.qml — из чего сделан бар, чтобы виджеты делались из того же.
 *
 * Виджет, выросший из бара, обязан быть с ним одного материала. Пока эти
 * четыре выражения жили копиями в PopupCard, TasksPanel и AiPanel, они
 * разошлись: бар красился в одно, панель задач в другое, и разница была
 * видна глазом — замерено, (23,28,26) против (27,33,34). Поэтому правило
 * одно и лежит здесь.
 *
 * Сам бар публикует своё описание в GlobalService; здесь только вывод из
 * него, включая запасной вариант на случай, когда корпуса бара нет.
 */
Singleton {
    id: root

    /// Есть ли к чему подстраиваться. Когда корпуса бара на экране нет,
    /// виджет — самостоятельная карточка и красится сам.
    readonly property bool followsBar: GlobalService.barSurfaceVisible

    /// Бар на экране, но корпуса у него нет: прозрачный фон или режим групп.
    ///
    /// Раньше этот случай попадал в общий «нет бара», и меню красилось
    /// собственным цветом — на прозрачном баре получалась чужая тёмная плашка,
    /// ни цветом, ни прозрачностью с ним не связанная. Между тем материал у
    /// бара есть и в этом случае: из него сделаны капсулы под виджетами, а меню
    /// вырастает именно из виджета.
    ///
    /// Так и было задумано: бар сам пишет у себя в комментарии, что карточка
    /// может «приварится к корпусу, откатиться на островок или остаться сама по
    /// себе». Третьего варианта в коде просто не было.
    readonly property bool followsIsland: !root.followsBar && GlobalService.barRevealed

    readonly property color material: {
        if (AppearanceService.isLiquidGlass)
            return AppearanceService.glassFillDeep;
        if (root.followsBar)
            return Qt.rgba(GlobalService.barSurfaceColour.r,
                           GlobalService.barSurfaceColour.g,
                           GlobalService.barSurfaceColour.b,
                           root.opacity);
        if (root.followsIsland) {
            const base = AppearanceService.barWidgetFrames
                ? AppearanceService.barIslandColour
                : (AppearanceService.barBgColor !== "transparent" ? AppearanceService.barBgColor : AppearanceService.colSurfaceContainerHigh);
            const c = Qt.color(base);
            return Qt.rgba(c.r, c.g, c.b, root.opacity);
        }
        return Qt.alpha(AppearanceService.colSurfaceContainerHigh, root.opacity);
    }

    /// Прозрачность виджетов — та же, что выставлена бару в настройках
    /// (appearance.sidebar.opacity), и меняется вместе с ней на ходу.
    readonly property real opacity: Math.max(0.15, Math.min(1, AppearanceService.barOpacity))

    readonly property real borderWidth: 1

    readonly property color borderColour: AppearanceService.isLiquidGlass
        ? AppearanceService.glassRim
        : Qt.alpha(AppearanceService.colOutlineVariant, 0.35)

    /// Скругление бара, если он скруглён: карточка повторяет его, а не своё.
    function radiusOr(fallback: real): real {
        if (AppearanceService.isLiquidGlass)
            return Math.max(fallback, 20);
        return (root.followsBar && GlobalService.barSurfaceRadius > 0)
            ? GlobalService.barSurfaceRadius : fallback;
    }
}
