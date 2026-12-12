"""
Tier 1 Feature Tests: AI Modes
==============================

Список агентов живёт в services/AiModes.qml, а не в отдельном .mjs: Quickshell
не перечитывает .mjs при изменении, и правка режима молча не вступала в силу.
Проверки, которые раньше делал node, перенесены сюда — гарантии те же.

Проверяется:
- все четыре режима на месте и заполнены;
- транспорт у каждого из известных двух;
- у agy стоит автоодобрение, иначе он отказывает и не делает ничего;
- переход в десктоп hermes идёт со --skip-build, иначе это npm install;
- каталог передаётся так, как его принимает конкретное приложение.
"""

import re
from pathlib import Path

import pytest

from tests.test_harness import get_project_root, verify_qmldir_entry

MODES_QML = get_project_root() / "services" / "AiModes.qml"


def mode_blocks() -> dict:
    """Разбирает записи режимов из литерала в AiModes.qml.

    Читаем текстом, а не запуском QML: тест обязан работать без экрана и без
    Quickshell, как остальные в этом ярусе. Скобки считаем, а не ловим
    регуляркой — отступы в файле уже менялись однажды, и привязка к ним
    делает тест хрупким.
    """
    text = MODES_QML.read_text(encoding="utf-8")
    body = text[text.index("readonly property var all:"):]

    blocks = {}
    depth = 0
    chunk_start = None
    for i, ch in enumerate(body):
        if ch == "{":
            if depth == 0:
                chunk_start = i
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0 and chunk_start is not None:
                chunk = body[chunk_start:i + 1]
                m = re.search(r'id:\s*"([^"]+)"', chunk)
                if m:
                    blocks[m.group(1)] = chunk
                chunk_start = None
        elif ch == "]" and depth == 0:
            break
    return blocks


class TestAiModesFeature:
    def test_all_four_modes_present_and_filled(self):
        blocks = mode_blocks()
        assert set(blocks) == {"hermes", "antigravity", "claude", "codex"}, blocks.keys()
        for mode_id, chunk in blocks.items():
            for field in ("title", "icon", "transport", "command", "args", "appCwdFlag"):
                assert f"{field}:" in chunk, f"{mode_id}: нет поля {field}"

    def test_every_mode_names_its_own_gui_app(self):
        """У кнопки «открыть приложение» должно быть что открывать.

        Поля обязаны быть у всех четырёх: пустое appCommand значило бы, что
        кнопки нет вовсе, а это решение, которое принимают явно, а не забывают.
        """
        for mode_id, chunk in mode_blocks().items():
            for field in ("appTitle", "appCommand", "appTakesCwd", "appInstallHint"):
                assert f"{field}:" in chunk, f"{mode_id}: нет поля {field}"
            assert 'appCommand: ""' not in chunk, f"{mode_id}: приложение не названо"

    def test_claude_desktop_gets_no_directory(self):
        """claude-desktop не принимает каталог, и лишний довод стал бы запросом.

        У hermes и antigravity каталог, наоборот, обязателен — иначе окно
        открывается не в том проекте.
        """
        blocks = mode_blocks()
        assert "appTakesCwd: false" in blocks["claude"]
        assert "appTakesCwd: true" in blocks["hermes"]
        assert "appTakesCwd: true" in blocks["antigravity"]

    def test_transports_are_one_of_two(self):
        for mode_id, chunk in mode_blocks().items():
            transport = re.search(r'transport:\s*"([^"]+)"', chunk).group(1)
            assert transport in ("acp", "streamJson"), f"{mode_id}: чужой транспорт {transport}"

    def test_hermes_speaks_acp_and_others_stream_json(self):
        blocks = mode_blocks()
        assert '"acp"' in blocks["hermes"]
        for mode_id in ("antigravity", "claude", "codex"):
            assert '"streamJson"' in blocks[mode_id], mode_id

    def test_agy_runs_with_auto_approval(self):
        """В потоковом режиме agy не спрашивает разрешения, а отказывает.

        Без флага он не может ни создать файл, ни выполнить команду, и виджет
        выглядит сломанным. Решение владельца машины, записано явно.
        """
        blocks = mode_blocks()
        # Флаг живёт в уровне разрешений, а не в доводах запуска: уровень
        # выбирается, доводы — нет.
        assert '"all"' in blocks["antigravity"]
        assert "--dangerously-skip-permissions" in blocks["antigravity"]
        assert 'permissionDefault: "all"' in blocks["antigravity"]

        # У claude тот же флаг есть как выбор, но не как умолчание: раздавать
        # чужим машинам право править диск без спроса — не то умолчание, с
        # которым публикуют настройки.
        assert 'permissionDefault: "ask"' in blocks["claude"], \
            "решение принималось только про agy"

    def test_every_mode_offers_at_least_one_permission_level(self):
        """Поле обязано быть у всех: иначе непонятно, решали про разрешения
        для этого режима или просто не дошли руки."""
        for mode_id, chunk in mode_blocks().items():
            assert "permissions:" in chunk, f"{mode_id}: нет уровней разрешений"
            assert "permissionDefault:" in chunk, f"{mode_id}: нет умолчания"

    def test_hermes_desktop_skips_the_build(self):
        """Без --skip-build команда запускает npm install и упаковку."""
        assert "--skip-build" in mode_blocks()["hermes"]

    def test_working_directory_is_passed_the_way_each_app_takes_it(self):
        """hermes ждёт флаг, antigravity — позиционный путь.

        Дописать --cwd обоим значит собрать команду, которая не запустится.
        """
        blocks = mode_blocks()
        assert re.search(r'appCwdFlag:\s*"--cwd"', blocks["hermes"])
        assert re.search(r'appCwdFlag:\s*""', blocks["antigravity"])

    def test_registered_in_qmldir(self):
        assert verify_qmldir_entry(
            get_project_root() / "services" / "qmldir",
            "AiModes", "AiModes.qml", is_singleton=True)
