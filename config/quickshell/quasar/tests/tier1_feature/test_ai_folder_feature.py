"""
Tier 1 Feature Tests: AI working folder
=======================================

Рабочий каталог задаётся при запуске процесса и на лету не меняется. Значит
он принадлежит переписке, а не настройкам: спросить о нём надо до первого
слова, а смена каталога — это другой разговор, а не продолжение прежнего.

Проверяется то, что легко потерять при правке: что без выбора агента не
поднимают, что отправка запрещена, и что перезапуск ждёт выхода процесса, а
не бьёт stop() и start() подряд.
"""

from tests.test_harness import get_project_root, verify_qmldir_entry

ROOT = get_project_root()
SERVICE = (ROOT / "services" / "AiService.qml").read_text(encoding="utf-8")
SESSION = (ROOT / "services" / "AiSession.qml").read_text(encoding="utf-8")
PANEL = (ROOT / "ai" / "AiPanel.qml").read_text(encoding="utf-8")


class TestFolderIsPartOfTheConversation:
    def test_picker_is_registered(self):
        assert verify_qmldir_entry(ROOT / "ai" / "qmldir", "AiFolderPicker",
                                   "AiFolderPicker.qml", is_singleton=False)

    def test_empty_folder_is_a_state_not_a_default(self):
        """Пустой каталог не должен молча означать домашний.

        Иначе агент поднимется не там, и человек узнает об этом только по
        тому, что тот не видит его файлов.
        """
        assert "readonly property bool needsFolder: root.cwd.length === 0" in SERVICE

    def test_agent_is_not_started_before_a_folder_is_chosen(self):
        warm = SERVICE[SERVICE.index("function warmUp()"):]
        warm = warm[:warm.index("\n    }")]
        assert "if (root.needsFolder)" in warm, "прогрев не проверяет каталог"
        assert "return;" in warm

    def test_sending_is_refused_before_a_folder_is_chosen(self):
        send = SERVICE[SERVICE.index("function send(text"):]
        send = send[:send.index("\n    }")]
        assert "root.needsFolder" in send, "отправка не проверяет каталог"

    def test_changing_the_folder_starts_a_new_conversation(self):
        """Агент нового каталога прежней переписки не помнит, и показывать её
        рядом с ним значило бы врать."""
        block = SERVICE[SERVICE.index("function setCwd("):]
        block = block[:block.index("\n    }")]
        assert "root.commit(id, [])" in block, "переписка не очищается"

    def test_the_panel_asks_before_it_offers_an_input(self):
        assert "visible: AiService.needsFolder" in PANEL
        assert "visible: !AiService.needsFolder" in PANEL


class TestRestartWaitsForTheProcess:
    def test_restart_exists_and_waits(self):
        """stop() только просит процесс закрыться.

        start() следом видел его ещё живым и молча выходил — агент оставался
        работать в прежнем каталоге. Поймано на живой смене каталога.
        """
        assert "function restart()" in SESSION
        block = SESSION[SESSION.index("function restart()"):]
        block = block[:block.index("\n    }")]
        assert "m_restartWanted" in block, "перезапуск не запоминает намерение"

    def test_exit_handler_relaunches_and_stays_quiet(self):
        exited = SESSION[SESSION.index("onExited:"):]
        exited = exited[:exited.index("\n        }")]
        assert "root.m_restartWanted" in exited, "выход не поднимает агента заново"
        # Собственный перезапуск не ошибка и не должен попадать в переписку.
        assert "&& !root.m_restartWanted" in exited

    def test_nobody_stops_and_starts_in_one_breath(self):
        """Та самая связка, из-за которой каталог не менялся."""
        squashed = " ".join(SERVICE.split())
        assert "s.stop(); s.start();" not in squashed
