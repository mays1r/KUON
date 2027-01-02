"""Palette consistency, Profile interoperability and failed reload recovery."""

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
import devices
import personal
import portable
import runtime
import session
import styles


class Styles(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.enterContext(patch.dict(os.environ, HOME=str(self.home), KUON_PREVIEW="0", KUON_CONTROLS="base",
                                     KUON_WORK=str(self.home), KUON_NIRI=runtime.executable("niri")))
        os.environ.pop("NIRI_SOCKET", None)
        self.path = runtime.profile_path()
        os.environ["KUON_PROFILE"] = str(self.path)
        session.initialize(self.path)
        desk = dict(desktop.DEFAULTS, accent="iris", browserKey="S", terminalKey="E", uiSpeed=75)
        personal.atomic(self.path.with_name("desktop.json"), desk)
        personal.save(self.path, "panelHeight", 49)
        self.enterContext(patch.object(devices, "reload_config"))
        self.look = dict(styles.BUILTINS[2], accent="#eaabba", height=51, speed=150)

    def act(self, action, **kwargs):
        return personal.save(self.path, "style", dict(action=action, **kwargs))["desktop"]

    def restore(self, source):
        review = backups.run(["inspect", source])["review"]
        return backups.run(["restore", source, "--confirm", review["token"]])

    def test_existing_defaults_apply_edit_reset_and_revert_failed_reload(self):
        current = styles.presented(self.path, desktop.read(self.path), 49)["current"]
        self.assertEqual(current, dict(styles.ARCHIVE, accent="#d7b3ea", height=49, speed=75))
        self.assertFalse(self.path.with_name(styles.FILE).exists())
        for value in styles.BUILTINS:
            styles.check(value)
        result = self.act("apply", style=self.look)
        self.assertEqual((result["panelHeight"], result["uiSpeed"], result["browserKey"]), (51, 150, "S"))
        self.assertEqual(result["style"]["current"], self.look)
        self.assertIn(self.look["accent"], "".join(p.read_text() for p in self.home.glob("*.kdl")))
        self.assertEqual(personal.save(self.path, "panelHeight", 41)["desktop"]["style"]["current"]["height"], 41)
        before = backups.snapshot(self.path.parent)[0]
        with patch.object(devices, "reload_config", side_effect=[OSError("offline"), None]) as fail:
            with self.assertRaises(OSError):
                self.act("apply", style=styles.ARCHIVE)
            self.assertEqual(fail.call_count, 2)
        self.assertEqual(backups.snapshot(self.path.parent)[0], before)
        self.assertEqual(self.act("apply", style=styles.ARCHIVE)["style"]["current"], styles.ARCHIVE)
        self.assertEqual(desktop.read(self.path)["terminalKey"], "E")

    def test_presets_zip_confirmation_collision_and_private_allowlist(self):
        self.act("save", item=dict(name="Вишня", style=self.look))
        self.act("rename", name="Вишня", newName="Dark Red")
        path = backups.run(["create", "preset", "Dark Red"])["saved"]
        output = backups.run(["export", path, str(self.home)])["exported"]
        with zipfile.ZipFile(output) as archive:
            self.assertEqual(set(archive.namelist()), {"profile.json", "preferences.json"})
            self.assertEqual(json.loads(archive.read("preferences.json")),
                             dict(version=1, preset=dict(name="Dark Red", style=self.look)))
        unseen = backups.run(["inspect", output])["review"]
        self.assertEqual(unseen["preset"], "Dark Red 2")
        self.assertEqual(unseen["theme"], self.look)
        self.assertFalse(backups.result(["restore", output, "--confirm", "bad"])["ok"])
        self.assertEqual(len(styles.read(self.path)["presets"]), 1)
        result = self.restore(output)
        self.assertEqual(result["addedPreset"], "Dark Red 2")
        self.assertEqual([s["name"] for s in styles.read(self.path)["presets"]], ["Dark Red", "Dark Red 2"])
        self.assertIsNone(styles.read(self.path)["current"])
        self.assertEqual(result["desktop"]["panelHeight"], 49)
        self.restore(result["saved"])
        self.assertEqual(len(styles.read(self.path)["presets"]), 1)
        self.act("apply", style=self.look)
        local = backups.run(["create"])["saved"]
        self.act("remove", name="Dark Red")
        self.act("apply", style=styles.ARCHIVE)
        result = self.restore(local)["desktop"]["style"]
        self.assertEqual(result["current"], self.look)
        self.assertEqual(result["presets"], [dict(name="Dark Red", style=self.look)])
        data = backups.snapshot(self.path.parent)[1]
        remote = portable.collect(data, local=False)
        self.assertEqual(remote["visual"]["presets"], [])
        self.assertNotIn("Dark Red", json.dumps(remote))
        remote.pop("visual")
        remote["extensions"]["items"] = [item for item in remote["extensions"]["items"]
                                         if item["id"] in ("cat", "system", "network")]
        legacy = portable.merge(data, remote)
        self.assertIsNone(legacy[styles.FILE]["current"])
        self.assertEqual(legacy[styles.FILE]["presets"], result["presets"])

    def test_strict_palette_schema(self):
        for name in ("", "../boot", "<a>", "two\nlines", "a" * 33, "  ", "$HOME"):
            with self.subTest(name=name), self.assertRaises(ValueError):
                styles.preset(dict(name=name, style=self.look))
        for bad in (dict(ink="#101010"), dict(canvas="#fafafa"), dict(accent="#000000"),
                    dict(ink="url(x)"), dict(file="x"), dict(height=61), dict(speed=True),
                    dict(stroke=True), dict(nimbTime=1), dict(nimbWidth=4096), dict(palette="file")):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                portable.validate(dict(version=1, preset=dict(name="X", style=self.look | bad)))
        self.act("save", item=dict(name="Arc", style=self.look))
        with self.assertRaises(ValueError):
            self.act("save", item=dict(name="arc", style=self.look))
