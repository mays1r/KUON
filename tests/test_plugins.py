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
        self.file = self.path.with_name("plugins.json")

    def set_option(self, key, field, value):
        return personal.run(["plugin", json.dumps([key, field, value])])["desktop"]["plugins"]

    def test_opt_in_and_independent_settings(self):
        original = {p: p.read_bytes() for p in self.path.parent.iterdir() if p.is_file()}
        initial = personal.run(["load"])["desktop"]["plugins"]
        self.assertEqual(initial["order"], ["system", "network"])
        self.assertTrue(all(p["available"] and not p["state"]["enabled"] for p in initial["catalog"]))
        self.assertFalse(self.file.exists())
        for p in initial["catalog"]:
            self.assertRegex(p["version"], r"^\d+\.\d+\.\d+$")
            self.assertEqual(p["api"], plugins.API)
            for param in p["parameters"]:
                self.assertIn(param["default"], param["values"])
                self.assertEqual(len(param["labels"]), len(param["values"]))
        self.set_option("system", "enabled", True)
        self.set_option("system", "interval", 1)
        self.set_option("system", "position", "left")
        self.set_option("system", "memory", "used")
        self.set_option("network", "units", "bits")
        state = self.set_option("network", "move", -1)
        self.assertEqual(state["order"], ["network", "system"])
        self.assertEqual(self.file.stat().st_mode & 0o777, 0o600)
        self.assertFalse(session.initialize(self.path)[1])
        self.assertEqual(personal.run(["load"])["desktop"]["plugins"], state)
        a, b = (p["state"] for p in state["catalog"])
        self.assertEqual(a["options"], {"interval": 1, "memory": "used"})
        self.assertTrue(a["enabled"])
        self.assertEqual(a["position"], "left")
        self.assertEqual(b["options"], {"interval": 2, "units": "bits"})
        self.assertFalse(b["enabled"])
        self.assertTrue(all(p.read_bytes() == raw for p, raw in original.items()))

    def test_unknown_and_incompatible_are_isolated(self):
        self.set_option("network", "enabled", True)
        data = json.loads(self.file.read_bytes())
        data["items"][0]["api"] = 9
        data["items"].append({"id": "future", "enabled": True, "module": "https://example.invalid/a.qml"})
        personal.atomic(self.file, data)
        shown = self.set_option("network", "interval", 5)
        self.assertTrue(shown["error"])
        self.assertNotIn("future", json.dumps(shown))
        self.assertFalse(shown["catalog"][0]["available"])
        self.assertFalse(shown["catalog"][0]["state"]["enabled"])
        self.assertTrue(shown["catalog"][1]["state"]["enabled"])
        self.assertEqual(json.loads(self.file.read_bytes())["items"][::2], data["items"][::2])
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
        for change in [("other", "enabled", True), ("system", "enabled", 1), ("system", "move", -1),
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

    def test_portable_export_import_restore_and_undo(self):
        self.set_option("network", "units", "bits")
        self.set_option("network", "position", "left")
        self.set_option("network", "enabled", True)
        self.set_option("system", "interval", 1)
        expected = self.set_option("system", "move", 1)
        raw = self.file.read_bytes()
        private = self.path.with_name("Local.qml")
        private.write_text("user content")
        source = backups.run(["create"])["saved"]
        portable = backups.run(["export", source, str(self.home)])["exported"]
        with zipfile.ZipFile(portable) as archive:
            self.assertEqual(archive.read("plugins.json"), raw)
            self.assertNotIn("Local.qml", archive.namelist())
        self.file.unlink()  # Existing 0.2.3 profile, without plugin preferences.
        def confirm(action, name):
            token = backups.run(["inspect", name])["review"]["token"]
            return backups.run([action, name, "--confirm", token])
        imported = confirm("import", portable)["saved"]
        self.assertFalse(self.file.exists())
        restored = confirm("restore", imported)
        self.assertEqual(restored["desktop"]["plugins"], expected)
        self.assertEqual(self.file.read_bytes(), raw)
        confirm("restore", restored["saved"])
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
