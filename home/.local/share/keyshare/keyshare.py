#!/usr/bin/env python3
"""keyshare: let a friend play one game window on this PC over a VPN.

The host picks a window. The friend opens  http://<host-vpn-ip>:8765  in a browser and asks
to join; the host allows it (desktop notification or the control page). The friend then
sees the window (H.264 + Opus over WebRTC, tuned for latency) and their keyboard is
typed into that window only.

  keyshare                    start the host (control page: http://127.0.0.1:8765/host)
  keyshare ctl input-toggle   pause / resume the friend's keys (also input-on, input-off)
  keyshare ctl kick           disconnect the friend
  keyshare ctl status         print the state as JSON
"""
import argparse
import asyncio
import json
import os
import secrets
import shutil
import socket
import subprocess
import sys
import threading
import time
import urllib.request
from pathlib import Path

import gi

gi.require_version("Gst", "1.0")
gi.require_version("GstWebRTC", "1.0")
gi.require_version("GstSdp", "1.0")
from gi.repository import Gio, GLib, Gst, GstSdp, GstWebRTC  # noqa: E402

HERE = Path(__file__).resolve().parent
RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")) / "keyshare"
PICK_FILE = RUNTIME / "pick"  # read by keyshare-picker (xdph custom picker)


_tasks = set()


def spawn(coro):
    """Start a background task and keep a reference: the GLib event loop does not, and an
    unreferenced task is garbage-collected mid-run."""
    task = asyncio.ensure_future(coro)
    _tasks.add(task)
    task.add_done_callback(_tasks.discard)
    return task


def owned_ref(obj):
    """webrtcbin's ice-agent property comes back to Python without its own reference, so
    dropping the wrapper would free the agent under webrtcbin (crash). Add the missing ref."""
    import ctypes
    get = ctypes.pythonapi.PyCapsule_GetPointer
    get.restype, get.argtypes = ctypes.c_void_p, [ctypes.py_object, ctypes.c_char_p]
    gobj = ctypes.CDLL("libgobject-2.0.so.0")
    gobj.g_object_ref.argtypes, gobj.g_object_ref.restype = [ctypes.c_void_p], ctypes.c_void_p
    if obj.__grefcount__ == 1:  # only the wrapper's (borrowed) ref
        gobj.g_object_ref(get(obj.__gpointer__, None))
    return obj


def log(*a):
    print(time.strftime("%H:%M:%S"), *a, flush=True)


# ----------------------------------------------------------------------------- keys
# Browser KeyboardEvent.code -> Linux evdev key code (layout independent: the friend's
# physical key arrives as the same physical key here).
def _keymap():
    m = {}
    letters = dict(A=30, B=48, C=46, D=32, E=18, F=33, G=34, H=35, I=23, J=36, K=37, L=38, M=50,
                   N=49, O=24, P=25, Q=16, R=19, S=31, T=20, U=22, V=47, W=17, X=45, Y=21, Z=44)
    for k, v in letters.items():
        m["Key" + k] = v
    for i, v in enumerate([11, 2, 3, 4, 5, 6, 7, 8, 9, 10]):
        m[f"Digit{i}"] = v
    for i, v in enumerate([59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 87, 88], start=1):
        m[f"F{i}"] = v
    m.update({
        "Escape": 1, "Minus": 12, "Equal": 13, "Backspace": 14, "Tab": 15, "BracketLeft": 26,
        "BracketRight": 27, "Enter": 28, "ControlLeft": 29, "Semicolon": 39, "Quote": 40,
        "Backquote": 41, "ShiftLeft": 42, "Backslash": 43, "Comma": 51, "Period": 52, "Slash": 53,
        "ShiftRight": 54, "NumpadMultiply": 55, "AltLeft": 56, "Space": 57, "CapsLock": 58,
        "NumLock": 69, "ScrollLock": 70, "Numpad7": 71, "Numpad8": 72, "Numpad9": 73,
        "NumpadSubtract": 74, "Numpad4": 75, "Numpad5": 76, "Numpad6": 77, "NumpadAdd": 78,
        "Numpad1": 79, "Numpad2": 80, "Numpad3": 81, "Numpad0": 82, "NumpadDecimal": 83,
        "IntlBackslash": 86, "NumpadEnter": 96, "ControlRight": 97, "NumpadDivide": 98,
        "AltRight": 100, "Home": 102, "ArrowUp": 103, "PageUp": 104, "ArrowLeft": 105,
        "ArrowRight": 106, "End": 107, "ArrowDown": 108, "PageDown": 109, "Insert": 110,
        "Delete": 111, "Pause": 119, "ContextMenu": 127,
        # Super / PrintScreen are left out on purpose: they drive the host's compositor.
    })
    return m


