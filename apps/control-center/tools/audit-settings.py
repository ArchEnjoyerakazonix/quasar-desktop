#!/usr/bin/env python3
"""Кто на самом деле читает настройки из схемы.

Кнопка в приложении и запись в settings.json ещё ничего не значат: сегодня мы
дважды нашли настройки, у которых есть и то и другое, а применять их некому —
вся страница эффектов и обе на странице OSD. До этого так же нашёлся barStyle.

Проверяльщик раскладывает каждый ключ схемы по тому, кто его упоминает:

  кнопка    src/app/qml     — страница в приложении настроек
  движок    src/core        — модели, которые что-то делают со значением
  бэкенд    src/backends    — то, что пишет конфиг Hyprland
  оболочка  quickshell/quasar

Ключ без движка, бэкенда и оболочки — украшение: переключается и не делает
ничего.

Ищем и по полному пути, и по имени последнего звена: оболочка читает настройки
разбором вложенного JSON, и строки "appearance.sidebar.shape" у неё в коде нет,
есть sb.shape. Поэтому поиск по листу обязателен — без него половина живых
ключей выглядела бы мёртвой.

Ложные срабатывания остаются: лист вроде "enabled" встречается всюду. Список
короткий именно затем, чтобы его глазами проверил человек.
"""
import json
import os
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
BUNDLED_SHELL = ROOT.parent.parent / "config/quickshell/quasar"
SHELL = pathlib.Path(os.environ["QUASAR_SHELL_DIR"]) if os.environ.get("QUASAR_SHELL_DIR") else (
    BUNDLED_SHELL if BUNDLED_SHELL.is_dir() else pathlib.Path.home() / ".config/quickshell/quasar"
)
# Страницы — это объявление кнопки. Всё остальное в src/app/qml (Main.qml,
# components, style) — уже поведение приложения, и ключ, который читают там,
# живой. Без этого разделения проверяльщик объявил мёртвыми четыре настройки
# окна, которые работают: их реализация лежит в Main.qml.
PARTS = {"кнопка": ROOT / "src/app/qml/pages", "движок": ROOT / "src/core",
         "бэкенд": ROOT / "src/backends", "оболочка": SHELL,
         "приложение": ROOT / "src/app"}
SKIP = ("/build/", "/tests/", "/.agents/")


def sources(root, skip_pages=False):
    for f in root.rglob("*"):
        if skip_pages and "/qml/pages/" in str(f):
            continue
        if f.suffix in (".qml", ".cpp", ".h", ".js") and not any(s in str(f) for s in SKIP):
            try:
                yield f.read_text(errors="replace")
            except OSError:
                pass


def schema_keys(node):
    for key, value in (node.items() if isinstance(node, dict) else []):
        if isinstance(value, dict):
            if ("title" in value or "enum" in value or "default" in value) and "properties" not in value:
                yield key
            else:
                yield from schema_keys(value)


def main():
    schema = json.loads((ROOT / "src/core/data/schema.json").read_text())
    corpus = {name: list(sources(path, skip_pages=(name == "приложение")))
              for name, path in PARTS.items()}

    dead = []
    for key in sorted(set(schema_keys(schema))):
        leaf = re.compile(r"\b" + re.escape(key.rsplit(".", 1)[-1]) + r"\b")
        seen = {name: sum(1 for text in texts if key in text or leaf.search(text))
                for name, texts in corpus.items()}
        if seen["движок"] or seen["бэкенд"] or seen["оболочка"] or seen["приложение"]:
            continue
        dead.append((key, "только кнопка" if seen["кнопка"] else "нигде"))

    print(f"ключей в схеме: {len(set(schema_keys(schema)))}, без применялки: {len(dead)}\n")
    for key, verdict in dead:
        print(f"  {key:<46} {verdict}")
    return 1 if dead else 0


if __name__ == "__main__":
    sys.exit(main())
