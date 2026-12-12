"""Настройка, разобранная и не применённая, — настройка, которой нет.

AppearanceService читает settings.json в reloadState() и складывает значения в
промежуточный объект `res`, а применяет их отдельная функция applyState(), и
она устроена явным списком: `if (data.X) root.X = data.X`. Забыть строку в
этом списке легко, и тогда ключ считается из файла, кладётся в res и молча
выбрасывается — в интерфейсе настройка есть, в оболочке её нет.

Так и вышло с формой бара: остров и группы не работали ни разу, потому что
barShape, barIslandGap и barIslandRadius разбирались и не применялись.
Обнаружилось только когда человек пожаловался, что бар не отходит от края.

Проверка сравнивает два списка: что reloadState кладёт в res — то applyState
обязана прочитать.
"""
import pathlib
import re

SERVICE = pathlib.Path(__file__).resolve().parents[2] / "services" / "AppearanceService.qml"


def _body(text, start_marker, end_marker):
    start = text.index(start_marker)
    return text[start:text.index(end_marker, start)]


def test_every_parsed_setting_is_applied():
    text = SERVICE.read_text()

    produced = set(re.findall(
        r"\bres\.([A-Za-z_]\w*)\s*=",
        _body(text, "function reloadState", "root.applyState(res)")))

    apply_start = text.index("function applyState")
    apply_end = text.index("\n    function ", apply_start + 10)
    consumed = set(re.findall(r"\bdata\.([A-Za-z_]\w*)", text[apply_start:apply_end]))

    assert produced, "не нашёл ни одного res.X — проверка смотрит не туда"
    lost = sorted(produced - consumed)
    assert not lost, (
        "reloadState кладёт в res ключи, которых applyState не читает — "
        "они не доедут до свойств: " + ", ".join(lost))


def test_the_bar_shape_keys_are_among_them():
    """Отдельно про те три, на которых это поймали."""
    text = SERVICE.read_text()
    apply_start = text.index("function applyState")
    apply_end = text.index("\n    function ", apply_start + 10)
    body = text[apply_start:apply_end]
    for key in ("barShape", "barIslandGap", "barIslandRadius"):
        assert f"data.{key}" in body, f"{key} снова не применяется"
