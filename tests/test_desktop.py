"""Only KUON's validated preference vocabulary may reach the compositor."""

import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from test_install import runtime
import desktop
import devices
import gamma
import personal


class Desktop(unittest.TestCase):
    def test_private_config_and_conflicts(self):
        changes = dict(gaps=7, radius=8, ring=3, center="on-overflow", width=67, accent="iris",
                       browserKey="Y", mouseNatural=True, tap=False, padNatural=False,
                       layouts="us,de", rate=41, delay=410, workspaceBack=True, windowSpeed=125)
        options = dict(desktop.DEFAULTS, **changes)
        with tempfile.TemporaryDirectory() as work:
            state = dict(personal.EMPTY, mouse={"speed": 25, "adaptive": False})
            f = devices.configuration(runtime.ROOT, Path(work), runtime.controls("niri"),
                                      False, False, state, options)
            runtime.checked(["niri", "validate", "-c", f])
            text = "\n".join(p.read_text() for p in Path(work).glob("*.kdl"))
            for entry in ('gaps 7', 'Mod+Y repeat=false', 'Mod+Space', 'Mod+9', 'Alt+Tab',
                          'duration-ms 168', 'accel-speed 0.25', 'layout "us,de"',
                          'repeat-rate 41', 'repeat-delay 410', 'geometry-corner-radius 8',
                          'mouse { accel-speed 0.25; accel-profile "flat"; natural-scroll; }', 'active-color "#a982b8"', 'workspace-auto-back-and-forth'):
                self.assertIn(entry, text)
            self.assertNotIn('Mod+B repeat=false', text)
            overrides = f.read_text()
            self.assertIn("touchpad { dwt; }", overrides)
            self.assertNotIn("tap;", overrides)
            self.assertEqual(overrides.count("natural-scroll"), 1)
            self.assertIn('accel-profile "flat"; natural-scroll;', overrides)
        for reserved in ("A", "I", "N", "T", "Q", "L"):
            with self.assertRaises(desktop.Conflict):
                desktop.change(options, "browserKey", reserved)

    def test_s_preserves_existing_user_shortcuts(self):
        for role, original in desktop.BINDS.items():
            options = desktop.change(desktop.DEFAULTS, role + "Key", "S")
            keys = desktop.bindings(options).splitlines()
            bound = [line for line in keys if line.strip().startswith("Mod+S ")]
            self.assertEqual(len(bound), 1)
            self.assertTrue(bound[0].endswith("// " + role))
            self.assertTrue(any("Mod+I " in line and line.endswith("// settings") for line in keys))
            with tempfile.TemporaryDirectory() as work:
                config = devices.configuration(runtime.ROOT, Path(work), runtime.controls("niri"),
                                               False, True, personal.EMPTY, options)
                runtime.checked(["niri", "validate", "-c", config])
            restored = desktop.change(options, role + "Key", original)
            self.assertEqual(desktop.bindings(restored), desktop.bindings(desktop.DEFAULTS))
            self.assertTrue(any("Mod+S " in line and line.endswith("// settings")
                                for line in desktop.bindings(restored).splitlines()))

    def test_files_key_yields_to_each_existing_remap(self):
        self.assertIn('Mod+E repeat=false { spawn "kuonctl" "files"; }', desktop.bindings(desktop.DEFAULTS))
        for role in desktop.BINDS:
            other = next(r for r in desktop.BINDS if r != role)
            third = next(r for r in desktop.BINDS if r not in (role, other))
            options = dict(desktop.DEFAULTS, **{role + "Key": "E", other + "Key": "S", third + "Key": "V"})
            keys = desktop.bindings(options).splitlines()
            for key, action in (("E", role), ("S", other), ("V", third), ("I", "settings"), ("Shift+S", "shot")):
                matches = [line for line in keys if line.strip().startswith("Mod+" + key + " ")]
                self.assertEqual(len(matches), 1)
                self.assertTrue(matches[0].endswith("// " + action))
            with tempfile.TemporaryDirectory() as work:
                config = devices.configuration(runtime.ROOT, Path(work), runtime.controls("niri"),
                                               False, True, personal.EMPTY, options)
                runtime.checked(["niri", "validate", "-c", config])

    def test_interface_round_trip_and_rollback_compatibility(self):
        with tempfile.TemporaryDirectory() as folder:
            p = Path(folder) / "settings.json"
            p.write_text(json.dumps(runtime.DEFAULTS))
            old = p.with_name("desktop.json")
            old.write_text(json.dumps(dict(desktop.DEFAULTS, terminalKey="S")))
            previous = old.read_bytes()
            new = p.with_name("interface.json")
            self.assertEqual(desktop.interface(p), desktop.INTERFACE)
            self.assertFalse(new.exists())
            with patch.object(devices, "reload_config") as reload:
                for key in desktop.INTERFACE:
                    personal.save(p, key, 35 if key == "wallpaperDim" else True)
                self.assertEqual(old.read_bytes(), previous)
                self.assertEqual(desktop.read(p)["terminalKey"], "S")
                changed = personal.save(p, "labels", False)["desktop"]
                self.assertTrue(all(changed[k] for k in desktop.INTERFACE))
                self.assertEqual(changed["wallpaperDim"], 35)
                self.assertEqual(changed, desktop.presentation(p, desktop.read(p)))
                self.assertEqual(desktop.read(p).keys(), desktop.DEFAULTS.keys())
                reload.assert_not_called()
            new.write_text('{"showDate": "no"}')
            self.assertEqual(desktop.presentation(p, desktop.read(p))["showDate"], False)
            with self.assertRaises(ValueError):
                personal.save(p, "showDate", True)
            new.unlink()
            new.symlink_to(old)
            with self.assertRaises(ValueError):
                personal.save(p, "listStart", True)
            self.assertTrue(new.is_symlink())
            self.assertEqual(desktop.read(p)["terminalKey"], "S")

    def test_reject_bad_options_before_write(self):
        with tempfile.TemporaryDirectory() as folder:
            p = Path(folder) / "settings.json"
            p.write_text(json.dumps(dict(runtime.DEFAULTS, animations=False)))
            self.assertFalse(desktop.read(p)["windowMotion"])
            with patch.object(devices, "reload_config") as reload:
                for key, value in (("layouts", 'us"; spawn "demo'), ("gaps", True), ("rate", -5),
                                   ("windowSpeed", 0), ("terminalKey", "Space"), ("start", ""),
                                   ("startup", ["../app.desktop"]), ("startup", "sample.desktop"),
                                   ("tap", 1), ("browser", "not-installed-kuon-test.desktop"),
                                   ("wallpaperDim", -1), ("wallpaperDim", 66), ("listStart", 1),
                                   ("showDate", "yes"), ("accent", None), ("unknown", True)):
                    with self.assertRaises(ValueError, msg=key):
                        personal.save(p, key, value)
                reload.assert_not_called()
            self.assertEqual(list(p.parent.iterdir()), [p])

    def test_desktop_and_window_motion_migrate_independently(self):
        with tempfile.TemporaryDirectory() as folder:
            p = Path(folder) / "settings.json"
            p.write_text(json.dumps(dict(runtime.DEFAULTS, animations=False)))
            with patch.object(devices, "reload_config") as reload:
                personal.save(p, "animations", True)
                self.assertTrue(runtime.read_profile(p)["animations"])
                self.assertFalse(desktop.read(p)["windowMotion"])
                personal.save(p, "start", "expanded")
                self.assertEqual(desktop.read(p)["start"], "expanded")
                reload.assert_not_called()

    def test_native_ramps(self):
        import array
        for level in (1, 2, 3):
            raw = gamma.ramps(256, level)
            self.assertEqual(len(raw), 256 * 3 * 2)
            values = array.array("H", raw)
            self.assertEqual(values[255], 65535)
            self.assertGreater(values[255], values[511])
            self.assertGreater(values[511], values[767])
            for i in range(0, len(values), 256):
                channel = list(values[i:i+256])
                self.assertEqual(channel, sorted(channel))
