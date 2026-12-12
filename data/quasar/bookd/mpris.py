import json
import time
from typing import Dict, Any, Optional

import dbus
import dbus.service
from config import DEFAULT_ARTIST, DEFAULT_ALBUM

INTROSPECTION_XML = """<!DOCTYPE node PUBLIC "-//freedesktop//DTD D-BUS Object Introspection 1.0//EN"
"http://www.freedesktop.org/standards/dbus/1.0/introspect.dtd">
<node>
  <interface name="org.freedesktop.DBus.Introspectable">
    <method name="Introspect">
      <arg name="xml_data" type="s" direction="out"/>
    </method>
  </interface>
  <interface name="org.freedesktop.DBus.Properties">
    <method name="Get">
      <arg name="interface_name" type="s" direction="in"/>
      <arg name="property_name" type="s" direction="in"/>
      <arg name="value" type="v" direction="out"/>
    </method>
    <method name="GetAll">
      <arg name="interface_name" type="s" direction="in"/>
      <arg name="props" type="a{sv}" direction="out"/>
    </method>
    <method name="Set">
      <arg name="interface_name" type="s" direction="in"/>
      <arg name="property_name" type="s" direction="in"/>
      <arg name="value" type="v" direction="in"/>
    </method>
    <signal name="PropertiesChanged">
      <arg name="interface_name" type="s"/>
      <arg name="changed_properties" type="a{sv}"/>
      <arg name="invalidated_properties" type="as"/>
    </signal>
  </interface>
  <interface name="org.mpris.MediaPlayer2">
    <method name="Raise"/>
    <method name="Quit"/>
    <property name="CanQuit" type="b" access="read"/>
    <property name="CanRaise" type="b" access="read"/>
    <property name="HasTrackList" type="b" access="read"/>
    <property name="Identity" type="s" access="read"/>
    <property name="DesktopEntry" type="s" access="read"/>
    <property name="SupportedUriSchemes" type="as" access="read"/>
    <property name="SupportedMimeTypes" type="as" access="read"/>
  </interface>
  <interface name="org.mpris.MediaPlayer2.Player">
    <method name="Next"/>
    <method name="Previous"/>
    <method name="Pause"/>
    <method name="PlayPause"/>
    <method name="Stop"/>
    <method name="Play"/>
    <method name="Seek">
      <arg name="Offset" type="x" direction="in"/>
    </method>
    <method name="SetPosition">
      <arg name="TrackId" type="o" direction="in"/>
      <arg name="Position" type="x" direction="in"/>
    </method>
    <method name="OpenUri">
      <arg name="Uri" type="s" direction="in"/>
    </method>
    <signal name="Seeked">
      <arg name="Position" type="x"/>
    </signal>
    <property name="PlaybackStatus" type="s" access="read"/>
    <property name="LoopStatus" type="s" access="readwrite"/>
    <property name="Rate" type="d" access="readwrite"/>
    <property name="Shuffle" type="b" access="readwrite"/>
    <property name="Metadata" type="a{sv}" access="read"/>
    <property name="Volume" type="d" access="readwrite"/>
    <property name="Position" type="x" access="read"/>
    <property name="MinimumRate" type="d" access="read"/>
    <property name="MaximumRate" type="d" access="read"/>
    <property name="CanControl" type="b" access="read"/>
    <property name="CanPlay" type="b" access="read"/>
    <property name="CanPause" type="b" access="read"/>
    <property name="CanSeek" type="b" access="read"/>
    <property name="CanGoNext" type="b" access="read"/>
    <property name="CanGoPrevious" type="b" access="read"/>
  </interface>
  <interface name="org.bookd.Daemon">
    <method name="JumpChapter">
      <arg name="chapter_num" type="i" direction="in"/>
      <arg name="success" type="b" direction="out"/>
    </method>
    <method name="SetSpeed">
      <arg name="speed" type="d" direction="in"/>
    </method>
    <method name="GetSpeed">
      <arg name="speed" type="d" direction="out"/>
    </method>
    <method name="SetSleepTimer">
      <arg name="seconds" type="i" direction="in"/>
      <arg name="after_chapter" type="b" direction="in"/>
    </method>
    <method name="CancelSleepTimer"/>
    <method name="GetSleepTimer">
      <arg name="remaining" type="i" direction="out"/>
      <arg name="after_chapter" type="b" direction="out"/>
    </method>
    <method name="AddBookmark">
      <arg name="note" type="s" direction="in"/>
      <arg name="id" type="i" direction="out"/>
    </method>
    <method name="GetStatusJson">
      <arg name="status_json" type="s" direction="out"/>
    </method>
    <method name="GetCatalogJson">
      <arg name="query" type="s" direction="in"/>
      <arg name="filter_type" type="s" direction="in"/>
      <arg name="catalog_json" type="s" direction="out"/>
    </method>
    <method name="SetRange">
      <arg name="start_ch" type="i" direction="in"/>
      <arg name="end_ch" type="i" direction="in"/>
      <arg name="success" type="b" direction="out"/>
    </method>
    <method name="ToggleChapter">
      <arg name="chapter_num" type="i" direction="in"/>
      <arg name="success" type="b" direction="out"/>
    </method>
    <method name="SetPlaybackMode">
      <arg name="mode" type="s" direction="in"/>
      <arg name="success" type="b" direction="out"/>
    </method>
    <method name="GetPlaybackMode">
      <arg name="mode" type="s" direction="out"/>
    </method>
    <method name="SetAudioDir">
      <arg name="dir_path" type="s" direction="in"/>
      <arg name="success" type="b" direction="out"/>
    </method>
    <method name="GetAudioDir">
      <arg name="dir_path" type="s" direction="out"/>
    </method>
  </interface>
</node>"""

