"""
Tier 1 Feature Tests: AI Commands
=================================

Команды агента не пишутся в шелле руками: написанный руками список разошёлся
бы с агентом на первом же его обновлении, и человек увидел бы команды,
которых нет. Поэтому источников два, и оба внешние:

- живой поток — hermes объявляет availableCommands отдельным session/update,
  claude кладёт слэш-команды в system/init (снято с обоих агентов);
- диск — agy и codex своих команд не объявляют вовсе, и единственный способ
  узнать их — посмотреть каталоги, перечисленные в записи режима.

Проверяется, что оба пути на месте и что разбор заголовка скилла достаёт
описание во всех трёх видах, в которых оно встречается в живых скиллах.
"""

import subprocess
import sys
from pathlib import Path

import pytest

from tests.test_harness import get_project_root, verify_qmldir_entry

ROOT = get_project_root()
SCANNER = ROOT / "scripts" / "ai-scan-commands.py"


def scan(*specs) -> list:
    out = subprocess.run([sys.executable, str(SCANNER), *specs],
                         capture_output=True, text=True, check=True)
    rows = []
    for line in out.stdout.splitlines():
        parts = line.split("\t")
        if len(parts) >= 2:
            rows.append((parts[0], parts[1], parts[2] if len(parts) > 2 else ""))
    return rows


class TestCommandRegistryWiring:
    def test_registry_is_registered_as_a_singleton(self):
        assert verify_qmldir_entry(ROOT / "services" / "qmldir", "AiCommands",
                                   "AiCommands.qml", is_singleton=True)

    def test_popup_is_registered(self):
        assert verify_qmldir_entry(ROOT / "ai" / "qmldir", "AiCommandPopup",
                                   "AiCommandPopup.qml", is_singleton=False)

    def test_every_mode_declares_where_its_commands_live(self):
        """Пустой список — это решение, а не забывчивость.

        У hermes и claude он пуст потому, что агент объявляет команды сам.
        Поле обязано быть у всех: иначе непонятно, решали этот вопрос для
        режима или просто не дошли руки.
        """
        from tests.tier1_feature.test_ai_modes_feature import mode_blocks

        for mode_id, chunk in mode_blocks().items():
            assert "commandPaths:" in chunk, f"{mode_id}: нет commandPaths"

    def test_agents_that_speak_for_themselves_are_not_scanned(self):
        """hermes и claude объявляют команды сами — на диск за ними не ходим.

        Если бы ходили, у claude нашлись бы скиллы плагинов без имени плагина
        впереди, и в списке оказались бы команды, которых у него нет:
        настоящая — superpowers:brainstorming, а с диска читается brainstorming.
        """
        from tests.tier1_feature.test_ai_modes_feature import mode_blocks

        blocks = mode_blocks()
        assert "commandPaths: []" in blocks["hermes"]
        assert "commandPaths: []" in blocks["claude"]
        assert "~/.gemini" in blocks["antigravity"]
        assert "~/.codex" in blocks["codex"]

    def test_session_hands_commands_upward(self):
        session = (ROOT / "services" / "AiSession.qml").read_text(encoding="utf-8")
        assert "signal commandsFound(var commands)" in session
        # Смотрим на поле, а не на вид события: список едет то отдельным
        # событием, то прицепом к init.
        assert "Array.isArray(ev.commands)" in session

        service = (ROOT / "services" / "AiService.qml").read_text(encoding="utf-8")
        assert "onCommandsFound:" in service
        assert "AiCommands.merge(" in service


class TestSkillHeaderParsing:
    """Описание в живых скиллах написано тремя разными способами."""

    def write_skill(self, root: Path, name: str, header: str) -> None:
        folder = root / name
        folder.mkdir(parents=True)
        (folder / "SKILL.md").write_text(header, encoding="utf-8")

    def test_plain_one_line_description(self, tmp_path):
        self.write_skill(tmp_path, "plain",
                         "---\nname: plain\ndescription: Does one thing\n---\n\n# Plain\n")
        assert scan(f"m={tmp_path}") == [("m", "plain", "Does one thing")]

    def test_folded_block_description(self, tmp_path):
        """`description: >-` — маркер, а не описание.

        Взять первую строку значило бы показать человеку ">-".
        """
        self.write_skill(tmp_path, "folded",
                         "---\nname: folded\ndescription: >-\n  First part\n  second part\n---\n")
        assert scan(f"m={tmp_path}") == [("m", "folded", "First part second part")]

    def test_literal_block_description(self, tmp_path):
        self.write_skill(tmp_path, "literal",
                         "---\nname: literal\ndescription: |\n  Line one\n  Line two\n---\n")
        assert scan(f"m={tmp_path}") == [("m", "literal", "Line one Line two")]

    def test_continuation_backslash_is_not_shown(self, tmp_path):
        """Простая строка YAML метит перенос хвостовым \\ — он служебный."""
        self.write_skill(tmp_path, "wrapped",
                         "---\nname: wrapped\ndescription: Generates code using\\\n"
                         "  the pandas-style API\n---\n")
        assert scan(f"m={tmp_path}") == [("m", "wrapped", "Generates code using the pandas-style API")]

    def test_next_key_ends_the_description(self, tmp_path):
        self.write_skill(tmp_path, "keyed",
                         "---\nname: keyed\ndescription: Short\nlicense: MIT\n---\n")
        assert scan(f"m={tmp_path}") == [("m", "keyed", "Short")]

    def test_prompt_files_are_commands_too(self, tmp_path):
        """У codex команды — это файлы промптов, а не каталоги скиллов."""
        (tmp_path / "review.md").write_text("Review the diff carefully\n", encoding="utf-8")
        assert scan(f"m={tmp_path}") == [("m", "review", "Review the diff carefully")]

    def test_missing_directory_is_not_an_error(self, tmp_path):
        """У человека без агента каталога нет — это норма, а не поломка."""
        assert scan(f"m={tmp_path}/nothing-here") == []

    def test_same_command_from_two_directories_appears_once(self, tmp_path):
        """Скилл лежит и во встроенных, и в своих — команда всё равно одна."""
        for where in ("builtin", "mine"):
            self.write_skill(tmp_path / where, "dup",
                             f"---\nname: dup\ndescription: from {where}\n---\n")
        rows = scan(f"m={tmp_path}/builtin", f"m={tmp_path}/mine")
        assert [r[1] for r in rows] == ["dup"]
