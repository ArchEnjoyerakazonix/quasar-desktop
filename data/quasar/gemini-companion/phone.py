"""Управление Android-телефоном по adb.

Телефон подключается кабелем с включённой отладкой по USB, либо по сети
через `adb pair` и `adb connect`. Ничего не ставится на сам телефон.

Что здесь сознательно не делается:

  разблокировка с вводом PIN — набирать код устройства из голосового
    помощника нельзя: он живёт в истории команд, в логах и в чужих ушах.
    Отсюда только пробуждение экрана и свайп; если стоит код, его вводит
    хозяин;

  отправка сообщений и звонки конкретным людям — для этого надо читать
    контакты, а это переписка, которой здесь не место. Открыть приложение
    и передать управление человеку — достаточно.
"""
import asyncio
import shlex

TIMEOUT = 12

# Дружелюбные имена к пакетам. Список короткий намеренно: всё остальное
# находится через поиск по установленным пакетам, а не копится здесь.
KNOWN = {
    "телеграм": "org.telegram.messenger",
    "telegram": "org.telegram.messenger",
    "ютуб": "com.google.android.youtube",
    "youtube": "com.google.android.youtube",
    "камера": "com.android.camera",
    "браузер": "com.android.chrome",
    "chrome": "com.android.chrome",
    "настройки": "com.android.settings",
    "музыка": "com.spotify.music",
    "spotify": "com.spotify.music",
}


async def adb(*args: str, timeout: float = TIMEOUT) -> tuple[int, str]:
    """Выполнить adb. Возвращает код возврата и вывод одной строкой."""
    try:
        proc = await asyncio.create_subprocess_exec(
            "adb", *args,
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.STDOUT)
    except FileNotFoundError:
        return 127, "adb не установлен"
    try:
        out, _ = await asyncio.wait_for(proc.communicate(), timeout)
    except asyncio.TimeoutError:
        proc.kill()
        await proc.wait()
        return 124, "телефон не ответил"
    return proc.returncode or 0, out.decode(errors="replace").strip()


async def devices() -> list[str]:
    """Серийники подключённых и авторизованных устройств."""
    code, out = await adb("devices")
    if code != 0:
        return []
    found = []
    for line in out.splitlines()[1:]:
        parts = line.split()
        # unauthorized означает, что на телефоне не нажали «разрешить»:
        # такое устройство видно, но команд не принимает.
        if len(parts) >= 2 and parts[1] == "device":
            found.append(parts[0])
    return found


async def require_phone() -> str | None:
    """Пусто, если телефон готов; иначе объяснение для человека."""
    if not await devices():
        code, out = await adb("devices")
        if "unauthorized" in out:
            return ("телефон подключён, но не разрешил отладку — "
                    "подтвердите запрос на его экране")
        if code == 127:
            return "adb не установлен"
        return ("телефон не подключён: нужен кабель с включённой отладкой "
                "по USB либо adb connect по сети")
    return None


async def status() -> str:
    problem = await require_phone()
    if problem:
        return problem
    _, model = await adb("shell", "getprop", "ro.product.model")
    _, level = await adb("shell", "dumpsys", "battery")
    charge = ""
    for line in level.splitlines():
        if "level:" in line:
            charge = line.split(":")[-1].strip()
            break
    _, screen = await adb("shell", "dumpsys", "power")
    awake = "экран включён" if "mWakefulness=Awake" in screen else "экран погашен"
    return f"{model or 'телефон'}: {awake}" + (f", заряд {charge}%" if charge else "")


async def wake() -> str:
    """Разбудить экран и смахнуть шторку блокировки.

    Если стоит PIN или отпечаток — дальше человек сам. Здесь про это и
    сообщается прямо, а не изображается успех.
    """
    problem = await require_phone()
    if problem:
        return problem
    await adb("shell", "input", "keyevent", "KEYCODE_WAKEUP")
    await adb("shell", "input", "swipe", "500", "1500", "500", "500")
    _, out = await adb("shell", "dumpsys", "window")
    if "mDreamingLockscreen=true" in out or "isStatusBarKeyguard=true" in out:
        return "экран разбудил, но телефон заперт — код введите сами"
    return "телефон разбужен"


async def packages(query: str) -> list[str]:
    """Установленные пакеты, в имени которых есть query."""
    code, out = await adb("shell", "pm", "list", "packages")
    if code != 0:
        return []
    needle = query.lower()
    return [l.split(":", 1)[-1].strip() for l in out.splitlines()
            if needle in l.lower()]


async def open_app(name: str) -> str:
    problem = await require_phone()
    if problem:
        return problem
    wanted = (name or "").strip().lower()
    if not wanted:
        return "не сказано, что открыть"
    package = KNOWN.get(wanted)
    if package is None:
        found = await packages(wanted)
        if not found:
            return f"на телефоне нет ничего похожего на «{name}»"
        # Самое короткое имя обычно и есть само приложение, а не его
        # спутники вроде com.foo.bar.overlay.
        package = min(found, key=len)
    code, out = await adb("shell", "monkey", "-p", package,
                          "-c", "android.intent.category.LAUNCHER", "1")
    if code != 0 or "No activities found" in out:
        return f"не удалось открыть {package}"
    return f"открыл {package}"


async def press(key: str) -> str:
    """Нажать кнопку телефона: home, back, power, volup, voldown, play."""
    problem = await require_phone()
    if problem:
        return problem
    keys = {
        "home": "KEYCODE_HOME", "домой": "KEYCODE_HOME",
        "back": "KEYCODE_BACK", "назад": "KEYCODE_BACK",
        "power": "KEYCODE_POWER",
        "volup": "KEYCODE_VOLUME_UP", "громче": "KEYCODE_VOLUME_UP",
        "voldown": "KEYCODE_VOLUME_DOWN", "тише": "KEYCODE_VOLUME_DOWN",
        "play": "KEYCODE_MEDIA_PLAY_PAUSE", "пауза": "KEYCODE_MEDIA_PLAY_PAUSE",
        "next": "KEYCODE_MEDIA_NEXT", "дальше": "KEYCODE_MEDIA_NEXT",
    }
    code_name = keys.get((key or "").strip().lower())
    if code_name is None:
        return f"не знаю кнопку «{key}»"
    await adb("shell", "input", "keyevent", code_name)
    return f"нажал {key}"


async def mirror() -> str:
    """Показать экран телефона на рабочем столе через scrcpy."""
    problem = await require_phone()
    if problem:
        return problem
    try:
        await asyncio.create_subprocess_exec(
            "hyprctl", "dispatch", "exec", "scrcpy",
            stdout=asyncio.subprocess.DEVNULL,
            stderr=asyncio.subprocess.DEVNULL)
    except FileNotFoundError:
        return "hyprctl не найден"
    return "показываю экран телефона"


async def connect(address: str) -> str:
    """Подключиться по сети: адрес вида 192.168.1.50:5555."""
    target = (address or "").strip()
    if not target:
        return "не сказан адрес"
    code, out = await adb("connect", shlex.quote(target), timeout=8)
    if code != 0 or "failed" in out.lower() or "cannot" in out.lower():
        return f"не подключился: {out.splitlines()[0] if out else 'без ответа'}"
    return f"подключился к {target}"
