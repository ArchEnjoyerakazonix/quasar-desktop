"""
Tier 1 Feature Tests: voice companion
=====================================

Разговор ведёт отдельный процесс: звук, сокет и перебивание — не то, что
делают в QML. Оболочка им только управляет и показывает состояние, а говорят
они построчным JSON через stdio — тем же способом, каким с шеллом говорят
агенты.

Проверяется то, что легко потерять правкой: что микрофон не поднимается сам,
что состояние видно, и что объявленные модели инструменты совпадают с теми,
которые демон умеет исполнять.
"""

import json
import re
import subprocess
import sys
from pathlib import Path

from tests.test_harness import get_project_root, verify_qmldir_entry

ROOT = get_project_root()
SERVICE = (ROOT / "services" / "CompanionService.qml").read_text(encoding="utf-8")
SHELL = (ROOT / "services" / "ShellRoot.qml").read_text(encoding="utf-8")
BUNDLED_DAEMON = ROOT.parents[2] / "data" / "quasar" / "gemini-companion"
DAEMON_DIR = BUNDLED_DAEMON if BUNDLED_DAEMON.is_dir() else Path.home() / ".local" / "share" / "quasar" / "gemini-companion"


class TestShellSide:
    def test_service_is_a_singleton(self):
        assert verify_qmldir_entry(ROOT / "services" / "qmldir", "CompanionService",
                                   "CompanionService.qml", is_singleton=True)

    def test_button_is_registered(self):
        assert verify_qmldir_entry(ROOT / "bar" / "qmldir", "CompanionMenu",
                                   "CompanionMenu.qml", is_singleton=False)

    def test_microphone_is_never_raised_by_itself(self):
        """Процесс слушает микрофон и тратит минуты.

        Поднимать его при запуске оболочки нельзя ни при каких удобствах:
        человек должен включить его сам.
        """
        assert "Component.onCompleted" not in SERVICE, \
            "собеседник поднимается сам при запуске шелла"
        assert "running: true" not in SERVICE

    def test_stopping_asks_before_it_kills(self):
        """Демону надо закрыть сокет и погасить воспроизведение."""
        block = SERVICE[SERVICE.index("function stop()"):]
        block = block[:block.index("\n    }")]
        assert 'cmd: "stop"' in block, "процесс убивают, не предупредив"

    def test_state_is_visible_to_the_bar(self):
        """Слушающий микрофон должен быть виден краем глаза."""
        button = (ROOT / "bar" / "CompanionMenu.qml").read_text(encoding="utf-8")
        assert "CompanionService.state" in button
        for state in ("speaking", "acting", "muted"):
            assert f'"{state}"' in button, state
        # «Слушает» — это цвет по умолчанию, и он тревожный намеренно: тот же,
        # которым в интерфейсах показывают запись.
        assert "colError" in button

    def test_ipc_covers_what_a_hotkey_needs(self):
        block = SHELL[SHELL.index('target: "companion"'):]
        block = block[:block.index("\n    }")]
        for fn in ("toggle", "start", "stop", "hush", "mute", "unmute", "say", "status"):
            assert f"function {fn}(" in block, fn


class TestDaemonSide:
    def test_declared_tools_match_the_ones_it_can_run(self):
        """Разъедься они — модель позовёт то, чего мы не делаем, и узнается
        это молчанием в ответ."""
        out = subprocess.run(
            [sys.executable, "-c",
             "import sys; sys.path.insert(0, '.'); import tools, json;"
             "print(json.dumps({'declared': sorted(f.name for f in"
             " tools.declarations()[0].function_declarations),"
             "'handlers': sorted(tools.HANDLERS)}))"],
            capture_output=True, text=True, cwd=DAEMON_DIR, check=True)
        names = json.loads(out.stdout)
        assert names["declared"] == names["handlers"], names

    def test_every_tool_goes_through_the_shell_or_launches(self):
        text = (DAEMON_DIR / "tools.py").read_text(encoding="utf-8")
        # Цели IPC настоящие: их список сверен с ShellRoot.qml.
        for target in re.findall(r'_ipc\("(\w+)"', text):
            assert f'target: "{target}"' in SHELL, f"нет такой цели IPC: {target}"

    def test_daemon_speaks_json_lines(self):
        text = (DAEMON_DIR / "companion.py").read_text(encoding="utf-8")
        assert "def emit(" in text
        assert "json.dumps" in text and "flush=True" in text

    def test_it_does_not_quit_after_one_exchange(self):
        """Поток ответов кончается и сам по себе, не только по GoAway.

        Раньше это принималось за конец работы, и собеседник уходил после
        первого обмена — поймано опытом.
        """
        text = (DAEMON_DIR / "companion.py").read_text(encoding="utf-8")
        assert "if self.stopping:\n                break" in text
        assert 'reason="поток ответов закрылся"' in text