class BookdMprisService(dbus.service.Object):
    BUS_NAME = "org.mpris.MediaPlayer2.bookd"
    MPRIS_PATH = "/org/mpris/MediaPlayer2"
    
    INTF_INTROSPECT = "org.freedesktop.DBus.Introspectable"
    INTF_MPRIS = "org.mpris.MediaPlayer2"
    INTF_PLAYER = "org.mpris.MediaPlayer2.Player"
    INTF_PROPS = "org.freedesktop.DBus.Properties"
    INTF_BOOKD = "org.bookd.Daemon"

    def __init__(self, bus: dbus.SessionBus, daemon_engine):
        self.bus = bus
        self.engine = daemon_engine
        self.bus_name = dbus.service.BusName(self.BUS_NAME, bus)
        super().__init__(self.bus, self.MPRIS_PATH)

    # =========================================================================
    # org.freedesktop.DBus.Introspectable Interface
    # =========================================================================

    @dbus.service.method(INTF_INTROSPECT, in_signature="", out_signature="s")
    def Introspect(self):
        return INTROSPECTION_XML

    # =========================================================================
    # org.mpris.MediaPlayer2 Root Interface
    # =========================================================================

    @dbus.service.method(INTF_MPRIS, in_signature="", out_signature="")
    def Raise(self):
        pass

    @dbus.service.method(INTF_MPRIS, in_signature="", out_signature="")
    def Quit(self):
        self.engine.stop()

    # =========================================================================
    # org.mpris.MediaPlayer2.Player Interface
    # =========================================================================

    @dbus.service.method(INTF_PLAYER, in_signature="", out_signature="")
    def Next(self):
        self.engine.next_chapter()

    @dbus.service.method(INTF_PLAYER, in_signature="", out_signature="")
    def Previous(self):
        self.engine.prev_chapter()

    @dbus.service.method(INTF_PLAYER, in_signature="", out_signature="")
    def Pause(self):
        self.engine.mpv.pause()

    @dbus.service.method(INTF_PLAYER, in_signature="", out_signature="")
    def PlayPause(self):
        self.engine.mpv.toggle()

    @dbus.service.method(INTF_PLAYER, in_signature="", out_signature="")
    def Stop(self):
        self.engine.mpv.stop()

    @dbus.service.method(INTF_PLAYER, in_signature="", out_signature="")
    def Play(self):
        self.engine.mpv.play()

    @dbus.service.method(INTF_PLAYER, in_signature="x", out_signature="")
    def Seek(self, offset_us: int):
        offset_sec = float(offset_us) / 1_000_000.0
        self.engine.mpv.seek_relative(offset_sec)
        new_pos_us = int(self.engine.mpv.time_pos * 1_000_000)
        self.Seeked(dbus.Int64(new_pos_us))

    @dbus.service.method(INTF_PLAYER, in_signature="ox", out_signature="")
    def SetPosition(self, track_id: dbus.ObjectPath, pos_us: int):
        pos_sec = float(pos_us) / 1_000_000.0
        self.engine.mpv.seek_absolute(pos_sec)
        self.Seeked(dbus.Int64(pos_us))

    @dbus.service.method(INTF_PLAYER, in_signature="s", out_signature="")
    def OpenUri(self, uri: str):
        pass

    @dbus.service.signal(INTF_PLAYER, signature="x")
    def Seeked(self, pos_us: int):
        pass

    # =========================================================================
    # org.freedesktop.DBus.Properties Interface
    # =========================================================================

    @dbus.service.method(INTF_PROPS, in_signature="ss", out_signature="v")
    def Get(self, interface_name: str, property_name: str):
        props = self.GetAll(interface_name)
        if property_name in props:
            return props[property_name]
        raise dbus.exceptions.DBusException(
            f"Property {property_name} not found on {interface_name}",
            name="org.freedesktop.DBus.Error.UnknownProperty"
        )

    @dbus.service.method(INTF_PROPS, in_signature="s", out_signature="a{sv}")
    def GetAll(self, interface_name: str):
        if interface_name == self.INTF_MPRIS:
            return {
                "CanQuit": dbus.Boolean(True),
                "CanRaise": dbus.Boolean(False),
                "HasTrackList": dbus.Boolean(False),
                "Identity": dbus.String("bookd"),
                "DesktopEntry": dbus.String("bookd"),
                "SupportedUriSchemes": dbus.Array(["file"], signature="s"),
                "SupportedMimeTypes": dbus.Array(["audio/mpeg", "audio/mp3"], signature="s"),
            }
        elif interface_name == self.INTF_PLAYER:
            status = "Playing" if (self.engine.mpv.is_loaded and not self.engine.mpv.is_paused) else \
                     ("Paused" if self.engine.mpv.is_loaded else "Stopped")
            
            dur_us = int(self.engine.mpv.duration * 1_000_000)
            pos_us = int(self.engine.mpv.time_pos * 1_000_000)
            cover_url = self.engine.library.get_cover_url()
            title = self.engine.get_current_title()
            file_path = self.engine.library.get_chapter_file(self.engine.current_chapter)
            url_str = f"file://{file_path.resolve()}" if file_path else ""

            meta = {
                "mpris:trackid": dbus.ObjectPath(f"/org/mpris/MediaPlayer2/Track/{self.engine.current_chapter}"),
                "mpris:length": dbus.Int64(dur_us),
                "mpris:artUrl": dbus.String(cover_url),
                "xesam:title": dbus.String(title),
                "xesam:artist": dbus.Array([DEFAULT_ARTIST], signature="s"),
                "xesam:album": dbus.String(DEFAULT_ALBUM),
                "xesam:url": dbus.String(url_str),
            }

            return {
                "PlaybackStatus": dbus.String(status),
                "LoopStatus": dbus.String("None"),
                "Rate": dbus.Double(self.engine.mpv.speed),
                "Shuffle": dbus.Boolean(False),
                "Metadata": dbus.Dictionary(meta, signature="sv"),
                "Volume": dbus.Double(self.engine.mpv.volume / 100.0),
                "Position": dbus.Int64(pos_us),
                "MinimumRate": dbus.Double(0.5),
                "MaximumRate": dbus.Double(3.0),
                "CanControl": dbus.Boolean(True),
                "CanPlay": dbus.Boolean(True),
                "CanPause": dbus.Boolean(True),
                "CanSeek": dbus.Boolean(True),
                "CanGoNext": dbus.Boolean(True),
                "CanGoPrevious": dbus.Boolean(True),
            }
        return {}

    @dbus.service.method(INTF_PROPS, in_signature="ssv", out_signature="")
    def Set(self, interface_name: str, property_name: str, value: Any):
        if interface_name == self.INTF_PLAYER:
            if property_name == "Rate":
                self.engine.set_speed(float(value))
            elif property_name == "Volume":
                self.engine.set_volume(float(value) * 100.0)

    @dbus.service.signal(INTF_PROPS, signature="sa{sv}as")
    def PropertiesChanged(self, interface_name: str, changed_properties: Dict[str, Any], invalidated_properties: list):
        pass

    def notify_properties_changed(self, changed_props: Dict[str, Any]):
        """Emit DBus PropertiesChanged signal for Quasar and playerctl via GLib mainloop."""
        from gi.repository import GLib
        dbus_props = {}
        for k, v in changed_props.items():
            if isinstance(v, bool):
                dbus_props[k] = dbus.Boolean(v)
            elif isinstance(v, int):
                dbus_props[k] = dbus.Int64(v)
            elif isinstance(v, float):
                dbus_props[k] = dbus.Double(v)
            elif isinstance(v, str):
                dbus_props[k] = dbus.String(v)
            elif isinstance(v, dict):
                dbus_props[k] = dbus.Dictionary(v, signature="sv")
            elif isinstance(v, list):
                dbus_props[k] = dbus.Array(v, signature="s")
        
        def _emit():
            self.PropertiesChanged(self.INTF_PLAYER, dbus_props, [])
            return False

        GLib.idle_add(_emit)

    # =========================================================================
    # Custom org.bookd.Daemon Interface for CLI & Scripts
    # =========================================================================

    @dbus.service.method(INTF_BOOKD, in_signature="i", out_signature="b")
    def JumpChapter(self, chapter_num: int) -> bool:
        return self.engine.jump_chapter(chapter_num)

    @dbus.service.method(INTF_BOOKD, in_signature="d", out_signature="")
    def SetSpeed(self, speed: float):
        self.engine.set_speed(speed)

    @dbus.service.method(INTF_BOOKD, in_signature="", out_signature="d")
    def GetSpeed(self) -> float:
        return self.engine.mpv.speed

    @dbus.service.method(INTF_BOOKD, in_signature="ib", out_signature="")
    def SetSleepTimer(self, seconds: int, after_chapter: bool):
        self.engine.sleep_timer.set_timer(seconds, after_chapter)

    @dbus.service.method(INTF_BOOKD, in_signature="", out_signature="")
    def CancelSleepTimer(self):
        self.engine.sleep_timer.cancel()

    @dbus.service.method(INTF_BOOKD, in_signature="", out_signature="ib")
    def GetSleepTimer(self):
        status = self.engine.sleep_timer.get_status()
        return (status["remaining_seconds"] if status["active"] else 0, status["after_chapter"])

    @dbus.service.method(INTF_BOOKD, in_signature="s", out_signature="i")
    def AddBookmark(self, note: str) -> int:
        return self.engine.add_bookmark(note)

    @dbus.service.method(INTF_BOOKD, in_signature="", out_signature="s")
    def GetStatusJson(self) -> str:
        return json.dumps(self.engine.get_status_dict(), ensure_ascii=False)

    @dbus.service.method(INTF_BOOKD, in_signature="ss", out_signature="s")
    def GetCatalogJson(self, query: str, filter_type: str) -> str:
        items = self.engine.get_catalog(query, filter_type)
        return json.dumps(items, ensure_ascii=False)

    @dbus.service.method(INTF_BOOKD, in_signature="ii", out_signature="b")
    def SetRange(self, start_ch: int, end_ch: int) -> bool:
        return self.engine.set_range(start_ch, end_ch)

    @dbus.service.method(INTF_BOOKD, in_signature="i", out_signature="b")
    def ToggleChapter(self, chapter_num: int) -> bool:
        return self.engine.toggle_queue_item(chapter_num)

    @dbus.service.method(INTF_BOOKD, in_signature="s", out_signature="b")
    def SetPlaybackMode(self, mode: str) -> bool:
        return self.engine.set_playback_mode(mode)

    @dbus.service.method(INTF_BOOKD, in_signature="", out_signature="s")
    def GetPlaybackMode(self) -> str:
        return self.engine.playback_mode

    @dbus.service.method(INTF_BOOKD, in_signature="s", out_signature="b")
    def SetAudioDir(self, dir_path: str) -> bool:
        return self.engine.set_audio_dir(dir_path)

    @dbus.service.method(INTF_BOOKD, in_signature="", out_signature="s")
    def GetAudioDir(self) -> str:
        return str(self.engine.library.audio_dir.resolve())
