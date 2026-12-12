"""
Tier 1 Feature Tests: AI widget settings
========================================

Умолчания живут в двух местах: в шелле, который их применяет, и в
defaults.json окна настроек, которое их показывает. Разойтись им нельзя —
человек увидел бы в окне одно, а в панели другое, и ни одно из двух не было
бы враньём по отдельности.

Тест держит сторону шелла: сами значения и то, что каждое из них хоть
где-то применяется. Проверять вторую сторону отсюда нельзя — она в другом
репозитории, — поэтому список умолчаний выписан явно, чтобы расхождение
бросалось в глаза при правке.
"""

import re

from tests.test_harness import get_project_root

ROOT = get_project_root()
SERVICE = (ROOT / "services" / "AiService.qml").read_text(encoding="utf-8")
PANEL = (ROOT / "ai" / "AiPanel.qml").read_text(encoding="utf-8")
# Окно, в котором живёт панель ИИ: ширину карточке задаёт оно.
SHEET = (ROOT / "leftcenter" / "LeftCenter.qml").read_text(encoding="utf-8")
TALK = (ROOT / "ai" / "AiConversation.qml").read_text(encoding="utf-8")

# Те же значения, что в src/core/data/defaults.json окна настроек.
DEFAULTS = {
    "openExpanded": "false",
    "showThoughts": "true",
    "warmOnOpen": "true",
    "sendOnEnter": "true",
    "reuseLastFolder": "false",
    "panelWidth": "392",
    "terminal": '"kitty"',
}


class TestDefaults:
    def test_every_setting_has_the_agreed_default(self):
        for name, value in DEFAULTS.items():
            # Конец строки, а не \b: после закрывающей кавычки границы слова
            # нет, и проверка на "kitty" молча не находила ничего.
            pattern = rf"property\s+\w+\s+{name}:\s*{re.escape(value)}\s*$"
            assert re.search(pattern, SERVICE, re.MULTILINE), \
                f"{name}: умолчание не {value}"


class TestEachSettingActuallyDoesSomething:
    """Переключатель, который ничего не делает, хуже отсутствующего."""

    def test_panel_width_reaches_the_card(self):
        assert "AiService.panelWidth" in SHEET

    def test_open_expanded_is_applied_on_open(self):
        assert "GlobalService.aiPanelExpanded = AiService.openExpanded" in PANEL

    def test_thoughts_can_be_silenced(self):
        block = SERVICE[SERVICE.index("function onThinking("):]
        block = block[:block.index("\n    }")]
        assert "root.showThoughts" in block

    def test_warm_up_can_be_turned_off(self):
        block = SERVICE[SERVICE.index("function warmUp("):]
        block = block[:block.index("\n    }")]
        assert "root.warmOnOpen" in block

    def test_send_key_is_a_choice(self):
        assert "AiService.sendOnEnter" in TALK
        # Shift+Enter переносит строку при любом выборе: это привычка.
        assert "Qt.ShiftModifier" in TALK

    def test_folder_can_be_reused(self):
        assert "function reuseFolderIfAsked()" in SERVICE
        assert "AiService.reuseFolderIfAsked()" in PANEL

    def test_terminal_is_not_hardcoded(self):
        """Настройки уезжают на чужие машины, где kitty может не быть."""
        assert '"kitty", "--title"' not in SERVICE
        assert "root.terminal, \"--title\"" in SERVICE


class TestAgentsCanBeHidden:
    """Убранный агент не исчезает из кода и не теряет настроек."""

    def test_panel_shows_only_enabled_agents(self):
        chips = (ROOT / "ai" / "AiModeChips.qml").read_text(encoding="utf-8")
        assert "AiService.enabledModes" in chips
        assert "model: AiModes.all" not in chips, "чипы снова показывают всех"

    def test_hiding_the_open_agent_moves_to_another(self):
        """Иначе панель показывала бы пустоту вместо разговора."""
        assert "root.m_modeId = root.enabledModes[0].id" in SERVICE


class TestLaunchFlagsComeFromTheAgentsOwnHelp:
    """Флаги сняты со справок живых CLI, а не выдуманы."""

    MODES = (ROOT / "services" / "AiModes.qml").read_text(encoding="utf-8")

    def test_effort_levels_match_each_agent(self):
        # claude принимает пять уровней, agy — три. Перепутать их значит
        # отправить агенту довод, которого он не знает.
        assert '"low", "medium", "high", "xhigh", "max"' in self.MODES
        assert '"low", "medium", "high"]' in self.MODES

    def test_codex_sandbox_policies_are_its_own(self):
        for value in ("read-only", "workspace-write", "danger-full-access"):
            assert value in self.MODES, f"codex: нет политики {value}"

    def test_budget_is_claude_only(self):
        """Потолок трат есть только у claude, и только в режиме --print."""
        block = self.MODES[self.MODES.index("function argsFor("):]
        block = block[:block.index("\n    }")]
        assert "--max-budget-usd" in block
        assert 'id === "claude"' in block

    def test_empty_model_means_the_agent_decides(self):
        block = self.MODES[self.MODES.index("function argsFor("):]
        block = block[:block.index("\n    }")]
        assert "model.length > 0" in block, "пустая модель уехала бы доводом"


class TestSettingsReachTheRunningAgent:
    """Настройку меняют не только в панели, но и в окне настроек.

    Пока перезапуска не было, процесс работал со старым уровнем разрешений, а
    панель показывала новый: человек читал «Allow everything» и получал отказ.
    Поймано на живом процессе — в его доводах не было флага, хотя в настройках
    уровень стоял.
    """

    SESSION = (ROOT / "services" / "AiSession.qml").read_text(encoding="utf-8")

    def test_session_remembers_what_it_launched_with(self):
        assert "m_launchedArgs" in self.SESSION

    def test_changed_options_relaunch_the_agent(self):
        block = self.SESSION[self.SESSION.index("function applyOptionsIfChanged("):]
        block = block[:block.index("\n    }")]
        # Сравниваем доводы, а не свойства: правка, не влияющая на командную
        # строку, не должна ронять прогретый процесс.
        assert "m_launchedArgs" in block and "root.restart()" in block

    def test_every_launch_option_is_watched(self):
        for prop in ("Permission", "Model", "Effort", "Budget", "ExtraDirs"):
            assert f"on{prop}Changed: root.applyOptionsIfChanged()" in self.SESSION, prop


class TestWorkingFolderLimitIsSeparate:
    """У claude рабочий каталог ограничивает запись отдельно от разрешений.

    Даже с полным доступом он отказывается писать вне его и говорит об этом
    прямо. Снимается только доводом --add-dir, и он повторяемый.
    """

    MODES = (ROOT / "services" / "AiModes.qml").read_text(encoding="utf-8")

    def test_add_dir_flag_is_declared_where_it_exists(self):
        assert self.MODES.count('addDirFlag: "--add-dir"') == 3, \
            "флаг есть у claude, agy и codex"
        assert 'addDirFlag: ""' in self.MODES, "у hermes его нет"

    def test_every_extra_folder_gets_its_own_flag(self):
        block = self.MODES[self.MODES.index("function argsFor("):]
        block = block[:block.index("\n    }")]
        assert "for (let d = 0" in block, "довод не повторяется по каталогам"
