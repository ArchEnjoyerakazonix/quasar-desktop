#!/usr/bin/env python3
"""Жесты с веб-камеры для рабочего стола Arch + Hyprland.

Управляет не курсором, а оболочкой: переключает рабочие столы, открывает
обзор, затыкает голосового компаньона. Курсор трогать бессмысленно — мышь
рядом и она точнее; смысл жестов в том, чтобы дотянуться до действия, не
уводя рук с клавиатуры и не целясь ни во что.

Наружу — построчный JSON, тем же способом, что у компаньона: оболочка
читает события и показывает состояние. Внутрь — команды тем же JSON на
stdin (pause/resume/stop).

Камера включается только когда демон запущен, и кадры никуда не
сохраняются: из каждого берутся координаты точек руки, дальше кадр
выбрасывается.
"""
import argparse
import asyncio
import json
import os
import pathlib
import sys
import time

import cv2
import mediapipe as mp
import numpy as np
from mediapipe.tasks.python import BaseOptions
from mediapipe.tasks.python.vision import (HandLandmarker, HandLandmarkerOptions,
                                           RunningMode)

# Модель кисти. mediapipe 1.0 убрал старый mp.solutions.hands — остался
# Tasks API, которому нужен файл модели рядом. Он качается один раз
# скриптом fetch-model.sh и лежит в репозитории вне git.
MODEL = pathlib.Path(__file__).resolve().parent / "models" / "hand_landmarker.task"

# Кончики пальцев в разметке mediapipe: большой, указательный, средний,
# безымянный, мизинец. И суставы под ними — по ним считается, загнут палец
# или разогнут.
TIPS = (4, 8, 12, 16, 20)
PIPS = (3, 6, 10, 14, 18)


def emit(event: str, **fields) -> None:
    payload = {"event": event}
    payload.update(fields)
    print(json.dumps(payload, ensure_ascii=False), flush=True)


def fingers_up(landmarks) -> tuple[bool, ...]:
    """Какие пальцы разогнуты.

    Для четырёх пальцев признак простой: кончик выше сустава. Большой палец
    считается иначе — он сгибается поперёк ладони, а не вдоль, поэтому
    сравниваются координаты по горизонтали. Без этой оговорки кулак и
    открытая ладонь отличались только на одном пальце из пяти.
    """
    pts = landmarks
    up = []
    # Большой: наружу от ладони. Сторона зависит от того, левая рука или
    # правая, поэтому берём положение относительно основания указательного.
    up.append(abs(pts[4][0] - pts[17][0]) > abs(pts[3][0] - pts[17][0]))
    for tip, pip in zip(TIPS[1:], PIPS[1:]):
        up.append(pts[tip][1] < pts[pip][1])
    return tuple(up)


def classify(landmarks) -> str:
    """Имя жеста или пустая строка."""
    up = fingers_up(landmarks)
    count = sum(up)
    if count == 5:
        return "palm"
    if count == 0:
        return "fist"
    if count == 1 and up[1]:
        return "point"
    if count == 2 and up[1] and up[2]:
        return "two"
    return ""


class Tracker:
    """Жест засчитывается, только когда держится.

    Один кадр ничего не значит: рука проходит через «кулак» по дороге к
    открытой ладони, через «два пальца» — к ладони, и наивная версия
    выстреливала по три действия за один взмах. Поэтому жест должен
    продержаться HOLD кадров подряд, а после срабатывания наступает пауза
    COOLDOWN, пока рука не вернётся в покой.
    """

    HOLD = 5
    COOLDOWN = 1.2

    def __init__(self):
        self.candidate = ""
        self.streak = 0
        self.armed = True
        self.last_fired = 0.0
        self.origin: tuple[float, float] | None = None

    def feed(self, gesture: str, centre: tuple[float, float]) -> str | None:
        if gesture != self.candidate:
            self.candidate = gesture
            self.streak = 1
            self.origin = centre
            return None
        self.streak += 1
        if not gesture:
            # Рука ушла или распрямилась во что-то неопознанное — это и есть
            # возврат в покой, после которого можно стрелять снова.
            if self.streak >= self.HOLD:
                self.armed = True
            return None
        if self.streak != self.HOLD:
            return None
        if not self.armed or time.monotonic() - self.last_fired < self.COOLDOWN:
            return None
        self.armed = False
        self.last_fired = time.monotonic()
        return gesture

    def travel(self, centre: tuple[float, float]) -> float:
        """Насколько рука уехала вбок с начала текущего жеста."""
        if self.origin is None:
            return 0.0
        return centre[0] - self.origin[0]


