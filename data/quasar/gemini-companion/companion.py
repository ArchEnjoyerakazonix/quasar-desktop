#!/usr/bin/env python3
"""Голосовой компаньон: живой разговор через Gemini Live.

Звук идёт через PipeWire напрямую — pw-record на вход, pw-play на выход.
Питоновские привязки к звуку не нужны вовсе, а значит и ставить нечего.

Три вещи, ради которых здесь код, а не десять строк:

  перебивание — сервер сам решает, что его перебили, и присылает
    interrupted; проигранное к этому моменту надо оборвать, иначе он
    продолжает говорить в пустоту поверх вас;

  пятнадцать минут — потолок звуковой сессии в протоколе. Компаньон,
    живущий дольше, обязан переподключаться по выданной ручке, сохраняя
    разговор. Сервер предупреждает заранее сообщением GoAway;

  своё эхо — микрофон слышит динамики. Решений два. При постоянном
    слухе вход не отправляется, пока он говорит, и перебить его голосом
    нельзя. В режиме кнопки (COMPANION_PTT, команда ptt) микрофон открыт
    ровно пока она зажата: эху неоткуда взяться, а нажатие посреди его
    реплики её обрывает.
"""
import array
import asyncio
import math
import json
import os
import pathlib
import signal
import sys
import time

env = pathlib.Path.home() / ".config/quasar-companion/env"
for line in env.read_text().splitlines():
    if "=" in line and not line.startswith("#"):
        k, v = line.split("=", 1)
        os.environ.setdefault(k.strip(), v.strip())

from google import genai
from google.genai import types

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import tools  # noqa: E402

MODEL = "gemini-2.5-flash-native-audio-latest"
IN_RATE, OUT_RATE = 16000, 24000
CHUNK = 3200                      # 100 мс при 16 кГц моно, 16 бит

# Встроенный микрофон этой машины пишет тихо: замерено, речь приходит на
# уровне нескольких процентов от шкалы. Усиливаем у себя, а не выкручиваем
# системную громкость: там за 120% начинается клиппинг, и то, что вышло за
# край, уже не вернуть.
GAIN = 4.0

# Голос. Лежит отдельным файлом рядом с ключом, а не в настройках оболочки:
# те чистятся приложением настроек от незнакомых ключей, и голос оттуда
# вымело бы при первом же запуске.
VOICE_FILE = pathlib.Path.home() / ".config/quasar-companion/voice"

# Имена, которые сервер принимает у этой модели. Список не из документации —
# он проверен подстановкой: каждое имя открывало сессию, а выдуманное
# отвергалось с «voice api_name is not available for model».
VOICES = (
    "Achernar", "Achird", "Algenib", "Algieba", "Alnilam", "Aoede", "Autonoe",
    "Callirrhoe", "Charon", "Despina", "Enceladus", "Erinome", "Fenrir",
    "Gacrux", "Iapetus", "Kore", "Laomedeia", "Leda", "Orus", "Puck",
    "Pulcherrima", "Rasalgethi", "Sadachbia", "Sadaltager", "Schedar",
    "Sulafat", "Umbriel", "Vindemiatrix", "Zephyr", "Zubenelgenubi",
)
DEFAULT_VOICE = "Kore"


def read_voice() -> str:
    """Выбранный голос: файл, потом переменная среды, потом свой."""
    try:
        name = VOICE_FILE.read_text().strip()
    except OSError:
        name = ""
    name = name or os.environ.get("COMPANION_VOICE", "")
    # Неизвестное имя сервер отвергает при соединении, и компаньон тогда не
    # поднимается вовсе — а человек видит только, что «не работает».
    return name if name in VOICES else DEFAULT_VOICE


