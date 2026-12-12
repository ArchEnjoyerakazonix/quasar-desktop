"""Заметки в Obsidian голосом.

Хранилище — обычные файлы .md на диске, и это всё, что нужно: класть заметку
можно, не трогая само приложение и не заставляя человека его открывать.
Запись идёт в ежедневник — `<хранилище>/ГГГГ-ММ-ДД.md`, — потому что именно так
устроено это хранилище: даты лежат в корне.

Что здесь сознательно не делается:

  чтение заметок вслух — поиск возвращает только названия и число совпадений,
    но не текст. Всё, что уходит в инструмент, уходит и в облако, а в личных
    заметках лежит личное. Название подсказывает, где смотреть; открыть и
    прочитать человек может сам;

  правка существующих заметок — дописать строку в конец ежедневника
    безопасно и отменяется одной клавишей. Переписывать чужой текст голосом,
    без возможности увидеть результат, — нет.
"""
import datetime
import os
import pathlib

# Хранилищ на этой машине нашлось три, живое — одно. Опознаём по .obsidian:
# каталог с настройками появляется только у того, что открывали приложением.
CANDIDATES = (
    "~/Documents/Obsidian Vault",
    "~/ObsidianVault",
    "~/Documents/ObsidianVault",
)


def vault() -> pathlib.Path | None:
    """Путь к хранилищу или None, если его нет."""
    override = os.environ.get("OBSIDIAN_VAULT", "")
    if override:
        path = pathlib.Path(override).expanduser()
        return path if path.is_dir() else None
    for candidate in CANDIDATES:
        path = pathlib.Path(candidate).expanduser()
        if (path / ".obsidian").is_dir():
            return path
    return None


def daily_path(root: pathlib.Path, today: datetime.date | None = None) -> pathlib.Path:
    day = today or datetime.date.today()
    return root / f"{day.isoformat()}.md"


async def note(text: str) -> str:
    """Дописать строку в ежедневник. Создаёт файл, если его ещё нет."""
    line = (text or "").strip()
    if not line:
        return "нечего записывать"

    root = vault()
    if root is None:
        return "хранилище Obsidian не найдено"

    path = daily_path(root)
    stamp = datetime.datetime.now().strftime("%H:%M")
    try:
        fresh = not path.exists()
        with path.open("a", encoding="utf-8") as handle:
            if fresh:
                handle.write(f"# {path.stem}\n\n")
            handle.write(f"- {stamp} {line}\n")
    except OSError as exc:
        return f"не записал: {exc.strerror or exc}"
    return f"записал в ежедневник {path.stem}"


async def find(query: str) -> str:
    """Названия заметок, где встречается запрос. Текста не возвращает."""
    needle = (query or "").strip().lower()
    if not needle:
        return "не сказано, что искать"

    root = vault()
    if root is None:
        return "хранилище Obsidian не найдено"

    names = []
    for path in sorted(root.rglob("*.md")):
        if ".obsidian" in path.parts or ".trash" in path.parts:
            continue
        if needle in path.stem.lower():
            names.append(path.stem)
            continue
        try:
            if needle in path.read_text(encoding="utf-8", errors="replace").lower():
                names.append(path.stem)
        except OSError:
            continue

    if not names:
        return f"по запросу «{query}» ничего нет"
    shown = ", ".join(names[:5])
    if len(names) > 5:
        return f"нашёл {len(names)}: {shown} и ещё {len(names) - 5}"
    return f"нашёл {len(names)}: {shown}"