class Actions:
    """Что делает каждый жест. Через IPC оболочки и hyprctl."""

    def __init__(self, config: str):
        self.config = config

    async def run(self, *args: str) -> None:
        proc = await asyncio.create_subprocess_exec(
            *args,
            stdout=asyncio.subprocess.DEVNULL,
            stderr=asyncio.subprocess.DEVNULL)
        await proc.wait()

    async def ipc(self, *args: str) -> None:
        await self.run("qs", "-c", self.config, "ipc", "call", *args)

    async def hypr(self, *args: str) -> None:
        await self.run("hyprctl", "dispatch", *args)

    async def perform(self, name: str, drift: float) -> str:
        # Ладонь со смещением вбок — это взмах, он листает столы. Ладонь на
        # месте — «тихо», самый нужный жест: заткнуть компаньона, не ища
        # клавишу.
        if name == "palm":
            if drift < -0.12:
                await self.hypr("workspace", "e+1")
                return "следующий рабочий стол"
            if drift > 0.12:
                await self.hypr("workspace", "e-1")
                return "предыдущий рабочий стол"
            await self.ipc("companion", "hush")
            return "тихо"
        if name == "fist":
            await self.ipc("overview", "toggle")
            return "обзор"
        if name == "two":
            await self.ipc("companion", "toggle")
            return "компаньон"
        if name == "point":
            await self.ipc("ai", "toggle")
            return "панель ИИ"
        return ""


class Gestures:
    def __init__(self, camera: int, config: str, every: int):
        self.camera = camera
        self.actions = Actions(config)
        self.tracker = Tracker()
        self.paused = False
        self.stopping = False
        # Разбирать каждый кадр незачем: 30 кадров в секунду греют процессор
        # без всякой пользы, жест живёт десятые доли секунды.
        self.every = max(1, every)

    async def read_commands(self) -> None:
        loop = asyncio.get_running_loop()
        reader = asyncio.StreamReader()
        try:
            await loop.connect_read_pipe(
                lambda: asyncio.StreamReaderProtocol(reader), sys.stdin)
        except (OSError, ValueError):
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
            if what == "pause":
                self.paused = True
                emit("state", value="paused")
            elif what == "resume":
                self.paused = False
                emit("state", value="watching")
            elif what == "stop":
                self.stopping = True
                return

    async def watch(self) -> None:
        cam = cv2.VideoCapture(self.camera, cv2.CAP_V4L2)
        if not cam.isOpened():
            emit("error", text=f"камера {self.camera} не открылась")
            self.stopping = True
            return
        # Мелкий кадр: рука занимает половину поля, разметке этого хватает, а
        # считается вчетверо быстрее.
        cam.set(cv2.CAP_PROP_FRAME_WIDTH, 640)
        cam.set(cv2.CAP_PROP_FRAME_HEIGHT, 480)
        if not MODEL.exists():
            emit("error", text=f"нет модели {MODEL}, запустите ./fetch-model.sh")
            cam.release()
            self.stopping = True
            return
        # VIDEO, а не IMAGE: в этом режиме разметка помнит предыдущий кадр и
        # ведёт руку, вместо того чтобы искать её заново каждый раз.
        hands = HandLandmarker.create_from_options(HandLandmarkerOptions(
            base_options=BaseOptions(model_asset_path=str(MODEL)),
            running_mode=RunningMode.VIDEO,
            num_hands=1,
            min_hand_detection_confidence=0.6,
            min_tracking_confidence=0.5))
        emit("state", value="watching")
        frame_no = 0
        try:
            while not self.stopping:
                ok, frame = cam.read()
                if not ok:
                    await asyncio.sleep(0.05)
                    continue
                frame_no += 1
                if self.paused or frame_no % self.every:
                    await asyncio.sleep(0)
                    continue
                image = mp.Image(image_format=mp.ImageFormat.SRGB,
                                 data=cv2.cvtColor(frame, cv2.COLOR_BGR2RGB))
                result = hands.detect_for_video(image, int(time.monotonic() * 1000))
                # Кадр дальше не живёт: из него взяты только координаты.
                del frame, image
                marks = (result.hand_landmarks or [None])[0]
                if marks is None:
                    self.tracker.feed("", (0.0, 0.0))
                    await asyncio.sleep(0)
                    continue
                pts = [(p.x, p.y) for p in marks]
                centre = (float(np.mean([p[0] for p in pts])),
                          float(np.mean([p[1] for p in pts])))
                name = classify(pts)
                drift = self.tracker.travel(centre)
                fired = self.tracker.feed(name, centre)
                if fired:
                    did = await self.actions.perform(fired, drift)
                    emit("gesture", name=fired, action=did,
                         drift=round(drift, 3))
                await asyncio.sleep(0)
        finally:
            cam.release()
            hands.close()
            emit("state", value="idle")

    async def run(self) -> None:
        emit("ready", camera=self.camera)
        await asyncio.gather(self.watch(), self.read_commands())
        emit("bye")


async def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--camera", type=int,
                        default=int(os.environ.get("GESTURES_CAMERA", "0")))
    parser.add_argument("--config", default=os.environ.get("qsConfig", "quasar"))
    parser.add_argument("--every", type=int, default=3,
                        help="разбирать каждый N-й кадр")
    args = parser.parse_args()
    await Gestures(args.camera, args.config, args.every).run()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass
