"""Opt-in, session-scoped Win gestures. Only fixed UI intents go to the shell."""

import ctypes
import fcntl
import os
from pathlib import Path
import signal
import socket
import stat
import struct
import sys
import time

from gi.repository import Gio, GLib, GLibUnix

sys.path.insert(0, str(Path(__file__).resolve().parent))
import desktop
import runtime

HOLD_MS = 400
WIN = (125, 126)  # KEY_LEFTMETA, KEY_RIGHTMETA
EVENT = struct.Struct("@llHHi")  # Linux input_event
FLAGS = os.O_RDONLY | os.O_NONBLOCK | os.O_CLOEXEC | os.O_NOFOLLOW
LOGIN = "org.freedesktop.login1"
MANAGER = "/org/freedesktop/login1"


class Gesture:
    """Retain only the active Win, its deadline and whether it owns the help sheet."""
    def __init__(self, send):
        self.send = send
        self.win = None
        self.timer = 0
        self.showing = False
        self.deadline = 0

    def cancel(self):
        if self.timer:
            GLib.source_remove(self.timer)
            self.timer = 0
        self.win = None
        if self.showing:
            self.showing = False
            self.send("hide")

    def hold(self):
        self.timer = 0
        if self.win is not None:
            self.showing = True
            self.send("help")
        return GLib.SOURCE_REMOVE

    def change(self, win, value):
        if win is None or (self.win is not None and win != self.win):
            # Any other key cancels the gesture. No key identity is retained.
            self.cancel()
        elif value == 1 and self.win is None:
            self.win = win
            self.deadline = time.monotonic() + HOLD_MS / 1000
            self.timer = GLib.timeout_add(HOLD_MS, self.hold, priority=GLib.PRIORITY_DEFAULT_IDLE)
        elif value == 0 and self.win == win:
            tap = not self.showing and time.monotonic() < self.deadline
            self.cancel()
            if tap:
                self.send("start")
        # evdev value 2 is auto-repeat, including during a hold.


def keyboards(seat):
    # glob() silently skips permission errors, which would hide the reason in Settings.
    for path in Path("/dev/input").iterdir():
        if not path.name.startswith("event"):
            continue
        info = path.lstat()
        if not stat.S_ISCHR(info.st_mode) or os.major(info.st_rdev) != 13:
            continue
        record = Path("/run/udev/data") / f"c13:{os.minor(info.st_rdev)}"
        if not record.is_file():
            continue
        entries = record.read_text(errors="replace").splitlines()
        owner = next((s[10:] for s in entries if s.startswith("E:ID_SEAT=")), "seat0")
        if owner == seat and "E:ID_INPUT_KEYBOARD=1" in entries:
            yield path


def alone(paths, side):
    # Check keys held BEFORE Win, without tracking them between events.
    # EVIOCGKEY(96) flushes queued key events on its own fd, so use a fresh
    # read-only description and leave the listener's release queue intact.
    for path in paths:
        fd = os.open(path, FLAGS)
        try:
            if int.from_bytes(fcntl.ioctl(fd, 0x80604518, bytes(96)), sys.byteorder) & ~(1 << side):
                return False
        finally:
            os.close(fd)
    return True


def session(bus):
    # Niri can put applications in systemd user scopes. Verify the session of
    # the actual compositor peer, not just an inherited session ID.
    with socket.socket(socket.AF_UNIX) as sock:
        sock.settimeout(1)
        sock.connect(os.environ["NIRI_SOCKET"])
        pid, uid, _ = struct.unpack("3i", sock.getsockopt(socket.SOL_SOCKET, socket.SO_PEERCRED, 12))
    if uid != os.getuid() or pid <= 1:
        raise ValueError("Session mismatch")
    path, = bus.call_sync(LOGIN, MANAGER, LOGIN + ".Manager", "GetSessionByPID",
                          GLib.Variant("(u)", (pid,)), None, Gio.DBusCallFlags.NO_AUTO_START,
                          1000, None).unpack()
    return Gio.DBusProxy.new_sync(bus, Gio.DBusProxyFlags.DO_NOT_AUTO_START, None,
                                  LOGIN, path, LOGIN + ".Session", None)


def active(properties):
    return (properties.get("Id") == os.environ.get("XDG_SESSION_ID") and bool(properties.get("Id"))
            and (properties.get("User") or [None])[0] == os.getuid()
            and properties.get("Type") == "wayland" and properties.get("Remote") is False
            and properties.get("Active") is True and properties.get("LockedHint") is False
            and bool((properties.get("Seat") or [None])[0]))


