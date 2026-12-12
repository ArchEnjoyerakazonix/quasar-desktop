#!/usr/bin/env python3
"""Прошлые разговоры агента в заданном каталоге.

Вызов:  ai-list-sessions.py <агент> <каталог>
Вывод:  <id>\t<когда>\t<заголовок>   по строке на разговор, свежие первыми.

Сейчас умеет только claude, и это не недоделка, а состояние дела: он хранит
разговоры файлами <id>.jsonl, в которых первой строкой лежит готовый
заголовок. У agy это базы SQLite, у codex — дерево по датам; их формат надо
снимать отдельно, а гадать по нему — способ показать человеку список
разговоров, которых нет.
"""

import json
import os
import sys
import time


def claude_dir(cwd):
    """Каталог разговоров claude для рабочего каталога.

    Имя получается заменой «/» и «.» на «-»: /home/u/.config -> -home-u--config.
    Проверено на живом каталоге ~/.claude/projects.
    """
    escaped = cwd.replace("/", "-").replace(".", "-")
    return os.path.expanduser("~/.claude/projects/" + escaped)


def title_of(path):
    """Заголовок разговора: его же, если агент успел его придумать.

    Читаем только начало файла: он может быть в десятки мегабайт, а нужное
    лежит в первых строках.
    """
    first_user = ""
    try:
        with open(path, "r", encoding="utf-8", errors="replace") as fh:
            for _ in range(40):
                line = fh.readline()
                if not line:
                    break
                try:
                    entry = json.loads(line)
                except ValueError:
                    continue
                if entry.get("aiTitle"):
                    return str(entry["aiTitle"])
                if not first_user and entry.get("type") == "user":
                    message = entry.get("message") or {}
                    content = message.get("content")
                    if isinstance(content, str):
                        first_user = content
                    elif isinstance(content, list):
                        for block in content:
                            if isinstance(block, dict) and block.get("type") == "text":
                                first_user = str(block.get("text", ""))
                                break
    except OSError:
        return ""
    return first_user


def claude_sessions(cwd):
    folder = claude_dir(cwd)
    if not os.path.isdir(folder):
        return []

    found = []
    for name in os.listdir(folder):
        if not name.endswith(".jsonl"):
            continue
        path = os.path.join(folder, name)
        try:
            when = os.path.getmtime(path)
        except OSError:
            continue
        found.append((when, name[:-len(".jsonl")], title_of(path)))

    found.sort(reverse=True)
    return found[:20]


def main(argv):
    if len(argv) < 2:
        return 2
    agent, cwd = argv[0], os.path.abspath(os.path.expanduser(argv[1]))
    if agent != "claude":
        return 0

    for when, session_id, title in claude_sessions(cwd):
        ago = time.strftime("%d %b %H:%M", time.localtime(when))
        clean = " ".join(str(title).split())[:80] or "(без заголовка)"
        sys.stdout.write("%s\t%s\t%s\n" % (session_id, ago, clean))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