KEYMAP = _keymap()
MOD_OF = {29: "CTRL", 97: "CTRL", 42: "SHIFT", 54: "SHIFT", 56: "ALT", 100: "ALT"}


# ----------------------------------------------------------------------------- hyprland
class Hypr:
    def __init__(self):
        sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
        if not sig:
            sys.exit("keyshare needs Hyprland (HYPRLAND_INSTANCE_SIGNATURE is not set).")
        base = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "hypr" / sig
        self.sock = str(base / ".socket.sock")
        self.sock2 = str(base / ".socket2.sock")
        self.active = ""  # address of the focused window, "0x..."
        self.on_focus = []
        self.on_close = []

    def request(self, cmd):
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.connect(self.sock)
            s.sendall(cmd.encode())
            out = b""
            while chunk := s.recv(65536):
                out += chunk
        return out.decode(errors="replace")

    def clients(self):
        return json.loads(self.request("j/clients"))

    async def watch(self):
        """Follow focus and window close events (socket2)."""
        try:
            self.active = json.loads(self.request("j/activewindow") or "{}").get("address", "")
        except Exception:
            pass
        while True:
            try:
                reader, _ = await asyncio.open_unix_connection(self.sock2)
                while line := await reader.readline():
                    ev, _, data = line.decode(errors="replace").strip().partition(">>")
                    if ev == "activewindowv2":
                        self.active = "0x" + data if data else ""
                        for cb in self.on_focus:
                            cb(self.active)
                    elif ev == "closewindow":
                        for cb in self.on_close:
                            cb("0x" + data)
            except Exception as e:
                log("hyprland event socket:", e)
            await asyncio.sleep(1)


# ----------------------------------------------------------------------------- input
class Injector:
    """Types the friend's keys into the selected window.

    uinput:   a virtual keyboard. Works with every game, but only while the game window is
              focused (keys are dropped otherwise, so they never reach another app).
    hyprland: Hyprland's send_key_state dispatcher, sent straight to the window; it need
              not be focused and compositor keybinds never see the keys.
    """

    def __init__(self, mode, hypr):
        self.mode = mode
        self.hypr = hypr
        self.target = ""
        self.enabled = False
        self.held = set()
        self.lock = threading.Lock()
        self.dev = None
        if mode == "uinput":
            from evdev import UInput, ecodes
            self.ecodes = ecodes
            self.dev = UInput({ecodes.EV_KEY: sorted(set(KEYMAP.values()))}, name="keyshare-guest")
        hypr.on_focus.append(self._focus_changed)

    def _focus_changed(self, addr):
        if self.mode == "uinput" and addr != self.target:
            self.release_all()

    def _allowed(self):
        if not (self.enabled and self.target):
            return False
        return self.mode == "hyprland" or self.hypr.active == self.target

    def _mods(self):
        return " ".join(sorted({MOD_OF[c] for c in self.held if c in MOD_OF}))

    def _emit(self, code, down):
        if self.mode == "uinput":
            self.dev.write(self.ecodes.EV_KEY, code, 1 if down else 0)
            self.dev.syn()
        else:
            state = "down" if down else "up"
            # xkb keycode = evdev code + 8
            cmd = (f'dispatch hl.dsp.send_key_state({{mods="{self._mods()}", key="code:{code + 8}", '
                   f'state="{state}", window="address:{self.target}"}})')
            out = self.hypr.request(cmd)
            if out.strip() not in ("ok", ""):
                log("send_key_state:", out.strip())

    def key(self, code, down):
        with self.lock:
            if down:
                if code in self.held or not self._allowed():
                    return
                self.held.add(code)
                self._emit(code, True)
            elif code in self.held:  # releases always go out, so nothing sticks
                self.held.discard(code)
                self._emit(code, False)

    def release_all(self):
        with self.lock:
            for code in list(self.held):
                self.held.discard(code)
                try:
                    self._emit(code, False)
                except Exception as e:
                    log("release:", e)


