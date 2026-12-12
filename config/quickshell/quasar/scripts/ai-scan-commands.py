#!/usr/bin/env python3
"""Команды агентов, которые не объявляют их сами.

hermes и claude присылают свой список в потоке — их здесь нет. agy и codex
молчат: у agy слэш-командами служат скиллы (флаг --disable-slash-commands
так и называется, «slash command and skill expansion»), у codex — файлы
промптов. И то и другое лежит на диске, и единственный способ узнать список —
посмотреть.

Вызов:  ai-scan-commands.py <modeId>=<каталог> [...]
Вывод:  <modeId>\t<имя>\t<описание>   по строке на команду.

Каталог задаётся с шаблоном оболочки (~ и *) — раскрываем сами, чтобы не
звать оболочку ради этого.
"""

import glob
import os
import re
import sys


def description_of(path):
    """Описание команды: поле description из заголовка, иначе первая строка.

    Заголовок YAML читаем построчно, а не парсером: тянуть зависимость ради
    одного поля незачем. Но читаем честно — в живых скиллах agy описание
    сплошь и рядом многострочное, и в трёх видах сразу: блочный скаляр
    (``description: >-``), литеральный блок (``|``) и простая строка с
    продолжением на следующих, более отбитых строках. Взять только первую
    строку значило бы показать человеку ">-" вместо описания.
    """
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            lines = fh.read().splitlines()
    except OSError:
        return ""

    if not lines or lines[0].strip() != "---":
        # Без заголовка описанием служит первая содержательная строка.
        for line in lines:
            if line.strip():
                return line.strip().lstrip("# ").strip()
        return ""

    for i in range(1, len(lines)):
        stripped = lines[i].strip()
        if stripped == "---":
            break
        if not stripped.lower().startswith("description:"):
            continue

        head = stripped.split(":", 1)[1].strip()
        indent = len(lines[i]) - len(lines[i].lstrip())
        # ">" сворачивает переводы строк в пробелы, "|" их сохраняет; нам в
        # одну строку всё равно, поэтому разница только в том, что сам
        # маркер описанием не является.
        parts = [] if head in (">", ">-", "|", "|-", ">+", "|+") else [head]

        for line in lines[i + 1:]:
            if line.strip() == "---":
                break
            if not line.strip():
                parts.append("")
                continue
            here = len(line) - len(line.lstrip())
            # Следующий ключ того же уровня — конец значения.
            if here <= indent:
                break
            parts.append(line.strip())

        text = " ".join(part for part in parts if part)
        # Переносы простой строки YAML метит хвостовым "\\" — он служебный.
        return re.sub(r"\s*\\\s*", " ", text).strip().strip("\"'")

    return ""


def commands_in(directory):
    """Скилл — это <имя>/SKILL.md, промпт — <имя>.md. Обе формы встречаются."""
    found = []

    for skill in sorted(glob.glob(os.path.join(directory, "*", "SKILL.md"))):
        found.append((os.path.basename(os.path.dirname(skill)), description_of(skill)))

    for prompt in sorted(glob.glob(os.path.join(directory, "*.md"))):
        name = os.path.splitext(os.path.basename(prompt))[0]
        if name.upper() != "SKILL":
            found.append((name, description_of(prompt)))

    return found


def main(argv):
    seen = set()
    for spec in argv:
        if "=" not in spec:
            continue
        mode_id, pattern = spec.split("=", 1)
        for directory in sorted(glob.glob(os.path.expanduser(pattern))):
            if not os.path.isdir(directory):
                continue
            for name, description in commands_in(directory):
                key = (mode_id, name)
                if key in seen:
                    continue
                seen.add(key)
                # Табуляция — разделитель, значит в полях её быть не должно.
                clean = description.replace("\t", " ").replace("\n", " ")
                sys.stdout.write("%s\t%s\t%s\n" % (mode_id, name, clean))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
