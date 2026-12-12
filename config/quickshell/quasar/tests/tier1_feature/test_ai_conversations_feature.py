"""
Tier 1 Feature Tests: conversations
===================================

Начать заново, продолжить последний, вернуться к названному. Формы сняты со
справок живых CLI: у claude это -c и --resume <id>, у agy --continue и
--conversation <id>, у codex не флаг, а другая подкоманда (exec resume
--last), у hermes ничего — он делает это запросами протокола.

Своей истории у виджета нет и не будет: её помнит агент, и второй экземпляр
разошёлся бы с первым на первом же сбое. Поэтому список прошлых разговоров
читается из хранилища самого агента.
"""

import subprocess
import sys

from tests.test_harness import get_project_root, verify_qmldir_entry

ROOT = get_project_root()
MODES = (ROOT / "services" / "AiModes.qml").read_text(encoding="utf-8")
SERVICE = (ROOT / "services" / "AiService.qml").read_text(encoding="utf-8")
SESSION = (ROOT / "services" / "AiSession.qml").read_text(encoding="utf-8")
TALK = (ROOT / "ai" / "AiConversation.qml").read_text(encoding="utf-8")
LISTER = ROOT / "scripts" / "ai-list-sessions.py"


class TestFormsComeFromTheAgentsOwnHelp:
    def test_continue_is_a_flag_for_some_and_a_subcommand_for_others(self):
        assert MODES.count('continueFlags: ["--continue"]') == 2, "claude и agy"
        # У codex продолжение меняет начало командной строки целиком.
        assert '"exec", "resume", "--last"' in MODES

    def test_resume_by_id_uses_each_agents_own_flag(self):
        assert 'sessionFlag: "--resume"' in MODES, "claude"
        assert 'sessionFlag: "--conversation"' in MODES, "agy"

    def test_hermes_claims_neither(self):
        """У ACP это запросы протокола, а не доводы запуска.

        Кнопка, которая ничего не делает, хуже отсутствующей, поэтому у
        hermes её и нет.
        """
        block = MODES[MODES.index('id: "hermes"'):]
        block = block[:block.index('id: "antigravity"')]
        assert "continueFlags: []" in block
        assert 'sessionFlag: ""' in block


class TestIntentSurvivesUntilLaunch:
    def test_intent_is_a_property_not_an_argument(self):
        """Подъём бывает отложенным: первый запрос приходит раньше, чем агент
        встал, и намерение обязано дожить до самого запуска."""
        assert "property bool continuing: false" in SESSION
        assert 'property string resumeId: ""' in SESSION

    def test_intent_is_spent_once(self):
        """Иначе следующий перезапуск — скажем, от смены разрешений — снова
        притащил бы чужую историю."""
        start = SESSION[SESSION.index("function start()"):]
        start = start[:start.index("\n    }")]
        assert "root.continuing = false;" in start
        assert 'root.resumeId = "";' in start


class TestPanelOffersTheThree:
    def test_actions_exist_in_the_service(self):
        for fn in ("newConversation", "continueLast", "resumeSession"):
            assert f"function {fn}(" in SERVICE, fn

    def test_new_conversation_clears_what_the_agent_forgot(self):
        block = SERVICE[SERVICE.index("function newConversation("):]
        block = block[:block.index("\n    }")]
        assert "root.commit(id, [])" in block

    def test_buttons_are_hidden_where_the_agent_cannot(self):
        assert "AiService.canContinue" in TALK
        assert "AiService.canResume" in TALK

    def test_list_is_registered(self):
        assert verify_qmldir_entry(ROOT / "ai" / "qmldir", "AiSessionList",
                                   "AiSessionList.qml", is_singleton=False)


class TestSessionLister:
    def run(self, *args):
        out = subprocess.run([sys.executable, str(LISTER), *args],
                             capture_output=True, text=True, check=True)
        return [l.split("\t") for l in out.stdout.splitlines() if l.strip()]

    def test_unknown_agent_lists_nothing_rather_than_guessing(self):
        """У agy разговоры в базах SQLite, у codex — дерево по датам.

        Гадать по ним значит показать человеку список разговоров, которых нет.
        """
        assert self.run("antigravity", "/tmp") == []
        assert self.run("codex", "/tmp") == []

    def test_missing_folder_is_not_an_error(self):
        assert self.run("claude", "/tmp/nothing-here-at-all") == []

    def test_rows_carry_id_when_and_title(self, tmp_path):
        import json, os
        # Каталог claude — это путь с заменой «/» и «.» на «-».
        home = tmp_path / "home"
        project = home / "work"
        project.mkdir(parents=True)
        escaped = str(project).replace("/", "-").replace(".", "-")
        store = home / ".claude" / "projects" / escaped
        store.mkdir(parents=True)
        (store / "abc-123.jsonl").write_text(
            json.dumps({"type": "ai-title", "aiTitle": "Тот самый разговор"}) + "\n",
            encoding="utf-8")

        env = dict(os.environ, HOME=str(home))
        out = subprocess.run([sys.executable, str(LISTER), "claude", str(project)],
                             capture_output=True, text=True, check=True, env=env)
        rows = [l.split("\t") for l in out.stdout.splitlines() if l.strip()]
        assert len(rows) == 1
        assert rows[0][0] == "abc-123"
        assert rows[0][2] == "Тот самый разговор"