# ----------------------------------------------------------------------------- portal
class Portal:
    """xdg-desktop-portal ScreenCast of one window, picked by keyshare-picker."""

    BUS = "org.freedesktop.portal.Desktop"
    PATH = "/org/freedesktop/portal/desktop"
    SC = "org.freedesktop.portal.ScreenCast"

    def __init__(self):
        self.bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        self.sender = self.bus.get_unique_name()[1:].replace(".", "_")
        self.session = None
        self.node = None
        self.size = None

    async def _request(self, method, sig, args_fn):
        token = "keyshare_" + secrets.token_hex(6)
        path = f"{self.PATH}/request/{self.sender}/{token}"
        fut = asyncio.get_running_loop().create_future()

        def on_response(_c, _s, _p, _i, _sig, params):
            code, results = params.unpack()
            if not fut.done():
                fut.set_result((code, results))

        sub = self.bus.signal_subscribe(self.BUS, "org.freedesktop.portal.Request", "Response",
                                        path, None, Gio.DBusSignalFlags.NONE, on_response)
        try:
            self.bus.call_sync(self.BUS, self.PATH, self.SC, method, GLib.Variant(sig, args_fn(token)),
                               None, Gio.DBusCallFlags.NONE, -1, None)
            code, results = await asyncio.wait_for(fut, 120)
        finally:
            self.bus.signal_unsubscribe(sub)
        if code != 0:
            raise RuntimeError(f"portal {method} was cancelled or failed (code {code})")
        return results

    async def start(self, address):
        await self.stop()
        RUNTIME.mkdir(parents=True, exist_ok=True)
        PICK_FILE.write_text(address)
        try:
            r = await self._request("CreateSession", "(a{sv})", lambda t: ({
                "handle_token": GLib.Variant("s", t),
                "session_handle_token": GLib.Variant("s", t + "s")},))
            self.session = r["session_handle"]
            await self._request("SelectSources", "(oa{sv})", lambda t: (self.session, {
                "handle_token": GLib.Variant("s", t),
                "types": GLib.Variant("u", 2),        # window
                "multiple": GLib.Variant("b", False),
                "cursor_mode": GLib.Variant("u", 2),  # embedded
            }))
            r = await self._request("Start", "(osa{sv})", lambda t: (self.session, "", {
                "handle_token": GLib.Variant("s", t)}))
        finally:
            PICK_FILE.unlink(missing_ok=True)
        node, props = r["streams"][0]
        self.node, self.size = node, props.get("size")
        log(f"capturing window {address} -> pipewire node {node} size {self.size}")

    def open_remote(self):
        """A fresh PipeWire connection fd (one per pipewiresrc)."""
        res, fds = self.bus.call_with_unix_fd_list_sync(
            self.BUS, self.PATH, self.SC, "OpenPipeWireRemote",
            GLib.Variant("(oa{sv})", (self.session, {})), GLib.VariantType("(h)"),
            Gio.DBusCallFlags.NONE, -1, None, None)
        return fds.get(res.unpack()[0])

    async def stop(self):
        if self.session:
            try:
                self.bus.call_sync(self.BUS, self.session, "org.freedesktop.portal.Session", "Close",
                                   None, None, Gio.DBusCallFlags.NONE, -1, None)
            except GLib.Error:
                pass
        self.session = self.node = self.size = None


# ----------------------------------------------------------------------------- media
ENCODERS = {
    # Measured here (2.5K window): nvenc ~6 ms/frame, x264 ~13 ms, va ~230 ms (the VA encoder
    # keeps a few frames queued and has no knob for it), so auto picks nvenc, then x264.
    # Intel QuickSync (zero-copy from the compositor's DMA-BUF, but high latency)
    "va": ("vah264lpenc", "vapostproc ! video/x-raw(memory:VAMemory),format=NV12{scale} ! "
           "vah264lpenc name=enc rate-control=cbr bitrate={kbps} key-int-max=0 b-frames=0 "
           "ref-frames=1 target-usage=7"),
    # NVIDIA NVENC (colour conversion on the GPU)
    "nvenc": ("nvh264enc", "videoconvertscale{scale_sw} ! cudaupload ! "
              "nvh264enc name=enc preset=p1 tune=ultra-low-latency rc-mode=cbr bitrate={kbps} "
              "gop-size=-1 bframes=0 zerolatency=true repeat-sequence-header=true"),
    "x264": ("x264enc", "videoconvertscale{scale_sw} ! video/x-raw,format=I420 ! "
             "x264enc name=enc tune=zerolatency speed-preset=ultrafast bitrate={kbps} "
             "key-int-max=0 sliced-threads=true"),
}


