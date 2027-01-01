import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

BASE = Path(__file__).resolve().parents[1] / "kuon"
sys.path.insert(0, str(BASE / "lib"))
import machine
import runtime
import session


class DesktopEntries(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.tmp = Path(tmp.name)
        self.env = dict(os.environ, XDG_DATA_HOME=str(self.tmp / "user"),
                        XDG_DATA_DIRS=str(self.tmp / "distro"), XDG_CURRENT_DESKTOP="niri:KUON")
        self.env.pop("DBUS_SESSION_BUS_ADDRESS", None)

    def entry(self, name, extras="", command="/usr/bin/true", folder="user"):
        path = self.tmp / folder / "applications" / (name + ".desktop")
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text("[Desktop Entry]\nType=Application\nName=Editor\nName[ru]=Редактор\n"
                        f"Exec={command}\n" + extras + "\n")

    def invoke(self, *args):
        return subprocess.run(["/usr/bin/python3", "-IB", BASE / "lib/apps.py", *args],
                              env=self.env, capture_output=True, text=True, timeout=6)

    def test_visibility_priority_locales_and_availability(self):
        self.entry("show", "OnlyShowIn=niri;")
        self.entry("mask", folder="distro")
        self.entry("mask", "Hidden=true")
        self.entry("nodisplay", "NoDisplay=true")
        self.entry("missing", command="/does/not/exist")
        self.entry("try", "TryExec=kuon-does-not-exist")
        self.entry("foreign", "OnlyShowIn=KDE;")
        self.entry("not-here", "NotShowIn=niri;")
        result = self.invoke("list")
        self.assertEqual(result.returncode, 0, result.stderr)
        apps = json.loads(result.stdout)
        self.assertEqual([a["id"] for a in apps], ["show.desktop"])
        self.assertEqual((apps[0]["ru"], apps[0]["en"]), ("Редактор", "Editor"))
        self.assertEqual(self.invoke("run", "show.desktop").returncode, 0)
        for invalid in ("../show.desktop", "missing.desktop", "mask.desktop", "not-here.desktop"):
            self.assertNotEqual(self.invoke("run", invalid).returncode, 0)


class Config(unittest.TestCase):
    def test_graphics_diagnostics_are_read_only(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for index, vendor in enumerate(("0x8086", "0x1002", "0x10de")):
                device = root / f"card{index}/device"
                device.mkdir(parents=True)
                (device / "vendor").write_text(vendor)
            (root / "card0-eDP-1").mkdir()
            (root / "renderD128").touch()
            before = dict(os.environ)
            self.assertEqual(runtime.graphics_report(root, root),
                             "DRM card0 Intel, card1 AMD, card2 NVIDIA, accessible render nodes renderD128")
            self.assertEqual(dict(os.environ), before)

    def test_bindings_are_unique_and_localized(self):
        kdl = (BASE / "niri/bindings.kdl").read_text()
        kdl += "\n" + (BASE / "niri/release.kdl").read_text()
        rows = re.findall(r"^[ \t]+(\S+)\s+.*\}\s+// (\w+)$", kdl, re.M)
        self.assertEqual(len(rows), sum(bool(re.match(r"^\s*\S+.*\}\s*(//.*)?$", line))
                                        for line in kdl.splitlines() if line.strip() != "}"))
        for mod in ("Super", "Alt"):
            combos = [tuple(sorted(key.replace("Mod+", mod + "+").split("+"))) for key, _ in rows]
            self.assertEqual(len(set(combos)), len(rows))
        labels = (BASE / "shell/settings/Bindings.js").read_text()
        self.assertEqual(set(group for key, group in rows),
                         set(re.findall(r"^    (\w+): \[", labels, re.M)))
        mapping = dict(rows)
        for key, expected in (("Mod+B", "browser"), ("Mod+F1", "keys"), ("Mod+A", "start"), ("Mod+I", "settings"),
                              ("Mod+S", "settings"), ("Mod+T", "terminal"), ("Mod+E", "files"), ("Mod+V", "clipboard"),
                              ("Print", "shot"), ("Mod+Shift+S", "shot"), ("Ctrl+Print", "screen"),
                              ("Mod+F", "fullscreen"), ("Mod+Shift+Space", "floating"),
                              ("Mod+Ctrl+Space", "language"), ("Mod+Space", "search"), ("Mod+Return", "terminal"),
                              ("Super", "start"), ("Super+Tab", "overview"),
                              ("Alt+Tab", "nextwindow"), ("Alt+Shift+Tab", "prevwindow"),
                              ("Alt+Shift", "language"), ("Mod+Backslash", "half")):
            self.assertEqual(mapping[key], expected)
        for index in range(1, 10):
            self.assertEqual(mapping[f"Mod+{index}"], "workspace")
            self.assertEqual(mapping[f"Mod+Ctrl+{index}"], "send")
        self.assertIn('Super { release { spawn "kuonctl" "win"; }; }', kdl)
        self.assertIn('Alt+Shift { release { switch-layout "next"; }; }', kdl)
        self.assertFalse(any(key.endswith(("Super_L", "Super_R")) for key in mapping))

    def test_parser_capability_not_version_selects_the_config(self):
        with patch.object(runtime.subprocess, "run") as run:
            run.return_value.returncode = 0
            self.assertEqual(runtime.controls("/exact/niri"), "release")
            self.assertEqual(run.call_args.args[0], ["/exact/niri", "validate", "--config",
                                                    BASE / "niri/release.kdl"])
            run.return_value.returncode = 1
            with patch.object(runtime.ctypes, "CDLL", return_value=object()):
                self.assertEqual(runtime.controls("/exact/niri"), "base")
            with patch.object(runtime.ctypes, "CDLL") as lib:
                lib.return_value.xkb_keymap_new_from_names2 = object()
                self.assertEqual(runtime.controls("/exact/niri"), "xkb")
        for mode in ("xkb", "release"):
            for config in runtime.CONFIGS:
                self.assertEqual(runtime.config_path(BASE, config, mode).read_text().splitlines(),
                                 [f'include "{config}.kdl"', f'include "{mode}.kdl"'])

    def test_invalid_kdl_blocks_install_preflight(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / "niri").mkdir()
            (root / "niri/config.kdl").write_text("foo { invalid")
            with self.assertRaisesRegex(ValueError, "check failed"):
                runtime.dependencies(root)

    def test_wrong_runtime_version_rejected(self):
        with patch.object(runtime, "checked", return_value="niri 22.02"):
            with self.assertRaisesRegex(ValueError, "needs 26.4"):
                runtime.dependencies()

    def test_unrelated_qs_alias_rejected(self):
        with patch.object(runtime, "checked", side_effect=["", "niri 26.04", "something 90.0"]):
            with self.assertRaisesRegex(ValueError, "QS needs"):
                runtime.dependencies()

    def test_preview_environment_is_private(self):
        with tempfile.TemporaryDirectory() as tmp:
            parent = Path(tmp)
            work = parent / "preview"
            work.mkdir()
            env = {"XDG_RUNTIME_DIR": tmp, "WAYLAND_DISPLAY": "wayland-0",
                   "NIRI_SOCKET": "outside", "QS_CONFIG_PATH": "outside",
                   "DBUS_SESSION_BUS_ADDRESS": "outside", "PIPEWIRE_REMOTE": "outside",
                   "PIPEWIRE_RUNTIME_DIR": "outside", "PULSE_RUNTIME_PATH": "outside"}
            with patch.dict(os.environ, env), patch.object(session, "run_nested", return_value=0) as call:
                session.launch(True, work)
            cmd = call.call_args.args[0]
            self.assertEqual(Path(cmd[0]).name, "dbus-run-session")
            self.assertNotIn("--session", cmd)
            nested = call.call_args.args[1]
            for key in ("NIRI_SOCKET", "QS_CONFIG_PATH", "DBUS_SESSION_BUS_ADDRESS", "PIPEWIRE_REMOTE",
                        "PIPEWIRE_RUNTIME_DIR", "PULSE_RUNTIME_PATH"):
                self.assertNotIn(key, nested)
            self.assertEqual(nested["WAYLAND_DISPLAY"], str(parent / "wayland-0"))
            self.assertEqual(nested["XDG_RUNTIME_DIR"], str(work))
            mode = runtime.controls(nested["KUON_NIRI"])
            self.assertEqual(Path(nested["NIRI_CONFIG"]), runtime.config_path(BASE, "preview", mode))
            self.assertEqual(nested["KUON_CONTROLS"], mode)
            self.assertEqual(nested["KUON_OFFER_WIN"], "0")
            if mode == "xkb":
                self.assertEqual(nested["XKB_CONFIG_EXTRA_PATH"], str(BASE / "niri/xkb"))
            self.assertTrue(Path(nested["KUON_PROFILE"]).is_relative_to(work))

    def test_login_passes_explicit_config_no_global_changes(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            path = home / ".config/kuon/settings.json"
            path.parent.mkdir(parents=True)
            path.write_text(json.dumps(dict(runtime.DEFAULTS, animations=False)))
            with patch.dict(os.environ, {"HOME": tmp}), patch.object(session.os, "execve") as start:
                session.launch(False)
            executable, cmd, env = start.call_args.args
            config = runtime.config_path(BASE, "reduced", runtime.controls(executable))
            self.assertEqual(cmd, [executable, "--config", str(config), "--session"])
            self.assertEqual(env["KUON_PROFILE"], str(path))
            self.assertEqual(env["NIRI_CONFIG"], cmd[2])
            self.assertFalse((home / ".config/niri").exists())

    def test_no_power_or_physical_backlight_in_preview(self):
        with patch.dict(os.environ, {"KUON_PREVIEW": "1"}):
            self.assertEqual(machine.can_power(), [])
            self.assertIsNone(machine.backlight())
            with self.assertRaises(ValueError):
                machine.adjust(40)

    def test_safe_brightness_bounds(self):
        with patch.object(machine, "backlight", return_value={"device":"panel", "value":22}), \
             patch.object(machine.subprocess, "run") as run:
            for invalid in (0, -1, 101):
                with self.assertRaises(ValueError):
                    machine.adjust(invalid)
            run.assert_not_called()
            machine.adjust(22)
            self.assertEqual(run.call_args.args[0][-2:], ["set", "22%"])
