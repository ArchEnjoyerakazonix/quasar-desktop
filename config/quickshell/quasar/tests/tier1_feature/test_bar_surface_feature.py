"""
Tier 1 Feature Tests: bar surface
=================================

Виджет, выросший из бара, обязан быть с ним одного материала. Пока эти
выражения жили копиями в PopupCard, TasksPanel и AiPanel, они разошлись:
бар красился в (23,28,26), панель задач в (27,33,34), и разница была видна
глазом. Между ними шла ещё и полоска (55,64,65) — собственная обводка
карточки, которую Rectangle рисует со всех четырёх сторон, в том числе
поперёк стыка.

Проверяется, что материал берётся из одного места и что ни одна из панелей
не рисует обводку поверх стыка.
"""

from tests.test_harness import get_project_root, verify_qmldir_entry

ROOT = get_project_root()
PANELS = {
    "TasksPanel": ROOT / "tasks" / "TasksPanel.qml",
    # Панель ИИ стала вкладкой левой шторки; приваренное окно теперь у неё.
    "LeftCenter": ROOT / "leftcenter" / "LeftCenter.qml",
    "PopupCard": ROOT / "widgets" / "PopupCard.qml",
}


def text(name: str) -> str:
    return PANELS[name].read_text(encoding="utf-8")


class TestOneMaterialForAll:
    def test_bar_surface_is_a_singleton(self):
        assert verify_qmldir_entry(ROOT / "services" / "qmldir", "BarSurface",
                                   "BarSurface.qml", is_singleton=True)

    def test_every_panel_takes_its_material_from_it(self):
        for name in PANELS:
            assert "BarSurface." in text(name), f"{name}: красится сам по себе"

    def test_nobody_hardcodes_the_container_colour_for_its_card(self):
        """Тот самый разъезд: своя краска вместо барной.

        Запасной вариант на случай «бара на экране нет» живёт в BarSurface и
        только там — иначе копии снова разойдутся.
        """
        for name in PANELS:
            assert "colSurfaceContainer, 0.97" not in text(name), \
                f"{name}: вернулась своя краска карточки"


class TestNoLineAcrossTheJoint:
    def test_panels_draw_no_border_of_their_own(self):
        """У Rectangle обводка рисуется со всех четырёх сторон.

        Верхняя линия ложилась поперёк стыка — её и видно было как полоску.
        Обводка вынесена за карточку и идёт только по свободным краям.
        """
        for name in ("TasksPanel", "LeftCenter"):
            assert "border.width: 0" in text(name), f"{name}: обводка снова своя"
            assert "BarSurface.borderColour" in text(name), \
                f"{name}: нет обводки по свободным краям"

    def test_welded_edge_is_sunk_into_the_bar(self):
        """Иначе поперёк стыка остаётся нижняя обводка самого бара."""
        for name in ("TasksPanel", "LeftCenter"):
            assert "weldOverlap" in text(name), f"{name}: кромка не утоплена"
