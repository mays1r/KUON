"""A real gallery, explicit screen overrides and offline Profile restore."""

import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "kuon/lib"))
import backups
import desktop
import personal
import portable
import runtime
import session
import wallpapers


class Gallery(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.enterContext(patch.dict(os.environ, HOME=str(self.home), KUON_PREVIEW="0", KUON_CONTROLS="base"))
        os.environ.pop("NIRI_SOCKET", None)
        os.environ.pop("KUON_WORK", None)
        self.path = runtime.profile_path()
        self.folder = self.path.parent
        os.environ["KUON_PROFILE"] = str(self.path)
        session.initialize(self.path)
        self.pictures = self.home / "Pictures #1"
        self.pictures.mkdir()
        self.city = self.pictures / "Sky.JPEG"
        self.hill = self.pictures / "Mountains.jpg"
        shutil.copy(runtime.ROOT / "shell/assets/city.jpg", self.city)
        shutil.copy(runtime.ROOT / "shell/assets/ridge.jpg", self.hill)
        self.shared = dict(output="", image="city", fit="contain", dim=15)
        self.target = dict(output="DP-1", image="ridge", fit="stretch", dim=40)

    def save(self, item):
        return personal.save(self.path, "wall", item)

    def test_folder_is_bounded_non_recursive_and_non_destructive(self):
        old = backups.snapshot(self.folder)[0]
        (self.pictures / "fake.png").write_bytes(b"bad")
        (self.pictures / "credentials.txt").write_text("private")
        (self.pictures / "link.png").symlink_to(self.city)
        (self.pictures / "sub").mkdir()
        shutil.copy(runtime.ROOT / "shell/assets/higan.png", self.pictures / "sub/other.png")
        shutil.copy(runtime.ROOT / "shell/assets/higan.png", self.pictures / ".hidden.png")
        shutil.copy(self.hill, self.pictures / "same.jpg")
        result = personal.run(["folder", json.dumps(str(self.pictures))])
        self.assertEqual(result["report"], dict(added=2, skipped=3))
        self.assertEqual(result["gallery"], personal.run(["gallery"])["gallery"])
        self.assertEqual(len(result["gallery"]), 2)
        self.assertTrue(all(wallpapers.CUSTOM.fullmatch(name) for name in result["gallery"]))
        now = backups.snapshot(self.folder)[0]
        self.assertTrue(old.items() <= now.items())
        self.assertEqual(personal.save(self.path, "folder", str(self.pictures))["report"]["added"], 0)
        self.assertEqual(backups.snapshot(self.folder)[0], now)
        path = self.folder / "wallpapers" / result["gallery"][0]
        original = path.read_bytes()
        self.assertIn(original, (self.city.read_bytes(), self.hill.read_bytes()))
        self.save(dict(self.shared, image=path.name))
        shutil.rmtree(self.pictures)
        self.assertEqual(path.read_bytes(), original)
        self.assertEqual(personal.read(self.path.with_name("personal.json"))["imported"], path.name)

    def test_per_output_selection_fallback_and_full_restore(self):
        self.save(self.shared)
        global_data = backups.snapshot(self.folder)[0]
        selected = self.save(dict(output="eDP-1", source=str(self.city), fit="cover", dim=5))
        self.save(self.target)
        self.assertTrue(global_data.items() <= backups.snapshot(self.folder)[0].items())
        gallery = selected["gallery"]
        windows = wallpapers.presented(self.path)
        self.assertEqual(windows["eDP-1"]["image"], gallery[0])
        self.assertEqual(windows["DP-1"], dict(image="ridge", fit="stretch", dim=40))
        self.assertEqual(desktop.read(self.path)["fit"], "contain")
        self.assertEqual(desktop.interface(self.path)["wallpaperDim"], 15)
        full = backups.run(["create", "full"])["saved"]
        with zipfile.ZipFile(full) as z:
            self.assertIn("wallpapers/" + gallery[0], z.namelist())
            self.assertIn(wallpapers.FILE, z.namelist())
        compact = portable.collect(backups.snapshot(self.folder)[1], local=False)
        self.assertNotIn("DP-1", json.dumps(compact))
        self.assertNotIn(gallery[0], json.dumps(compact))
        self.save(dict(output="eDP-1", inherit=True))
        self.assertEqual(set(wallpapers.presented(self.path)), {"DP-1"})
        preview = backups.run(["inspect", full])["review"]
        self.assertIn("local", preview["changes"])
        restored = backups.run(["restore", full, "--confirm", preview["token"]])
        self.assertEqual(restored["desktop"]["wallScreens"], windows)
        self.assertEqual(restored["personal"]["wallpaper"], "city")
        (self.folder / "wallpapers" / gallery[0]).unlink()
        self.assertEqual(set(wallpapers.presented(self.path)), {"DP-1"})
        self.assertFalse(backups.result(["create", "full"])["ok"])

    def test_refuse_unsafe_source_names_and_over_budget(self):
        before = backups.snapshot(self.folder)[0]
        for invalid in (dict(output="../foo"), dict(output=1), dict(dim=True), dict(dim=-5), dict(fit="tile"),
                        dict(image="a" * 64 + ".jpg"), dict(image="file:///etc/passwd"), dict(image="../foo.png")):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                self.save(self.target | invalid)
        with patch.object(backups, "MAX_FILES", len(backups.LIMITS)):
            with self.assertRaises(wallpapers.Full):
                personal.import_wall(self.folder / "wallpapers", self.city)
            self.assertEqual(wallpapers.import_folder(self.folder, self.pictures)["added"], 0)
        alias = self.home / "alias"
        alias.symlink_to(self.pictures)
        with self.assertRaises(ValueError):
            wallpapers.import_folder(self.folder, alias)
        self.assertEqual(backups.snapshot(self.folder)[0], before)
