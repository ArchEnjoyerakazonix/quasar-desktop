import json
import os
import socket
import subprocess
import threading
import time
from pathlib import Path
from typing import Optional, Callable, Dict, Any

from config import MPV_SOCK_PATH

class MpvController:
    def __init__(self, sock_path: Path = MPV_SOCK_PATH):
        self.sock_path = Path(sock_path)
        self.process: Optional[subprocess.Popen] = None
        self.sock: Optional[socket.socket] = None
        self.lock = threading.Lock()
        self.running = False
        self._msg_id = 1

        # Current playback state cache
        self.time_pos = 0.0
        self.duration = 0.0
        self.is_paused = True
        self.speed = 1.0
        self.volume = 100.0
        self.filename = ""
        self.is_loaded = False

        # Callbacks
        self.on_eof_callback: Optional[Callable[[], None]] = None
        self.on_pos_update_callback: Optional[Callable[[float, float], None]] = None
        self.on_pause_change_callback: Optional[Callable[[bool], None]] = None
        self.on_duration_change_callback: Optional[Callable[[float], None]] = None

    def start_mpv(self):
        """Start mpv process with IPC enabled."""
        if self.sock_path.exists():
            try:
                self.sock_path.unlink()
            except OSError:
                pass

        cmd = [
            "mpv",
            "--idle=yes",
            f"--input-ipc-server={self.sock_path}",
            "--no-video",
            "--no-terminal",
            "--scripts=",
            "--load-scripts=no",
            "--audio-display=no",
            "--gapless-audio=yes",
            "--keep-open=yes",
            "--volume=100",
        ]
        self.process = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        
        # Wait for socket to become available
        for _ in range(50):
            time.sleep(0.05)
            if self.sock_path.exists():
                break

        self.connect()

    def connect(self):
        """Connect to mpv IPC socket."""
        try:
            self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            self.sock.connect(str(self.sock_path))
            self.running = True
            
            # Start event listener thread
            threading.Thread(target=self._event_listener, daemon=True).start()

            # Observe critical properties
            self._observe_property("time-pos")
            self._observe_property("pause")
            self._observe_property("duration")
            self._observe_property("speed")
            self._observe_property("volume")
            self._observe_property("filename")
        except Exception as e:
            print(f"[mpv_controller] connection failed: {e}")

    def send_command(self, *args) -> Optional[Any]:
        """Send a raw command to mpv via IPC."""
        with self.lock:
            if not self.sock:
                return None
            msg_id = self._msg_id
            self._msg_id += 1
            payload = json.dumps({"command": list(args), "request_id": msg_id}) + "\n"
            try:
                self.sock.sendall(payload.encode("utf-8"))
            except Exception as e:
                print(f"[mpv_controller] error sending command: {e}")
                return None

    def _observe_property(self, prop_name: str):
        self.send_command("observe_property", self._msg_id, prop_name)

    def _event_listener(self):
        """Listen to incoming json events from mpv."""
        buffer = ""
        while self.running and self.sock:
            try:
                data = self.sock.recv(4096)
                if not data:
                    break
                buffer += data.decode("utf-8", errors="ignore")
                while "\n" in buffer:
                    line, buffer = buffer.split("\n", 1)
                    line = line.strip()
                    if not line:
                        continue
                    try:
                        msg = json.loads(line)
                        self._handle_message(msg)
                    except json.JSONDecodeError:
                        pass
            except Exception:
                break

    def _handle_message(self, msg: Dict[str, Any]):
        event = msg.get("event")
        if event == "property-change":
            name = msg.get("name")
            val = msg.get("data")
            if name == "time-pos" and val is not None:
                self.time_pos = float(val)
                if self.on_pos_update_callback:
                    self.on_pos_update_callback(self.time_pos, self.duration)
            elif name == "duration" and val is not None:
                self.duration = float(val)
                if self.on_duration_change_callback:
                    self.on_duration_change_callback(self.duration)
            elif name == "pause" and val is not None:
                new_pause = bool(val)
                if self.is_paused != new_pause:
                    self.is_paused = new_pause
                    if self.on_pause_change_callback:
                        self.on_pause_change_callback(self.is_paused)
            elif name == "speed" and val is not None:
                self.speed = float(val)
            elif name == "volume" and val is not None:
                self.volume = float(val)
            elif name == "filename" and val is not None:
                self.filename = str(val)
                self.is_loaded = True
        elif event == "end-file":
            reason = msg.get("reason")
            # eof means playback naturally reached the end of the file
            if reason == "eof":
                if self.on_eof_callback:
                    self.on_eof_callback()

    def load_file(self, file_path: Path, start_pos: float = 0.0, pause: bool = False):
        """Load an audio file into mpv and optionally seek to a start position."""
        self.is_loaded = False
        self.filename = file_path.name
        self.send_command("loadfile", str(file_path.resolve()), "replace")
        if start_pos > 0.0:
            self.send_command("set_property", "time-pos", start_pos)
        self.send_command("set_property", "pause", pause)
        self.is_paused = pause

    def play(self):
        self.send_command("set_property", "pause", False)
        self.is_paused = False

    def pause(self):
        self.send_command("set_property", "pause", True)
        self.is_paused = True

    def toggle(self):
        if self.is_paused:
            self.play()
        else:
            self.pause()

    def seek_relative(self, seconds: float):
        self.send_command("seek", seconds, "relative+exact")

    def seek_absolute(self, seconds: float):
        seconds = max(0.0, seconds)
        if self.duration > 0:
            seconds = min(seconds, self.duration)
        self.send_command("set_property", "time-pos", seconds)
        self.time_pos = seconds

    def set_speed(self, speed: float):
        speed = max(0.5, min(3.0, speed))
        self.send_command("set_property", "speed", speed)
        self.speed = speed

    def set_volume(self, volume: float):
        volume = max(0.0, min(100.0, volume))
        self.send_command("set_property", "volume", volume)
        self.volume = volume

    def stop(self):
        self.send_command("stop")
        self.is_loaded = False
        self.is_paused = True

    def close(self):
        self.running = False
        if self.sock:
            try:
                self.sock.close()
            except OSError:
                pass
        if self.process:
            try:
                self.process.terminate()
                self.process.wait(timeout=1.0)
            except Exception:
                try:
                    self.process.kill()
                except Exception:
                    pass
        if self.sock_path.exists():
            try:
                self.sock_path.unlink()
            except OSError:
                pass
