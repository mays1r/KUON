"""Plugin profiles never supply component paths, commands or control data."""

import json
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "kuon/lib"))
import backups
import desktop
import personal
import plugins
import runtime
import session


class PluginProfiles(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.enterContext(patch.dict(os.environ, HOME=str(self.home), KUON_PREVIEW="0",
                                     KUON_CONTROLS="base", XDG_RUNTIME_DIR=str(self.home)))
        os.environ.pop("NIRI_SOCKET", None)
        os.environ.pop("KUON_WORK", None)
        self.path = runtime.profile_path()
        os.environ["KUON_PROFILE"] = str(self.path)
        session.initialize(self.path)
        self.file = self.path.with_name("extensions.json")

    def set_option(self, key, field, value):
        return personal.run(["plugin", json.dumps([key, field, value])])["desktop"]["plugins"]

    def test_panel_and_nimb_defaults_and_independent_settings(self):
        original = {p: p.read_bytes() for p in self.path.parent.iterdir() if p.is_file()}
        initial = personal.run(["load"])["desktop"]["plugins"]
        self.assertEqual(initial["order"], ["cat", "system", "network", "thermal"])
        self.assertEqual([p["state"]["position"] for p in initial["catalog"]], ["right", "nimb", "nimb", "right"])
        self.assertTrue(all(p["available"] for p in initial["catalog"]))
        self.assertEqual([p["state"]["enabled"] for p in initial["catalog"]], [True, True, True, False])
        self.assertFalse(self.file.exists())
        for p in initial["catalog"]:
            self.assertRegex(p["version"], r"^\d+\.\d+\.\d+$")
            self.assertEqual(p["api"], plugins.API)
            for param in p["parameters"]:
                self.assertIn(param["default"], param["values"])
                self.assertEqual(len(param["labels"]), len(param["values"]))
        self.set_option("cat", "caption", False)
        self.set_option("network", "enabled", False)
        self.set_option("system", "interval", 1)
        self.set_option("system", "position", "left")
        self.set_option("system", "memory", "used")
        self.set_option("network", "units", "bits")
        state = self.set_option("network", "move", -1)
        self.assertEqual(state["order"], ["cat", "network", "system", "thermal"])
        self.assertEqual(self.file.stat().st_mode & 0o777, 0o600)
        self.assertFalse(session.initialize(self.path)[1])
        self.assertEqual(personal.run(["load"])["desktop"]["plugins"], state)
        cat, a, b, sensor = (p["state"] for p in state["catalog"])
        self.assertEqual(cat["options"], {"interval": 2, "caption": False})
        self.assertEqual(a["options"], {"interval": 1, "memory": "used"})
        self.assertTrue(a["enabled"])
        self.assertEqual(a["position"], "left")
        self.assertEqual(b["options"], {"interval": 2, "units": "bits"})
        self.assertFalse(b["enabled"])
        self.assertTrue(all(p.read_bytes() == raw for p, raw in original.items()))

    def test_sensor_rank_is_separate_for_rollback(self):
        self.set_option("thermal", "enabled", True)
        self.set_option("thermal", "scale", "F")
        self.set_option("thermal", "position", "nimb")
        actual = self.set_option("thermal", "move", -1)
        self.assertEqual(actual["order"], ["cat", "system", "thermal", "network"])
        self.assertNotIn("thermal", self.file.read_text())
        self.assertEqual(personal.run(["load"])["desktop"]["plugins"], actual)
        saved = backups.run(["create"])["saved"]
        self.set_option("thermal", "enabled", False)
        token = backups.run(["inspect", saved])["review"]["token"]
        self.assertEqual(backups.run(["restore", saved, "--confirm", token])["desktop"]["plugins"], actual)

    def test_temperature_probe_prefers_cpu_package(self):
        import thermal
        with tempfile.TemporaryDirectory() as root:
            base = Path(root)
            chip = base / "hwmon/hwmon2"
            chip.mkdir(parents=True)
            (chip / "name").write_text("coretemp")
            (chip / "temp1_label").write_text("Core 0")
            (chip / "temp1_input").write_text("61000")
            self.assertFalse(thermal.find(base))
            (chip / "temp2_label").write_text("Package id 0")
            (chip / "temp2_input").write_text("58000")
            self.assertEqual(thermal.find(base)["path"], str(chip / "temp2_input"))
            (chip / "temp2_input").write_text("invalid")
            self.assertFalse(thermal.find(base))

    def test_unknown_and_incompatible_are_isolated(self):
        self.set_option("network", "enabled", True)
        data = json.loads(self.file.read_bytes())
        data["items"][1]["api"] = 9
        data["items"].append({"id": "future", "enabled": True, "module": "https://example.invalid/a.qml"})
        personal.atomic(self.file, data)
        shown = self.set_option("network", "interval", 5)
        self.assertTrue(shown["error"])
        self.assertNotIn("future", json.dumps(shown))
        self.assertFalse(shown["catalog"][1]["available"])
        self.assertFalse(shown["catalog"][1]["state"]["enabled"])
        self.assertTrue(shown["catalog"][2]["state"]["enabled"])
        self.assertEqual(json.loads(self.file.read_bytes())["items"][1::2], data["items"][1::2])
        self.assertFalse(backups.result(["create"])["ok"])
        with self.assertRaises(ValueError):
            self.set_option("system", "enabled", True)
        with patch.object(runtime, "ROOT", self.home):
            self.assertFalse(any(p["available"] for p in plugins.presentation(self.path)["catalog"]))
        self.file.write_text("{")
        self.assertTrue(personal.run(["load"])["desktop"]["plugins"]["error"])
        self.assertEqual(desktop.read(self.path)["start"], "compact")
        self.assertEqual(self.file.read_text(), "{")

    def test_refuse_invalid_input_and_linked_state(self):
        self.set_option("system", "interval", 5)
        before = self.file.read_bytes()
        for change in [("other", "enabled", True), ("system", "enabled", 1), ("cat", "move", -1),
                       ("cat", "position", "nimb"), ("cat", "caption", 1),
                       ("system", "interval", True), ("network", "interval", 0), ("network", "move", 2),
                       ("network", "position", "exec"), ("network", "module", "/tmp/Fake.qml"),
                       ("system", "memory", "unknown"), ("network", "units", "GB")]:
            with self.subTest(change=change), self.assertRaises(ValueError):
                self.set_option(*change)
            self.assertEqual(self.file.read_bytes(), before)
        self.file.unlink()
        self.file.symlink_to(self.path)
        self.assertTrue(plugins.presentation(self.path)["error"])
        with self.assertRaises(ValueError):
            self.set_option("system", "enabled", True)
        self.assertTrue(self.file.is_symlink())

    def test_legacy_preferences_are_read_only_and_rollback_safe(self):
        legacy = self.path.with_name("plugins.json")
        originals = [dict(plugins.default(p), position="left", enabled=p["id"] == "system")
                     for p in reversed(plugins.BUILTINS) if p["id"] in ("system", "network")]
        personal.atomic(legacy, dict(format=1, items=originals))
        before = legacy.read_bytes()
        state = plugins.presentation(self.path)
        self.assertEqual(state["order"], ["network", "system", "cat", "thermal"])
        self.assertEqual([s["state"] for s in state["catalog"][1:3]], originals[::-1])
        self.assertFalse(self.file.exists())
        self.set_option("system", "position", "nimb")
        self.assertEqual(legacy.read_bytes(), before)
        self.assertTrue(backups.result(["create"])["ok"])

    def test_panel_height_validation_and_legacy_fallback(self):
        file = self.path.with_name("panel.json")
        self.assertEqual(desktop.panel_height(self.path, desktop.DEFAULTS), 44)
        compact = dict(desktop.DEFAULTS, compactPanel=True)
        self.assertEqual(desktop.panel_height(self.path, compact), 36)
        for value in (36, 60, 49):
            self.assertEqual(personal.save(self.path, "panelHeight", value)["desktop"]["panelHeight"], value)
        self.assertEqual(file.stat().st_mode & 0o777, 0o600)
        for value in (False, True, 35, 61, 46.5, "44", None):
            with self.subTest(value=value), self.assertRaises(ValueError):
                personal.save(self.path, "panelHeight", value)
            self.assertEqual(desktop.panel_height(self.path, compact), 49)
        personal.atomic(file, {"height": 50, "module": "bad"})
        self.assertEqual(desktop.panel_height(self.path, compact), 36)
        self.assertFalse(backups.result(["create"])["ok"])
        file.unlink()
        file.symlink_to(self.path)
        with self.assertRaises(ValueError):
            personal.save(self.path, "panelHeight", 39)
        self.assertTrue(file.is_symlink())

    def test_portable_export_import_restore_and_undo(self):
        personal.save(self.path, "panelHeight", 53)
        self.set_option("cat", "caption", False)
        self.set_option("network", "units", "bits")
        self.set_option("network", "position", "left")
        self.set_option("network", "enabled", True)
        self.set_option("system", "interval", 1)
        expected = self.set_option("system", "move", 1)
        raw = self.file.read_bytes()
        private = self.path.with_name("Local.qml")
        private.write_text("user content")
        source = backups.run(["create", "full"])["saved"]
        portable = backups.run(["export", source, str(self.home)])["exported"]
        with zipfile.ZipFile(portable) as archive:
            self.assertEqual(archive.read("extensions.json"), raw)
            self.assertEqual(json.loads(archive.read("panel.json")), {"height": 53})
            self.assertNotIn("Local.qml", archive.namelist())
        self.file.unlink()  # Profile without extension or size overrides.
        self.path.with_name("panel.json").unlink()
        def confirm(action, name):
            token = backups.run(["inspect", name])["review"]["token"]
            return backups.run([action, name, "--confirm", token])
        imported = confirm("import", portable)["saved"]
        self.assertFalse(self.file.exists())
        restored = confirm("restore", imported)
        self.assertEqual(restored["desktop"]["plugins"], expected)
        self.assertEqual(restored["desktop"]["panelHeight"], 53)
        self.assertEqual(self.file.read_bytes(), raw)
        confirm("restore", restored["saved"])
        self.assertFalse(self.path.with_name("panel.json").exists())
        self.assertFalse(self.file.exists())
        self.assertEqual(private.read_text(), "user content")

    def test_even_a_correctly_hashed_archive_cannot_supply_code(self):
        self.set_option("system", "enabled", True)
        bad = json.loads(self.file.read_bytes())
        bad["items"][0]["module"] = "Foreign"
        files, _ = backups.snapshot(self.path.parent)
        personal.atomic(self.file, bad)
        files[self.file.name] = backups.digest(self.file.read_bytes())
        source = backups.pack(self.path.parent, files, self.home, "manual")
        self.file.unlink()
        self.assertFalse(backups.result(["inspect", str(source)])["ok"])
        self.assertFalse(self.file.exists())
