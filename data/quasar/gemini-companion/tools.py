#!/usr/bin/env python3
"""Что компаньон умеет делать, а не только говорить.

Каждый инструмент дёргает настоящую цель IPC работающего шелла — те же, что
вызываются из терминала командой `qs -c quasar ipc call`. Выдуманных здесь
нет: список сверен с services/ShellRoot.qml.

Объявление и исполнение лежат рядом намеренно. Разъедься они — модель начнёт
звать то, чего мы не делаем, и узнается это молчанием в ответ.
"""
import asyncio
import shutil

from google.genai import types

import obsidian
import phone

QS = ["qs", "-c", "quasar", "ipc", "call"]


async def _ipc(*args: str) -> str:
    if shutil.which("qs") is None:
        return "оболочка недоступна: команда qs не найдена"
    proc = await asyncio.create_subprocess_exec(
        *QS, *args,
        stdout=asyncio.subprocess.PIPE, stderr=asyncio.subprocess.PIPE)
    out, err = await proc.communicate()
    if proc.returncode != 0:
        return "не вышло: " + (err.decode().strip() or f"код {proc.returncode}")
    return out.decode().strip() or "готово"


async def set_volume(percent: float) -> str:
    value = max(0.0, min(100.0, float(percent)))
    await _ipc("audio", "setVolume", str(value / 100.0))
    return f"громкость {value:.0f}%"


async def set_brightness(percent: float) -> str:
    value = max(1.0, min(100.0, float(percent)))
    await _ipc("brightness", "setBrightness", str(value / 100.0))
    return f"яркость {value:.0f}%"


async def toggle_overview() -> str:
    await _ipc("overview", "toggle")
    return "обзор переключён"


async def open_app(name: str) -> str:
    """Запуск по имени. Через оболочку входа, чтобы PATH был человеческий."""
    binary = (name or "").strip()
    if not binary:
        return "нечего запускать"
    if shutil.which(binary) is None:
        return f"не нашёл программу {binary}"
    await asyncio.create_subprocess_exec(
        "setsid", binary,
        stdout=asyncio.subprocess.DEVNULL, stderr=asyncio.subprocess.DEVNULL)
    return f"запустил {binary}"


async def ask_agent(prompt: str) -> str:
    """Передать настоящую работу агенту в виджете ИИ.

    Компаньон болтает, агент работает. Граница проведена здесь: всё, что
    требует читать и править файлы, уходит тому, кто это умеет.
    """
    text = (prompt or "").strip()
    if not text:
        return "пустой запрос"
    await _ipc("ai", "open")
    # askAloud, а не send: оболочка вернёт готовый ответ сюда же голосом.
    # С send ответ оставался на экране, и разговор обрывался на полуслове.
    await _ipc("ai", "askAloud", text)
    return "передал агенту, он ответит вслух"


async def obsidian_note(text: str) -> str:
    return await obsidian.note(text)


async def obsidian_find(query: str) -> str:
    return await obsidian.find(query)


async def phone_status() -> str:
    return await phone.status()


async def phone_wake() -> str:
    return await phone.wake()


async def phone_open(name: str) -> str:
    return await phone.open_app(name)


async def phone_press(key: str) -> str:
    return await phone.press(key)


async def phone_mirror() -> str:
    return await phone.mirror()


HANDLERS = {
    "obsidian_note": obsidian_note,
    "obsidian_find": obsidian_find,
    "phone_status": phone_status,
    "phone_wake": phone_wake,
    "phone_open": phone_open,
    "phone_press": phone_press,
    "phone_mirror": phone_mirror,
    "set_volume": set_volume,
    "set_brightness": set_brightness,
    "toggle_overview": toggle_overview,
    "open_app": open_app,
    "ask_agent": ask_agent,
}