def pick_encoder(choice):
    order = [choice] if choice != "auto" else ["nvenc", "x264", "va"]
    for name in order:
        if Gst.ElementFactory.find(ENCODERS[name][0]):
            return name
    sys.exit(f"no H.264 encoder available (tried {order})")


def find_audio_target(mode, pid):
    """PipeWire target for audio: the game's own stream if found, else the default output."""
    if mode == "off":
        return None
    try:
        objs = json.loads(subprocess.run(["pw-dump"], capture_output=True, text=True, timeout=5).stdout)
    except Exception as e:
        log("pw-dump failed:", e)
        return None
    nodes = [((o.get("info") or {}).get("props") or {}) for o in objs if o.get("type") == "PipeWire:Interface:Node"]
    if mode == "game" and pid:
        family = {pid} | _descendants(pid)
        for p in nodes:
            if p.get("media.class") == "Stream/Output/Audio" and int(p.get("application.process.id") or 0) in family:
                log(f"audio: game stream '{p.get('node.name')}' (pid {p.get('application.process.id')})")
                return ("stream", str(p.get("object.serial")))
        log("audio: no audio stream from the game yet, sending desktop audio instead")
    sink = subprocess.run(["pactl", "get-default-sink"], capture_output=True, text=True).stdout.strip()
    return ("sink", sink) if sink else None


def _descendants(pid):
    kids, out = {}, set()
    for d in Path("/proc").iterdir():
        if d.name.isdigit():
            try:
                ppid = int((d / "stat").read_text().rsplit(")", 1)[1].split()[1])
                kids.setdefault(ppid, []).append(int(d.name))
            except Exception:
                pass
    stack = [pid]
    while stack:
        for c in kids.get(stack.pop(), []):
            if c not in out:
                out.add(c)
                stack.append(c)
    return out