PERSONA = (
    "Ты голосовой компаньон, живущий в рабочем столе Arch Linux с Hyprland. "
    "Говори по-русски, живо и коротко — это разговор, а не доклад. "
    "Одна-две фразы, если не просят подробнее. "
    "У тебя есть инструменты для управления этим рабочим столом — пользуйся "
    "ими молча, без пересказа того, что собираешься нажать. "
    "Работу с файлами и кодом передавай агенту через ask_agent."
)

# Разговор виден снаружи построчным JSON — тем же способом, каким с шеллом
# говорят агенты. Оболочке нужно знать три вещи: в каком он состоянии, что
# услышал и что сказал.
class SpeechGate:
    """Пропускать наверх только то, что звучит как речь.

    С живого микрофона идёт непрерывный шум комнаты. Серверу это выглядит
    как реплика, которая никогда не кончается: паузы нет, значит человек всё
    ещё говорит, значит отвечать рано. Снаружи — глухота. Проверено: тот же
    демон на записи «речь, потом тишина» разбирает её мгновенно.

    Порог не задан числом, а измеряется: тишина у каждого микрофона своя.
    Берётся уровень шума и требуется заметно громче него.
    """

    LEAD_IN = 3          # кусков до начала речи уходит вместе с ней (300 мс)
    TAIL = 8             # и после её конца (800 мс), чтобы не обрубить слово
    OVER_NOISE = 3.5     # во сколько раз речь должна быть громче шума

    def __init__(self):
        self.noise = 200.0
        self.recent: list[bytes] = []
        self.tail = 0

    @staticmethod
    def level(chunk: bytes) -> float:
        samples = array.array("h")
        samples.frombytes(chunk)
        if not samples:
            return 0.0
        return math.sqrt(sum(float(v) * v for v in samples) / len(samples))

    def feed(self, chunk: bytes) -> list[bytes]:
        """Вернуть то, что следует отправить: пусто, если это тишина."""
        rms = self.level(chunk)
        speaking = rms > self.noise * self.OVER_NOISE

        # Порог следит за звуком всегда: вниз быстро, вверх медленно.
        #
        # Сперва я пересчитывал его только по тихим кускам — и получил
        # замкнутый круг: если начальная оценка ниже настоящего шума, всё
        # подряд считается речью, тихих кусков не бывает, и порог не
        # двигается никогда. Замерено: в пустой комнате наверх уходило 300
        # кусков из 350.
        if rms < self.noise:
            self.noise = self.noise * 0.90 + rms * 0.10
        else:
            self.noise = self.noise * 0.999 + rms * 0.001

        if speaking:
            out = self.recent + [chunk]
            self.recent = []
            self.tail = self.TAIL
            return out

        if self.tail > 0:
            self.tail -= 1
            return [chunk]

        # Держим короткий хвост назад: начало слова обычно тише середины.
        self.recent.append(chunk)
        if len(self.recent) > self.LEAD_IN:
            self.recent.pop(0)
        return []


def amplify(chunk: bytes) -> bytes:
    """Громче, но без обрезания краёв.

    Клиппинг хуже тишины: искажённую речь распознаватель разбирает хуже, чем
    тихую. Поэтому значения не заворачиваются, а упираются в потолок.
    """
    if GAIN == 1.0:
        return chunk
    samples = array.array("h")
    samples.frombytes(chunk)
    for i, value in enumerate(samples):
        boosted = int(value * GAIN)
        samples[i] = 32767 if boosted > 32767 else (-32768 if boosted < -32768 else boosted)
    return samples.tobytes()


# Шина сигналов: крошечные файлы, которые может читать кто угодно, не зная
# ничего про наш протокол. Оболочка берёт состояние из событий на stdout, а
# файлы нужны стороннему — визуализатору, обоям, чему угодно.
BUS = pathlib.Path(
    os.environ.get("XDG_STATE_HOME", os.path.expanduser("~/.local/state"))
) / "quasar-companion"
_WAVE_MIN_INTERVAL = 1 / 15      # 15 записей в секунду хватает на 60 кадров
_last_wave = 0.0