def opted_in():
    profile = runtime.profile_path()
    return (os.getuid() != 0 and os.getenv("KUON_PREVIEW") == "0"
            and os.getenv("XDG_SESSION_DESKTOP") == "kuon"
            and os.getenv("KUON_PROFILE") == str(profile) and desktop.win_mode(profile) == "gestures")


def notify(intent):
    print(intent, flush=True)


class Listener:
    def __init__(self, proxy):
        self.proxy = proxy
        self.files = {}
        self.locking = False
        self.gesture = Gesture(self.dispatch)
        self.refresh = 0

    def close(self):
        if self.refresh:
            GLib.source_remove(self.refresh)
            self.refresh = 0
        self.gesture.cancel()
        for fd, (_, watch) in self.files.items():
            GLib.source_remove(watch)
            os.close(fd)
        self.files.clear()

    def permitted(self):
        if self.locking or not self.proxy.get_name_owner() or not opted_in():
            return None
        try:
            props, = self.proxy.call_sync("org.freedesktop.DBus.Properties.GetAll",
                                          GLib.Variant("(s)", (LOGIN + ".Session",)),
                                          Gio.DBusCallFlags.NO_AUTO_START, 800, None).unpack()
            return props["Seat"][0] if active(props) else None
        except GLib.Error:
            return None

    def dispatch(self, intent):
        if intent == "hide" or self.permitted():
            notify(intent)
        else:
            self.close()
            notify("inactive")

    def read(self, fd, condition):
        try:
            if condition & (GLib.IO_ERR | GLib.IO_HUP | GLib.IO_NVAL):
                raise OSError
            raw = os.read(fd, EVENT.size)
            if len(raw) != EVENT.size:
                raise OSError
            _, _, kind, code, value = EVENT.unpack(raw)
            if kind == 0 and code == 3:  # SYN_DROPPED
                self.gesture.cancel()
            elif kind == 1:  # EV_KEY
                win = (fd, code) if code in WIN else None
                if win and value == 1 and not alone((p for p, _ in self.files.values()), code):
                    self.gesture.cancel()
                else:
                    self.gesture.change(win, value)
        except BlockingIOError:
            pass
        except OSError as error:
            self.close()
            notify("denied" if isinstance(error, PermissionError) else "missing")
        return fd in self.files

    def sync(self):
        self.close()
        seat = self.permitted()
        if not seat:
            notify("inactive")
            return False
        try:
            for path in keyboards(seat):
                fd = os.open(path, FLAGS)
                watch = GLibUnix.fd_add_full(GLib.PRIORITY_DEFAULT, fd,
                    GLib.IO_IN | GLib.IO_ERR | GLib.IO_HUP | GLib.IO_NVAL, self.read)
                self.files[fd] = (path, watch)
            notify("ready" if self.files else "missing")
        except OSError as error:
            self.close()
            notify("denied" if isinstance(error, PermissionError) else "missing")
        return False

    def changed(self, proxy, changes, invalid):
        props = changes.unpack()
        if "LockedHint" in props:
            self.locking = props["LockedHint"] is not False
        watched = {"Active", "LockedHint", "Seat", "Remote", "State"}
        if watched.intersection(invalid) or props.get("Active", True) is not True:
            self.close()
            notify("inactive")
        elif watched.intersection(props):
            self.sync()

    def lock_signal(self, proxy, sender, name, args):
        if name in ("Lock", "Unlock"):
            self.locking = name == "Lock"
            self.sync()

    def hotplug(self, monitor, file, other, event):
        if file.get_basename().startswith("event") and not self.refresh:
            self.refresh = GLib.timeout_add(180, self.reopen)

    def reopen(self):
        self.refresh = 0
        return self.sync()


def main():
    if not opted_in():
        return
    parent = os.getppid()
    # Independent of compositor cgroup handling. Close on a shell crash too.
    if parent <= 1 or ctypes.CDLL(None).prctl(1, signal.SIGTERM, 0, 0, 0) or os.getppid() != parent:
        return
    loop = GLib.MainLoop()
    bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
    proxy = session(bus)
    listener = Listener(proxy)
    proxy.connect("g-properties-changed", listener.changed)
    proxy.connect("g-signal", listener.lock_signal)
    proxy.connect("notify::g-name-owner", lambda *_: loop.quit())
    try:
        directory = Gio.File.new_for_path("/dev/input").monitor_directory(Gio.FileMonitorFlags.NONE, None)
        directory.connect("changed", listener.hotplug)
    except GLib.Error:
        pass  # Lack of directory access must not be reported as a session error.
    try:
        listener.sync()
        loop.run()
    finally:
        listener.close()


if __name__ == "__main__":
    try:
        main()
    except (GLib.Error, OSError, ValueError, KeyError):
        notify("session")