class Session:
    """One friend: a GStreamer pipeline with webrtcbin, plus signalling over their websocket."""

    def __init__(self, app, guest):
        self.app, self.guest = app, guest
        self.loop = asyncio.get_running_loop()
        self.pipe = None
        self.webrtc = None
        self.enc = None
        self.channel = None

    def _send(self, msg):
        self.loop.call_soon_threadsafe(lambda: spawn(self.guest.send(msg)))

    def start(self):
        a = self.app.args
        scale = scale_sw = ""
        if a.height:
            scale = f",height={a.height},pixel-aspect-ratio=1/1"
            scale_sw = f" ! video/x-raw,height={a.height},pixel-aspect-ratio=1/1"
        enc = ENCODERS[self.app.encoder][1].format(kbps=a.bitrate, scale=scale, scale_sw=scale_sw)
        fd = self.app.portal.open_remote()
        video = (f"pipewiresrc fd={fd} path={self.app.portal.node} do-timestamp=true keepalive-time=500 "
                 f"! videorate drop-only=true max-rate={a.fps} "
                 f"! queue leaky=downstream max-size-buffers=1 max-size-time=0 max-size-bytes=0 "
                 f"! {enc} ! video/x-h264,profile=constrained-baseline,stream-format=byte-stream "
                 f"! h264parse config-interval=-1 ! rtph264pay config-interval=-1 aggregate-mode=zero-latency "
                 f"mtu=1200 pt=96 ! application/x-rtp,media=video,encoding-name=H264,payload=96 ! w. ")
        audio = ""
        target = find_audio_target(a.audio, self.app.target.get("pid"))
        if target:
            kind, name = target
            props = ' stream-properties="props,stream.capture.sink=true"' if kind == "sink" else ""
            audio = (f'pipewiresrc target-object="{name}"{props} do-timestamp=true '
                     f"! audio/x-raw ! audioconvert ! audioresample ! audio/x-raw,rate=48000,channels=2 "
                     f"! queue leaky=downstream max-size-time=60000000 max-size-buffers=0 max-size-bytes=0 "
                     f"! opusenc bitrate=128000 frame-size=10 audio-type=restricted-lowdelay "
                     f"! rtpopuspay pt=97 ! application/x-rtp,media=audio,encoding-name=OPUS,payload=97 ! w. ")
        desc = f"webrtcbin name=w bundle-policy=max-bundle latency=0 {video}{audio}"
        log("pipeline:", desc)
        self.pipe = Gst.parse_launch(desc)
        self.webrtc = self.pipe.get_by_name("w")
        self.enc = self.pipe.get_by_name("enc")
        ice = self.webrtc.get_property("ice-agent")
        if ice:
            owned_ref(ice)
        lo, hi = a.udp_ports
        for prop, val in (("min-rtp-port", lo), ("max-rtp-port", hi)):
            if ice and ice.find_property(prop):
                ice.set_property(prop, val)
        self.webrtc.connect("on-negotiation-needed", self._on_negotiation_needed)
        self.webrtc.connect("on-ice-candidate", self._on_ice_candidate)
        bus = self.pipe.get_bus()
        bus.add_signal_watch()
        bus.connect("message", self._on_bus)
        # set up media directions and the key channel before PLAYING, so the first offer has them
        self.pipe.set_state(Gst.State.READY)
        for i in range(8):
            t = self.webrtc.emit("get-transceiver", i)
            if not t:
                break
            t.set_property("direction", GstWebRTC.WebRTCRTPTransceiverDirection.SENDONLY)
        opts = Gst.Structure.new_from_string("opts,ordered=true")
        self.channel = self.webrtc.emit("create-data-channel", "keys", opts)
        if self.channel:
            self.channel.connect("on-message-string", self._on_key_message)
            self.channel.connect("on-close", lambda *_: self.app.injector.release_all())
        else:
            log("could not create the key channel")
        self.pipe.set_state(Gst.State.PLAYING)

    def _on_bus(self, _bus, msg):
        if msg.type == Gst.MessageType.ERROR:
            err, dbg = msg.parse_error()
            log("pipeline error:", err.message, dbg)
            spawn(self.app.end_session(self.guest, f"stream error: {err.message}"))
        elif msg.type == Gst.MessageType.WARNING:
            w, _ = msg.parse_warning()
            log("pipeline warning:", w.message)

    def _on_negotiation_needed(self, element):
        promise = Gst.Promise.new_with_change_func(self._on_offer_created, element, None)
        element.emit("create-offer", None, promise)

    def _on_offer_created(self, promise, element, _):
        promise.wait()
        # keep the reply alive while using the offer: a temporary reply is freed at once and
        # the offer inside it with it (crashed in set-local-description)
        reply = promise.get_reply()
        offer = reply.get_value("offer")
        element.emit("set-local-description", offer, Gst.Promise.new())
        self._send({"type": "offer", "sdp": offer.sdp.as_text()})

    def _on_ice_candidate(self, _el, mline, candidate):
        self._send({"type": "ice", "candidate": candidate, "sdpMLineIndex": mline})

    def _on_key_message(self, _ch, text):
        # "d KeyW" / "u KeyW" -- runs on the SCTP thread, straight into the injector
        kind, _, code = text.partition(" ")
        if kind == "r":
            self.app.injector.release_all()
            return
        evcode = KEYMAP.get(code)
        if evcode is not None:
            try:
                self.app.injector.key(evcode, kind == "d")
            except Exception as e:
                log("key injection failed:", e)

    def on_answer(self, sdp):
        res, msg = GstSdp.SDPMessage.new_from_text(sdp)
        answer = GstWebRTC.WebRTCSessionDescription.new(GstWebRTC.WebRTCSDPType.ANSWER, msg)
        self.webrtc.emit("set-remote-description", answer, Gst.Promise.new())

    def on_ice(self, mline, cand):
        if cand:
            self.webrtc.emit("add-ice-candidate", mline, cand)

    def set_bitrate(self, kbps):
        if self.enc:
            self.enc.set_property("bitrate", kbps)

    def stop(self):
        if self.pipe:
            self.pipe.set_state(Gst.State.NULL)
            self.pipe.get_bus().remove_signal_watch()
            self.pipe = None