def bus_write(name: str, text: str) -> None:
    """Запись в шину никогда не роняет голос: файл — дело десятое."""
    try:
        BUS.mkdir(parents=True, exist_ok=True)
        tmp = BUS / (name + ".tmp")
        tmp.write_text(text)
        tmp.replace(BUS / name)
    except OSError:
        pass


def wave_from(data: bytes, bars: int = 64) -> list[float]:
    """Огибающая куска звука: bars чисел от 0 до 1."""
    count = len(data) // 2
    if count == 0:
        return [0.0] * bars
    samples = array.array("h")
    samples.frombytes(data[:count * 2])
    step = max(1, count // bars)
    out = []
    for i in range(bars):
        piece = samples[i * step:(i + 1) * step] or samples[-1:]
        peak = max(abs(v) for v in piece) / 32768.0
        out.append(round(min(1.0, peak), 3))
    return out


def emit(event: str, **fields) -> None:
    payload = {"event": event}
    payload.update(fields)
    print(json.dumps(payload, ensure_ascii=False), flush=True)


def config(handle: str | None, ptt: bool = False) -> types.LiveConnectConfig:
    # ptt здесь ничего не меняет и это намеренно: подробности у поля
    # realtime_input_config ниже.
    return types.LiveConnectConfig(
        response_modalities=["AUDIO"],
        system_instruction=PERSONA,
        # Расшифровки обеих сторон: без них на экране нечего показать.
        input_audio_transcription=types.AudioTranscriptionConfig(),
        output_audio_transcription=types.AudioTranscriptionConfig(),
        speech_config=types.SpeechConfig(
            # Язык назван явно. Без него распознавание уходило в грузинский:
            # в журнале стояло «აჰა არა როგორ…» вместо «а как…». Модель
            # многоязычна, и на коротких тихих репликах угадывает неверно.
            language_code="ru-RU",
            voice_config=types.VoiceConfig(
                prebuilt_voice_config=types.PrebuiltVoiceConfig(
                    voice_name=read_voice()))),
        # Пауза, после которой реплика считается законченной. Меньше 500 мс —
        # перебивает задумавшегося, больше 800 — разговор провисает.
        #
        # Детектор остаётся включённым и с кнопкой. Выключить его и задавать
        # границы вручную через activity_start/activity_end — то, что описано
        # для push-to-talk, — здесь пробовал: сессия переставала слышать
        # вообще, ни одной расшифровки за прогон. Кнопка поэтому только
        # открывает и закрывает поток, а где кончилась фраза, решает сервер.
        realtime_input_config=types.RealtimeInputConfig(
            automatic_activity_detection=types.AutomaticActivityDetection(
                # Пороги — серверные по умолчанию. Я однажды поставил
                # «начинать речь неохотно», рассудив, что шум держит реплику
                # открытой. Догадка стоила рабочего слуха: с ней тихий
                # ноутбучный микрофон перестал считаться речью вовсе.
                silence_duration_ms=700, prefix_padding_ms=200)),
        # Ручка выдаётся сервером и позволяет вернуться в тот же разговор
        # после обрыва по времени.
        session_resumption=types.SessionResumptionConfig(handle=handle),
        context_window_compression=types.ContextWindowCompressionConfig(
            sliding_window=types.SlidingWindow()),
        tools=tools.declarations(),
    )


class Speaker:
    """Воспроизведение с возможностью оборвать начатое.

    Отдельный pw-play на каждый ход: оборвать очередь внутри трубы нечем, а
    убить процесс и поднять новый — мгновенно и надёжно.
    """

    def __init__(self):
        self.proc: asyncio.subprocess.Process | None = None
        # До какого мгновения звук ещё играет.
        #
        # Раньше «говорит» снималось по концу хода — но ход кончается, когда
        # модель договорила, а из динамиков её речь идёт ещё секунды. Микрофон
        # слышал этот хвост, сервер считал его перебиванием и обрывал ответ.
        # В журнале это выглядело как очередь «interrupted» и полная тишина.
        self.busy_until = 0.0

    @property
    def busy(self) -> bool:
        return time.monotonic() < self.busy_until

    async def write(self, data: bytes) -> None:
        if self.proc is None or self.proc.returncode is not None:
            # Своё имя потоку, а не общее «pw-play».
            #
            # PipeWire помнит громкость и глушение по имени приложения. У
            # «pw-play» в этой памяти оказалось mute=yes — и компаньон
            # говорил в заглушённый поток: события шли, расшифровка была,
            # звука не было. Под своим именем он берёт чистую запись.
            env = dict(os.environ)
            env["PIPEWIRE_PROPS"] = "{ application.name = quasar-companion }"
            self.proc = await asyncio.create_subprocess_exec(
                "pw-play", "--raw", "--rate", str(OUT_RATE),
                "--channels", "1", "--format", "s16", "-",
                env=env,
                stdin=asyncio.subprocess.PIPE,
                # Ошибки наружу: с погашенным потоком ошибок сломанное
                # воспроизведение и тишина выглядят одинаково.
                stderr=None)
            emit("player", state="started", pid=self.proc.pid)
            # Смерть проигрывателя — событие: без неё «он молчит» и «он
            # говорит в никуда» неразличимы.
            asyncio.create_task(self._watch(self.proc))
        assert self.proc.stdin is not None
        # Огибающая наружу: оболочке — чтобы кнопка в баре жила в такт
        # голосу, шине — чтобы то же смог кто угодно ещё. Не чаще 15 раз в
        # секунду: на 60 кадрах этого хватает, а событий иначе сотни.
        global _last_wave
        now_wave = time.monotonic()
        if now_wave - _last_wave >= _WAVE_MIN_INTERVAL:
            _last_wave = now_wave
            bars = wave_from(data)
            emit("wave", samples=bars)
            bus_write("wave.json", json.dumps({"ts": round(now_wave, 3),
                                               "samples": bars}))

        # Сколько это играет: 16 бит, моно, 24 кГц.
        seconds = len(data) / 2 / OUT_RATE
        now = time.monotonic()
        self.busy_until = max(self.busy_until, now) + seconds

        self.proc.stdin.write(data)
        try:
            await self.proc.stdin.drain()
        except (BrokenPipeError, ConnectionResetError):
            self.proc = None

    @staticmethod
    async def _watch(proc: asyncio.subprocess.Process) -> None:
        code = await proc.wait()
        emit("player", state="exited", pid=proc.pid, code=code)

    async def stop(self) -> None:
        bus_write("wave.json", json.dumps({"ts": 0, "samples": [0.0] * 64}))
        if self.proc is None:
            return
        proc, self.proc = self.proc, None
        self.busy_until = 0.0
        try:
            proc.kill()
            await proc.wait()
        except ProcessLookupError:
            pass


class Companion:
    def __init__(self):
        self.speaker = Speaker()
        self.handle: str | None = None
        self.speaking = False
        self.stopping = False
        self.muted = False
        self.state = ""
        # Push-to-talk. Слушать всё время получается только в наушниках: пока
        # он говорит, микрофон закрыт от собственного эха, и перебить его
        # голосом нечем. Кнопка снимает вопрос целиком — микрофон открыт
        # ровно пока она зажата, поэтому эху неоткуда взяться, а нажатие во
        # время его реплики её обрывает.
        self.ptt = os.environ.get("COMPANION_PTT", "") not in ("", "0", "no")
        self.talking = False
        self.session = None
        # Сколько кусков звука ушло наверх. Не украшение: пока этого числа не
        # было, «он меня не слышит» и «микрофон до него не доходит» выглядели
        # одинаково, и поломка с зависшим флагом пряталась несколько часов.
        self.sent = 0
        self.suppressed = 0
        self.gate = SpeechGate()

    def idle_state(self) -> str:
        """Каким должно быть состояние, когда он ничего не делает.

        Считается в одном месте нарочно. Раньше каждый путь выставлял
        "listening" сам, и подключение сессии перебивало состояние,
        выставленное командой: отпущенная кнопка показывалась как открытый
        микрофон, хотя наверх ничего не уходило.
        """
        if self.muted:
            return "muted"
        if self.ptt and not self.talking:
            return "idle"
        return "listening"

    def set_state(self, value: str) -> None:
        """Состояние наружу только при смене: иначе поток событий забьёт
        оболочку сотней одинаковых строк в секунду."""
        if value != self.state:
            self.state = value
            emit("state", value=value)
            bus_write("state", value)

    async def microphone_chunks(self):
        """Куски звука по 100 мс — с микрофона или из файла.

        Файл нужен для проверок: он даёт тот же код с заведомо разборчивой
        речью. Без этого шва «демон не слышит» и «микрофон не тот»
        неразличимы, а различать их, прося человека говорить в нужную
        секунду, уже стоило нескольких потерянных часов.
        """
        fake = os.environ.get("COMPANION_FAKE_MIC", "")
        if fake:
            import wave
            with wave.open(fake) as f:
                data = f.readframes(f.getnframes())
            emit("fakemic", file=fake, seconds=round(len(data) / 2 / IN_RATE, 1))
            for i in range(0, len(data), CHUNK):
                yield data[i:i + CHUNK].ljust(CHUNK, b"\x00")
                await asyncio.sleep(0.1)
            # Тишина в конце: серверу нужна пауза, чтобы понять, что реплика
            # кончилась. С живого микрофона она приходит сама.
            while True:
                yield b"\x00" * CHUNK
                await asyncio.sleep(0.1)
            return

        mic = await asyncio.create_subprocess_exec(
            "pw-record", "--raw", "--rate", str(IN_RATE),
            "--channels", "1", "--format", "s16", "-",
            stdout=asyncio.subprocess.PIPE,
            stderr=asyncio.subprocess.DEVNULL)
        try:
            while True:
                yield await mic.stdout.readexactly(CHUNK)
        except (asyncio.IncompleteReadError, asyncio.CancelledError):
            return
        finally:
            mic.kill()
            await mic.wait()

    async def pump_microphone(self, session) -> None:
        try:
            async for chunk in self.microphone_chunks():
                if self.stopping:
                    return
                # В режиме кнопки решает только она: пока не зажата — наверх
                # не уходит ничего. Эха при этом не бывает по построению, так
                # что проверять speaking и speaker.busy не нужно.
                if self.ptt:
                    if not self.talking or self.muted:
                        self.suppressed += 1
                        # Отчитываемся и когда придерживаем.
                        #
                        # Событие шлётся по счёту отправленных, и в режиме
                        # кнопки счётчик слеп ровно там, где нужен: залипшую
                        # зажатой кнопку — 1050 отправлено, 0 придержано —
                        # видно было только по тому, что первое число росло.
                        if self.suppressed % 50 == 0:
                            emit("mic", sent=self.sent,
                                 suppressed=self.suppressed,
                                 talking=self.talking)
                        continue
                # Пока он говорит, своё же эхо наверх не отправляем. И пока
                # заглушён — тоже: заглушка обязана глушить по-настоящему.
                elif self.speaking or self.speaker.busy or self.muted:
                    self.suppressed += 1
                    continue
                # С кнопкой ворота не нужны и вредны: они держат начало фразы,
                # пока не убедятся, что это речь, и первый слог пропадает.
                # Кнопка уже сказала, что говорят, — отдаём как есть.
                pieces = ([amplify(chunk)] if self.ptt
                          else self.gate.feed(amplify(chunk)))
                for piece in pieces:
                    await session.send_realtime_input(
                        audio=types.Blob(data=piece,
                                         mime_type=f"audio/pcm;rate={IN_RATE}"))
                    self.sent += 1
                    if self.sent % 50 == 0:
                        emit("mic", sent=self.sent, suppressed=self.suppressed,
                             noise=round(self.gate.noise),
                             threshold=round(self.gate.noise * SpeechGate.OVER_NOISE))
        except asyncio.CancelledError:
            pass

    async def pump_replies(self, session) -> str | None:
        """Возвращает причину выхода: 'goaway' — пора переподключаться.

        Поток ответов кончается в конце каждого хода — так устроен SDK, и это
        не обрыв связи. Я принял одно за другое и после каждой реплики
        поднимал новое соединение: шесть «reconnecting» на шесть фраз.
        Разговор шёл, но каждый ход стоил новой сессии. Теперь следующий ход
        ждём на той же.
        """
        while not self.stopping:
            reason = await self.one_turn(session)
            if reason is not None:
                return reason
        return None

    async def one_turn(self, session) -> str | None:
        heard, said = [], []
        async for msg in session.receive():
            if self.stopping:
                return None

            if msg.data:
                self.speaking = True
                self.set_state("speaking")
                await self.speaker.write(msg.data)

            # Модель попросила что-то сделать. Делаем и отвечаем ей —
            # без ответа она ждёт и молчит.
            if msg.tool_call and msg.tool_call.function_calls:
                self.set_state("acting")
                replies = []
                for call in msg.tool_call.function_calls:
                    result = await tools.run(call.name, dict(call.args or {}))
                    emit("did", tool=call.name, result=result)
                    replies.append(types.FunctionResponse(
                        id=call.id, name=call.name, response={"result": result}))
                await session.send_tool_response(function_responses=replies)

            if msg.session_resumption_update and msg.session_resumption_update.resumable:
                self.handle = msg.session_resumption_update.new_handle

            if msg.go_away:
                emit("reconnecting", reason=str(msg.go_away.time_left))
                return "goaway"

            sc = msg.server_content
            if not sc:
                continue

            if sc.interrupted:
                await self.speaker.stop()
                self.speaking = False
                emit("interrupted")

            # Расшифровку отдаём сразу, а не копим до конца хода.
            #
            # Копили — и это скрывало худшее: если сервер считает, что человек
            # всё ещё говорит (комнатный шум держит речь открытой), ход не
            # кончается никогда, и на экране не появляется ни слова. Выглядит
            # как «не слышит», хотя слышит прекрасно.
            if sc.input_transcription and sc.input_transcription.text:
                part = sc.input_transcription.text
                heard.append(part)
                emit("heard", text="".join(heard).strip(), final=False)
            if sc.output_transcription and sc.output_transcription.text:
                part = sc.output_transcription.text
                said.append(part)
                emit("said", text="".join(said).strip(), final=False)

            if sc.turn_complete:
                self.speaking = False
                self.set_state(self.idle_state())
                if heard:
                    emit("heard", text="".join(heard).strip(), final=True)
                if said:
                    emit("said", text="".join(said).strip(), final=True)
                heard, said = [], []
        return None

    async def read_commands(self) -> None:
        """Команды от оболочки. Тем же построчным JSON, что и наружу."""
        loop = asyncio.get_running_loop()
        reader = asyncio.StreamReader()
        try:
            await loop.connect_read_pipe(
                lambda: asyncio.StreamReaderProtocol(reader), sys.stdin)
        except (OSError, ValueError):
            # Запущен без трубы на вход — из терминала, например. Командовать
            # тогда некому, и это не повод падать.
            return
        while not self.stopping:
            line = await reader.readline()
            if not line:
                return
            try:
                command = json.loads(line)
            except ValueError:
                continue
            what = command.get("cmd")
            if what == "mute":
                self.muted = True
                await self.speaker.stop()
                self.set_state("muted")
            elif what == "unmute":
                self.muted = False
                self.set_state(self.idle_state())
            elif what == "hush":
                # Заткнуть на полуслове, не выключая слух.
                await self.speaker.stop()
                self.speaking = False
            elif what == "say":
                # Реплика текстом вместо голоса: когда говорить нельзя, а
                # спросить надо. Модель отвечает так же — голосом.
                text = str(command.get("text", "")).strip()
                if text and self.session is not None:
                    await self.session.send_realtime_input(text=text)
            elif what == "ptt":
                # Переключение режима на ходу: кнопка или постоянный слух.
                self.ptt = bool(command.get("on", True))
                self.talking = False
                self.set_state(self.idle_state())
                emit("mode", ptt=self.ptt)
            elif what == "talk":
                # Кнопка зажата/отпущена. Зажатие на полуслове обрывает его
                # реплику — это и есть перебивание, ради которого всё затеяно.
                held = bool(command.get("held", False))
                if held and not self.talking:
                    await self.speaker.stop()
                    self.speaking = False
                elif not held and self.talking and self.session is not None:
                    # Поток закрыт: без этого сервер ещё ждёт паузы, хотя
                    # говорить уже перестали, и ответ запаздывает.
                    await self.session.send_realtime_input(audio_stream_end=True)
                self.talking = held
                self.set_state(self.idle_state())
            elif what == "stop":
                self.stopping = True
                return

    async def run(self) -> None:
        client = genai.Client(api_key=os.environ["GEMINI_API_KEY"])
        emit("ready", model=MODEL, voice=read_voice())

        while not self.stopping:
            async with client.aio.live.connect(
                    model=MODEL, config=config(self.handle, self.ptt)) as session:
                self.session = session
                # Флаг «говорит» глушит микрофон, и сбрасывался он только по
                # концу хода. Но поток ответов закрывается и сам — мы
                # переподключаемся, а флаг оставался поднятым навсегда, и
                # голос человека больше не уходил наверх. Текстом при этом
                # отвечал, потому что текст микрофон не трогает — так поломка
                # и пряталась. Новая сессия начинается с чистого листа.
                self.speaking = False
                self.set_state(self.idle_state())
                mic = asyncio.create_task(self.pump_microphone(session))
                try:
                    reason = await self.pump_replies(session)
                finally:
                    mic.cancel()
                    await asyncio.gather(mic, return_exceptions=True)
            # Поток ответов кончается не только по GoAway: он штатно
            # завершается и сам. Раньше это принималось за конец работы, и
            # собеседник уходил после первого же обмена — поймано опытом, а
            # не чтением. Уходим только когда просят.
            if self.stopping:
                break
            if reason != "goaway":
                emit("reconnecting", reason="поток ответов закрылся")
            # Небольшая пауза: если связь рвётся сразу, не крутиться впустую.
            await asyncio.sleep(0.5)
        await self.speaker.stop()


async def main() -> None:
    companion = Companion()
    loop = asyncio.get_running_loop()
    running = asyncio.current_task()

    def stop() -> None:
        # Отменяем задачу, а не ставим флаг.
        #
        # Флага мало: в тишине receive() просто ждёт сообщения, которого нет,
        # и проверить флаг некому — программа не выходила по Ctrl+C вовсе,
        # пока с ней не заговорят. Поймано запуском, а не чтением.
        companion.stopping = True
        if running is not None:
            running.cancel()

    for sig in (signal.SIGINT, signal.SIGTERM):
        loop.add_signal_handler(sig, stop)

    commands = asyncio.create_task(companion.read_commands())
    try:
        await companion.run()
    except asyncio.CancelledError:
        pass
    finally:
        commands.cancel()
        await asyncio.gather(commands, return_exceptions=True)
        # Экранируем: отмена уже идёт, а динамик погасить всё равно надо.
        await asyncio.shield(companion.speaker.stop())
        emit("bye")


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        sys.exit(0)
