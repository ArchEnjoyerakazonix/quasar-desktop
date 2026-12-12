"""Вызов метода, которого нет, в QML падает молча.

Кнопка при этом выглядит живой: подсвечивается, нажимается, курсор меняется —
и ничего не делает. Найти такое глазами нельзя, приходится ждать жалобы.

Так было дважды.

* Плитка «Не беспокоить» и кнопка Mute в карточке уведомлений звали
  NotificationService.setDnd(). Метод был объявлен внутри IpcHandler, то есть
  принадлежал обработчику, а не службе, и снаружи его не существовало. По шине
  всё работало, поэтому выглядело как «режим есть, а кнопка мёртвая».
* Колесо над показанием яркости звало BrightnessService.incrementBrightness().
  В службе метод называется incrementScreenBrightness. Прокрутка не делала
  ничего вообще.

То же самое бывает и со свойствами, только тише: чтение несуществующего даёт
undefined, а undefined — ложь, поэтому элемент просто всегда показывает
выключенное состояние. Так страница звука всегда писала «Mute» независимо от
того, заглушён ли выход, а страница связи — «Enabled (Ready)» даже при
подключённых наушниках.

Проверка разбирает все службы, собирает их объявления и сверяет с каждым
вызовом вида Служба.метод() во всей оболочке.
"""
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parents[2]


def _blank(text):
    """Гасит комментарии и строковые литералы, сохраняя длину.

    Наивные варианты ломаются оба, и по-разному:

    * если гасить одни комментарии, строка "~/.config/plugins/*/skills" видится
      как начало блочного комментария и съедает остаток файла;
    * если гасить строки до первой закрывающей кавычки без оглядки на перевод
      строки, кавычка внутри регулярного выражения съедает полфайла.

    Поэтому строковый литерал ищется только до конца своей строки: в QML он
    дальше и не живёт. Не закрылся — значит это была не кавычка.
    """
    out, i, n = list(text), 0, len(text)
    while i < n:
        c = text[i]
        if c == "/" and i + 1 < n and text[i + 1] == "/":
            j = text.find("\n", i)
            j = n if j < 0 else j
            for k in range(i, j):
                out[k] = " "
            i = j
        elif c == "/" and i + 1 < n and text[i + 1] == "*":
            j = text.find("*/", i + 2)
            j = n if j < 0 else j + 2
            for k in range(i, j):
                if out[k] != "\n":
                    out[k] = " "
            i = j
        elif c in "\"'`":
            eol = text.find("\n", i)
            eol = n if eol < 0 else eol
            j, closed = i + 1, False
            while j < eol:
                if text[j] == "\\":
                    j += 2
                    continue
                if text[j] == c:
                    closed = True
                    break
                j += 1
            if closed:
                for k in range(i, j + 1):
                    out[k] = " "
                i = j + 1
            else:
                i += 1
        else:
            i += 1
    return "".join(out)


def _ipc_spans(text):
    """Границы каждого блока IpcHandler { ... } по сопоставлению скобок."""
    spans = []
    for match in re.finditer(r"\bIpcHandler\s*\{", text):
        depth, i = 0, match.end() - 1
        while i < len(text):
            if text[i] == "{":
                depth += 1
            elif text[i] == "}":
                depth -= 1
                if depth == 0:
                    break
            i += 1
        spans.append((match.start(), i))
    return spans


_DECL = (r"\b(?:function|signal)\s+([A-Za-z_]\w*)"
         r"|\bproperty\s+(?:readonly\s+)?[\w<>.]+\s+([A-Za-z_]\w*)")


def _members(path):
    """{имя: лежит ли оно только внутри IpcHandler}."""
    text = _blank(path.read_text())
    spans = _ipc_spans(text)
    found = {}
    for match in re.finditer(_DECL, text):
        name = match.group(1) or match.group(2)
        hidden = any(a <= match.start() <= b for a, b in spans)
        # Объявление на самой службе всегда побеждает объявление в обработчике.
        if name not in found or found[name] is True:
            found[name] = hidden
    return found


def _is_live(path):
    """Отсеивает то, что оболочка не грузит.

    Рядом с рабочими каталогами заводят копии вида leftcenter.backup_original
    и leftcenter.backup_variant2 — черновики, которые никто не импортирует.
    Проверка про них молчит: она ищет кнопки, не делающие ничего, а черновик
    ничего и не должен делать.
    """
    return not any(part.startswith(".") or "backup" in part or part == "build"
                   for part in path.relative_to(ROOT).parts[:-1])


def _services():
    return {p.stem: _members(p) for p in sorted((ROOT / "services").glob("*.qml"))}


def test_scanner_sees_declarations():
    """Страховка на саму проверку.

    Если сканер сломается и перестанет видеть объявления, основная проверка
    начнёт валиться на всём подряд, а не молчать, — но лучше поймать это
    отдельно и по имени.
    """
    services = _services()
    assert services["NotificationService"].get("setDnd") is False, \
        "setDnd обязана быть объявлена на самой службе"
    assert services["BrightnessService"].get("incrementScreenBrightness") is False
    assert services["AppearanceService"].get("activateWindow") is False
    # А это — пример имени, которое действительно живёт только в обработчике.
    assert services["NotificationService"].get("getDnd") is True


def test_every_service_call_resolves():
    services = _services()
    broken = []

    for path in sorted(ROOT.glob("**/*.qml")):
        if not _is_live(path):
            continue
        if path.parent.name == "services" and path.stem in services:
            continue
        text = _blank(path.read_text())
        for match in re.finditer(r"\b([A-Z]\w+)\.([a-zA-Z_]\w*)\s*\(", text):
            service, name = match.group(1), match.group(2)
            if service not in services:
                continue
            declared = services[service].get(name)
            if declared is None:
                why = "метода нет вовсе"
            elif declared is True:
                why = "объявлен внутри IpcHandler, снаружи не виден"
            else:
                continue
            line = text[: match.start()].count("\n") + 1
            broken.append(
                f"{path.relative_to(ROOT)}:{line} — {service}.{name}(): {why}")

    assert not broken, "вызовы в никуда:\n  " + "\n  ".join(sorted(set(broken)))


def test_every_service_property_exists():
    """Чтение несуществующего свойства даёт undefined, то есть всегда ложь.

    Кнопка от этого не ломается видимо — она просто навсегда застывает в
    выключенном виде, и заметить это можно только зная, как должно быть.
    """
    services = _services()
    # Члены, которые есть у любого QObject и в самой службе не объявляются.
    base = {"objectName", "parent", "children", "data", "visible", "enabled",
            "width", "height", "x", "y", "z", "opacity", "state", "states",
            "transitions", "anchors", "implicitWidth", "implicitHeight", "clip",
            "rotation", "scale", "smooth", "antialiasing", "activeFocus", "focus",
            "length", "toString", "valueOf"}
    broken = []

    for path in sorted(ROOT.glob("**/*.qml")):
        if not _is_live(path):
            continue
        if path.parent.name == "services" and path.stem in services:
            continue
        text = _blank(path.read_text())
        for match in re.finditer(r"\b([A-Z]\w+)\.([a-zA-Z_]\w*)", text):
            service, name = match.group(1), match.group(2)
            if service not in services:
                continue
            if text[match.end():match.end() + 1] == "(":
                continue          # вызовы проверяет соседний тест
            if name in base or name in services[service]:
                continue
            line = text[: match.start()].count("\n") + 1
            broken.append(
                f"{path.relative_to(ROOT)}:{line} — {service}.{name}: такого в службе нет")

    assert not broken, "чтение в пустоту:\n  " + "\n  ".join(sorted(set(broken)))