# ----------------------------------------------------------------------------- app
class Guest:
    def __init__(self, ws, name, ip):
        self.id = secrets.token_hex(4)
        self.ws, self.name, self.ip = ws, name, ip
        self.state = "pending"  # pending | playing
        self.stats = {}
        self.notify_proc = None

    async def send(self, msg):
        if not self.ws.closed:
            await self.ws.send_json(msg)

    def info(self):
        return {"id": self.id, "name": self.name, "ip": self.ip, "state": self.state, "stats": self.stats}


class App:
    def __init__(self, args):
        self.args = args
        self.hypr = Hypr()
        self.portal = Portal()
        self.injector = Injector(args.inject, self.hypr)
        self.encoder = pick_encoder(args.encoder)
        self.target = {}
        self.guests = {}       # id -> Guest
        self.session = None    # (Guest, Session) currently playing
        self.error = ""
        self.hypr.on_close.append(self._window_closed)

    # -- state
    def state(self):
        playing = self.session[0].info() if self.session else None
        return {
            "target": self.target, "capturing": bool(self.portal.node), "encoder": self.encoder,
            "inject": self.args.inject, "input": self.injector.enabled,
            "focused": self.hypr.active == self.target.get("address"),
            "bitrate": self.args.bitrate, "fps": self.args.fps, "audio": self.args.audio,
            "guests": [g.info() for g in self.guests.values() if g.state == "pending"],
            "playing": playing, "error": self.error, "urls": guest_urls(self.args.port),
        }

    def windows(self):
        return [{"address": c["address"], "class": c["class"], "title": c["title"], "pid": c["pid"]}
                for c in self.hypr.clients() if c.get("mapped", True) and c["class"] != "keyshare"]

    async def select(self, address):
        win = next((w for w in self.windows() if w["address"] == address), None)
        if not win:
            raise ValueError("window not found")
        if self.session:
            await self.end_session(self.session[0], "the host switched windows")
        self.error = ""
        self.target = win
        self.injector.release_all()
        self.injector.target = address
        try:
            await self.portal.start(address)
        except Exception as e:
            self.target, self.injector.target = {}, ""
            self.error = f"capture failed: {e}"
            raise

    def _window_closed(self, address):
        if address == self.target.get("address"):
            log("the shared window was closed")
            spawn(self.stop_capture("the game window was closed"))

    async def stop_capture(self, reason="the host stopped sharing"):
        if self.session:
            await self.end_session(self.session[0], reason)
        await self.portal.stop()
        self.target, self.injector.target = {}, ""

    # -- guests
    async def guest_joined(self, guest):
        self.guests[guest.id] = guest
        log(f"join request from {guest.name} ({guest.ip})")
        spawn(self._notify(guest))

    async def _notify(self, guest):
        if not shutil.which("notify-send"):
            return
        try:
            guest.notify_proc = await asyncio.create_subprocess_exec(
                "notify-send", "-a", "keyshare", "-u", "critical", "-i", "input-keyboard", "-w",
                "-A", "allow=Allow", "-A", "deny=Deny",
                f"{guest.name} wants to play",
                f"from {guest.ip}: they will see '{self.target.get('title', 'nothing selected yet')}' "
                "and type into it", stdout=asyncio.subprocess.PIPE)
            out, _ = await guest.notify_proc.communicate()
        except Exception:
            return
        answer = out.decode().strip()
        if guest.state == "pending" and guest.id in self.guests:
            if answer == "allow":
                await self.approve(guest.id)
            elif answer == "deny":
                await self.deny(guest.id)

    async def approve(self, gid):
        guest = self.guests.get(gid)
        if not guest or guest.state != "pending":
            raise ValueError("no such request")
        if not self.portal.node:
            raise ValueError("select a window first")
        if self.session:
            await self.end_session(self.session[0], "the host let someone else in")
        self._dismiss(guest)
        guest.state = "playing"
        sess = Session(self, guest)
        self.session = (guest, sess)
        self.injector.enabled = True
        await guest.send({"type": "approved", "title": self.target.get("title", "")})
        sess.start()
        log(f"{guest.name} is playing")

    async def deny(self, gid):
        guest = self.guests.pop(gid, None)
        if guest:
            self._dismiss(guest)
            await guest.send({"type": "denied"})
            await guest.ws.close()

    def _dismiss(self, guest):
        if guest.notify_proc and guest.notify_proc.returncode is None:
            guest.notify_proc.kill()

    async def end_session(self, guest, reason):
        if self.session and self.session[0] is guest:
            self.injector.enabled = False
            self.injector.release_all()
            self.session[1].stop()
            self.session = None
            log(f"{guest.name} left: {reason}")
        self.guests.pop(guest.id, None)
        self._dismiss(guest)
        try:
            await guest.send({"type": "ended", "reason": reason})
            await guest.ws.close()
        except Exception:
            pass

    def set_input(self, how):
        on = {"on": True, "off": False}.get(how, not self.injector.enabled)
        self.injector.enabled = on and bool(self.session)
        if not self.injector.enabled:
            self.injector.release_all()
        if self.session:
            spawn(self.session[0].send({"type": "input", "enabled": self.injector.enabled}))
        if shutil.which("notify-send"):
            subprocess.Popen(["notify-send", "-a", "keyshare", "-t", "1500", "-h", "string:x-canonical-private-synchronous:keyshare",
                              "Friend's keys " + ("ON" if self.injector.enabled else "paused")])
        return self.injector.enabled

    def set_bitrate(self, kbps):
        self.args.bitrate = max(500, min(100000, int(kbps)))
        if self.session:
            self.session[1].set_bitrate(self.args.bitrate)


