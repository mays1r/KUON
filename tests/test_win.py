"""Synthetic input only. Tests never discover or open host input devices."""

import fcntl
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "kuon/lib"))
import desktop
import personal
import runtime
import win_key as win


class WinKey(unittest.TestCase):
    def setUp(self):
        home = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.profile = home / ".config/kuon/settings.json"
        self.profile.parent.mkdir(parents=True)
        self.enterContext(patch.dict(os.environ, HOME=str(home), KUON_PROFILE=str(self.profile),
                                     KUON_PREVIEW="0", XDG_SESSION_DESKTOP="kuon", XDG_SESSION_ID="c1"))
        self.enterContext(patch.object(win.os, "getuid", return_value=1001))
        self.state = dict(Id="c1", User=(1001, "/u"), Seat=("seat0", "/s"), Type="wayland",
                          Remote=False, Active=True, LockedHint=False)
        proxy = Mock()
        proxy.call_sync.return_value.unpack.return_value = (self.state,)
        self.listener = win.Listener(proxy)
        self.addCleanup(self.listener.close)
        self.messages = []
        self.enterContext(patch.object(win, "notify", self.messages.append))
        self.pipe = home / "test-events"
        os.mkfifo(self.pipe, 0o600)
        self.enumerate_devices = win.keyboards
        self.devices = self.enterContext(patch.object(win, "keyboards", return_value=[self.pipe]))
        self.alone = self.enterContext(patch.object(win, "alone", return_value=True))

    def enable(self):
        personal.save(self.profile, "winMode", "gestures")
        self.listener.sync()
        self.assertEqual(self.messages.pop(), "ready")
        fd, = self.listener.files
        self.assertEqual(fcntl.fcntl(fd, fcntl.F_GETFL) & os.O_ACCMODE, os.O_RDONLY)
        self.writer = os.open(self.pipe, os.O_WRONLY | os.O_NONBLOCK)
        self.addCleanup(os.close, self.writer)

    def events(self, *pairs):
        for code, value in pairs:
            os.write(self.writer, win.EVENT.pack(0, 0, 1, code, value))
        loop = win.GLib.MainContext.default()
        for _ in range(40):
            if not loop.iteration(False):
                return
        self.fail("event source failed to drain")

    def test_tap_repeat_and_chords(self):
        self.enable()
        for side in win.WIN:
            self.events((side, 1), (side, 0), (side, 1), (side, 0))
        self.assertEqual(self.messages, ["start"] * 4)
        self.messages.clear()
        for code in (57, 31, 48, 20, *range(2, 11), 15, 30, 126):  # Space, S/B/T, 1–9, Tab, A, Win
            self.events((125, 1), (code, 1), (code, 0), (125, 2), (125, 0))
            self.events((125, 1), (code, 1), (125, 0), (code, 0))
        self.alone.return_value = False  # another modifier was down before Win
        self.events((125, 1), (125, 0))
        self.assertEqual(self.messages, [])

    def test_hold_release_and_late_chord(self):
        self.enable()
        self.events((125, 1), (125, 2))
        loop = win.GLib.MainLoop()
        win.GLib.timeout_add(win.HOLD_MS + 80, loop.quit)
        loop.run()
        self.assertEqual(self.messages, ["help"])
        self.events((125, 2), (125, 0))
        self.assertEqual(self.messages, ["help", "hide"])
        self.events((126, 1))
        win.GLib.source_remove(self.listener.gesture.timer)
        self.listener.gesture.hold()
        self.events((57, 1), (126, 0), (57, 0))
        self.assertEqual(self.messages, ["help", "hide"] * 2)

    def test_lock_switch_and_disable(self):
        self.enable()
        self.events((125, 1))
        self.listener.lock_signal(None, None, "Lock", None)
        self.assertFalse(self.listener.files)
        self.assertFalse(self.listener.gesture.timer)
        self.state["LockedHint"] = True
        self.listener.lock_signal(None, None, "Unlock", None)
        self.assertFalse(self.listener.files)
        self.state["LockedHint"] = False
        self.listener.changed(None, win.GLib.Variant("a{sv}", {"LockedHint": win.GLib.Variant("b", False)}), [])
        self.events((125, 0), (125, 1))
        self.state["Active"] = False
        self.events((125, 0))  # the switch won the race with its change signal
        self.assertFalse(self.listener.files)
        self.state["Active"] = True
        self.listener.sync()
        self.events((125, 1))
        personal.save(self.profile, "winMode", "off")
        self.events((125, 0))
        self.assertFalse(self.listener.files)
        self.assertFalse(set(self.messages) & {"start", "help"})

    def test_session_mismatch_permission_and_missing_devices(self):
        personal.save(self.profile, "winMode", "gestures")
        for key, value in dict(Id="other", User=(42, "/u"), Type="x11", Seat=("", "/"),
                               Remote=True, Active=False, LockedHint=None).items():
            with patch.dict(self.state, {key: value}):
                self.listener.sync()
                self.assertEqual(self.messages.pop(), "inactive")
        self.devices.assert_not_called()
        self.devices.return_value = []
        self.listener.sync()
        self.assertEqual(self.messages.pop(), "missing")
        self.devices.return_value = [self.pipe]
        with patch.object(win.os, "open", side_effect=PermissionError) as opening:
            self.listener.sync()
            opening.assert_called_once_with(self.pipe, win.FLAGS)
        self.assertFalse(self.listener.files)
        self.assertEqual(self.messages, ["denied"])

    def test_directory_denial_is_not_a_missing_keyboard(self):
        personal.save(self.profile, "winMode", "gestures")
        # Simulate a parent that cannot be listed, without touching /dev/input.
        self.devices.side_effect = self.enumerate_devices
        with patch.object(win, "Path") as path:
            for error in (PermissionError, FileNotFoundError):
                path.return_value.iterdir.side_effect = error
                self.listener.sync()
        self.assertEqual(self.messages, ["denied", "missing"])
        self.assertFalse(self.listener.files)

    def test_consent_is_separate_and_preview_fails_closed(self):
        personal.atomic(self.profile, runtime.DEFAULTS)
        remap = dict(desktop.DEFAULTS, browserKey="S")
        personal.atomic(self.profile.with_name("desktop.json"), remap)
        personal.save(self.profile, "showDate", True)
        before = {p: p.read_bytes() for p in self.profile.parent.iterdir()}
        self.assertEqual(desktop.win_mode(self.profile), "native")
        self.assertFalse(win.opted_in())
        self.listener.sync()
        self.devices.assert_not_called()
        with patch.dict(os.environ, KUON_PREVIEW="1"):
            with self.assertRaises(ValueError):
                personal.save(self.profile, "winMode", "gestures")
        personal.save(self.profile, "winMode", "gestures")
        self.assertTrue(win.opted_in())
        for pair in (dict(KUON_PREVIEW="1"), dict(XDG_SESSION_DESKTOP="niri"), dict(KUON_PROFILE="/elsewhere")):
            with patch.dict(os.environ, pair):
                self.assertFalse(win.opted_in())
        path = self.profile.with_name("win.json")
        path.write_text('{"mode":"gestures","extra":true}')
        self.assertFalse(win.opted_in())
        path.unlink()
        path.symlink_to(self.profile)
        self.assertFalse(win.opted_in())
        self.assertEqual(desktop.read(self.profile), remap)
        self.assertTrue(all(p.read_bytes() == data for p, data in before.items()))