def declarations() -> list[types.Tool]:
    """Описания для модели. Имена и поля совпадают с HANDLERS по построению."""
    return [types.Tool(function_declarations=[
        types.FunctionDeclaration(
            name="set_volume",
            description="Установить громкость звука в процентах от 0 до 100.",
            parameters=types.Schema(
                type=types.Type.OBJECT,
                properties={"percent": types.Schema(
                    type=types.Type.NUMBER, description="0–100")},
                required=["percent"])),
        types.FunctionDeclaration(
            name="set_brightness",
            description="Установить яркость экрана в процентах от 1 до 100.",
            parameters=types.Schema(
                type=types.Type.OBJECT,
                properties={"percent": types.Schema(
                    type=types.Type.NUMBER, description="1–100")},
                required=["percent"])),
        types.FunctionDeclaration(
            name="toggle_overview",
            description="Показать или спрятать обзор рабочих столов и окон."),
        types.FunctionDeclaration(
            name="open_app",
            description="Запустить программу по имени её команды, например kitty или firefox.",
            parameters=types.Schema(
                type=types.Type.OBJECT,
                properties={"name": types.Schema(
                    type=types.Type.STRING, description="имя команды")},
                required=["name"])),
        types.FunctionDeclaration(
            name="obsidian_note",
            description=(
                "Записать мысль в ежедневник Obsidian. Пользуйся, когда просят "
                "запомнить, записать, отметить или добавить в заметки."),
            parameters=types.Schema(
                type=types.Type.OBJECT,
                properties={"text": types.Schema(
                    type=types.Type.STRING, description="что записать")},
                required=["text"])),
        types.FunctionDeclaration(
            name="obsidian_find",
            description=(
                "Найти заметки Obsidian по слову. Возвращает только названия: "
                "текст заметок не читается вслух, его человек открывает сам."),
            parameters=types.Schema(
                type=types.Type.OBJECT,
                properties={"query": types.Schema(
                    type=types.Type.STRING, description="что искать")},
                required=["query"])),
        types.FunctionDeclaration(
            name="phone_status",
            description=(
                "Состояние Android-телефона: подключён ли, включён ли экран, "
                "заряд. С этого начинай, если просят что-то сделать с телефоном.")),
        types.FunctionDeclaration(
            name="phone_wake",
            description=(
                "Разбудить экран телефона и смахнуть шторку блокировки. "
                "Код блокировки ввести нельзя — об этом скажет сам.")),
        types.FunctionDeclaration(
            name="phone_open",
            description="Открыть приложение на телефоне по имени.",
            parameters=types.Schema(
                type=types.Type.OBJECT,
                properties={"name": types.Schema(
                    type=types.Type.STRING,
                    description="телеграм, ютуб, камера и подобное")},
                required=["name"])),
        types.FunctionDeclaration(
            name="phone_press",
            description=(
                "Нажать кнопку телефона: домой, назад, громче, тише, пауза, "
                "дальше."),
            parameters=types.Schema(
                type=types.Type.OBJECT,
                properties={"key": types.Schema(type=types.Type.STRING)},
                required=["key"])),
        types.FunctionDeclaration(
            name="phone_mirror",
            description="Показать экран телефона на рабочем столе."),
        types.FunctionDeclaration(
            name="ask_agent",
            description=(
                "Передать задачу агенту-программисту в панели ИИ: читать и "
                "править файлы, писать код, разбираться в проекте. Используй, "
                "когда просят сделать что-то с кодом или файлами."),
            parameters=types.Schema(
                type=types.Type.OBJECT,
                properties={"prompt": types.Schema(
                    type=types.Type.STRING, description="задача целиком")},
                required=["prompt"])),
    ])]


async def run(name: str, args: dict) -> str:
    handler = HANDLERS.get(name)
    if handler is None:
        return f"такого инструмента нет: {name}"
    try:
        return await handler(**(args or {}))
    except TypeError as exc:
        return f"неверные доводы для {name}: {exc}"
    except Exception as exc:                      # noqa: BLE001
        return f"{name} не отработал: {type(exc).__name__}"