def guest_urls(port):
    """Addresses the friend can use: VPN-looking interfaces first."""
    out = []
    try:
        data = json.loads(subprocess.run(["ip", "-j", "-4", "addr"], capture_output=True, text=True).stdout)
    except Exception:
        return out
    for iface in data:
        name = iface.get("ifname", "")
        if name == "lo" or name.startswith(("docker", "br-", "veth", "virbr")):
            continue
        for a in iface.get("addr_info", []):
            vpn = name.startswith(("tailscale", "zt", "wg", "tun", "ham", "nb", "radmin")) or a["local"].startswith("100.")
            out.append({"iface": name, "url": f"http://{a['local']}:{port}/", "vpn": vpn})
    return sorted(out, key=lambda u: not u["vpn"])


# ----------------------------------------------------------------------------- web
def make_web(app):
    from aiohttp import WSMsgType, web

    def local_only(request):
        peer = request.remote or ""
        if peer not in ("127.0.0.1", "::1"):
            raise web.HTTPForbidden(text="the control page is only available on the host")

    async def guest_page(_r):
        return web.FileResponse(HERE / "guest.html")

    async def host_page(r):
        local_only(r)
        return web.FileResponse(HERE / "host.html")

    async def api(r):
        local_only(r)
        action = r.match_info["action"]
        body = await r.json() if r.can_read_body else {}
        try:
            if action == "state":
                pass
            elif action == "windows":
                return web.json_response(app.windows())
            elif action == "select":
                await app.select(body["address"])
            elif action == "stop":
                await app.stop_capture()
            elif action == "approve":
                await app.approve(body["id"])
            elif action == "deny":
                await app.deny(body["id"])
            elif action == "kick":
                if app.session:
                    await app.end_session(app.session[0], "the host ended the session")
            elif action == "input":
                app.set_input(body.get("how", "toggle"))
            elif action == "bitrate":
                app.set_bitrate(body["kbps"])
            else:
                raise web.HTTPNotFound()
        except (ValueError, KeyError, RuntimeError) as e:
            return web.json_response({"error": str(e)}, status=400)
        return web.json_response(app.state())

    async def ws_handler(r):
        ws = web.WebSocketResponse(heartbeat=10)
        await ws.prepare(r)
        guest = None
        try:
            async for msg in ws:
                if msg.type != WSMsgType.TEXT:
                    continue
                m = json.loads(msg.data)
                t = m.get("type")
                if t == "hello" and guest is None:
                    name = str(m.get("name") or "friend")[:32]
                    guest = Guest(ws, name, r.remote)
                    await guest.send({"type": "waiting", "title": app.target.get("title", "")})
                    await app.guest_joined(guest)
                elif guest and app.session and app.session[0] is guest:
                    sess = app.session[1]
                    if t == "answer":
                        sess.on_answer(m["sdp"])
                    elif t == "ice":
                        sess.on_ice(m.get("sdpMLineIndex", 0), m.get("candidate"))
                    elif t == "stats":
                        guest.stats = m.get("stats", {})
        finally:
            if guest:
                await app.end_session(guest, "disconnected")
        return ws

    web_app = web.Application()
    web_app.router.add_get("/", guest_page)
    web_app.router.add_get("/host", host_page)
    web_app.router.add_route("*", "/api/{action}", api)
    web_app.router.add_get("/ws", ws_handler)
    return web_app


async def serve(args):
    from aiohttp import web
    app = App(args)
    spawn(app.hypr.watch())
    runner = web.AppRunner(make_web(app), access_log=None)
    await runner.setup()
    await web.TCPSite(runner, args.bind, args.port).start()
    log(f"encoder {app.encoder}, input via {args.inject}, audio {args.audio}")
    log(f"control page: http://127.0.0.1:{args.port}/host")
    for u in guest_urls(args.port):
        log(f"friend opens: {u['url']}  ({u['iface']}{', VPN' if u['vpn'] else ''})")
    if not args.no_open and shutil.which("xdg-open"):
        subprocess.Popen(["xdg-open", f"http://127.0.0.1:{args.port}/host"],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    stop = asyncio.Event()
    loop = asyncio.get_running_loop()
    import signal
    for s in (signal.SIGINT, signal.SIGTERM):
        loop.add_signal_handler(s, stop.set)
    await stop.wait()
    log("shutting down")
    if app.session:
        await app.end_session(app.session[0], "the host closed keyshare")
    await app.portal.stop()
    await runner.cleanup()


def ctl(args):
    action, how = args.action, None
    if action.startswith("input-"):
        action, how = "input", action.split("-", 1)[1]
    body = json.dumps({"how": how} if how else {}).encode()
    req = urllib.request.Request(f"http://127.0.0.1:{args.port}/api/{action}", data=body,
                                 headers={"Content-Type": "application/json"}, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=5) as r:
            print(r.read().decode() if action == "state" else "ok")
    except Exception as e:
        sys.exit(f"keyshare is not running ({e})")


def main():
    p = argparse.ArgumentParser(prog="keyshare", description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--port", type=int, default=8765, help="web port (default 8765)")
    sub = p.add_subparsers(dest="cmd")
    c = sub.add_parser("ctl", help="control a running keyshare")
    c.add_argument("action", choices=["input-toggle", "input-on", "input-off", "kick", "stop", "status"])
    p.add_argument("--bind", default="0.0.0.0", help="address to listen on, e.g. your VPN IP")
    p.add_argument("--encoder", default="auto", choices=["auto", "va", "nvenc", "x264"])
    p.add_argument("--bitrate", type=int, default=15000, help="video kbit/s (default 15000)")
    p.add_argument("--fps", type=int, default=60, help="frame rate cap (default 60)")
    p.add_argument("--height", type=int, default=0, help="scale video to this height, e.g. 720")
    p.add_argument("--audio", default="game", choices=["game", "desktop", "off"],
                   help="game = only the game's sound (falls back to desktop)")
    p.add_argument("--inject", default="hyprland", choices=["uinput", "hyprland"],
                   help="hyprland (default) = sent straight to the window, focus not needed, compositor binds never fire; "
                        "uinput = virtual keyboard, for games that ignore it; the window must be focused")
    p.add_argument("--udp-ports", default="8766-8786", help="WebRTC UDP port range (firewall)")
    p.add_argument("--no-open", action="store_true", help="don't open the control page")
    args = p.parse_args()
    if args.cmd == "ctl":
        args.action = "state" if args.action == "status" else args.action
        return ctl(args)
    lo, hi = args.udp_ports.split("-")
    args.udp_ports = (int(lo), int(hi))
    Gst.init(None)
    # asyncio on top of the GLib main loop, so GStreamer / D-Bus callbacks and aiohttp share it
    import warnings
    from gi.events import GLibEventLoopPolicy
    warnings.filterwarnings("ignore", category=DeprecationWarning)
    policy = GLibEventLoopPolicy()
    asyncio.set_event_loop_policy(policy)
    policy.get_event_loop().run_until_complete(serve(args))


if __name__ == "__main__":
    main()
