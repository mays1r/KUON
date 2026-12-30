"""The v1 settings file and the optional device/wallpaper profile stay independent."""

import base64
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from test_install import REPO, runtime, snapshot
import devices
import personal
import session


class Personalization(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.work = Path(work.name)
        self.profile = self.work / "config/kuon/settings.json"
        self.companion = self.profile.with_name("personal.json")
        self.old = dict(runtime.DEFAULTS, language="en", wallpaper="higan",
                        favorites=["foot.desktop"], animations=False)
        self.profile.parent.mkdir(parents=True)
        self.profile.write_text(json.dumps(self.old))
        self.niri = runtime.executable("niri")
        env = patch.dict(os.environ, KUON_PROFILE=str(self.profile), KUON_WORK=str(self.work),
                         KUON_NIRI=self.niri, KUON_PREVIEW="1", XDG_RUNTIME_DIR=str(self.work),
                         KUON_CONTROLS=runtime.controls(self.niri))
        env.start()
        self.addCleanup(env.stop)

    def test_migration_and_local_copy(self):
        before = snapshot(self.profile.parent, True)
        self.assertEqual(session.prepare_profile(self.profile), self.old)
        self.assertIsNone(personal.run(["load"])["state"]["wallpaper"])
        self.assertEqual(snapshot(self.profile.parent, True), before)
        image = REPO / "kuon/shell/assets/city.jpg"
        state = personal.run(["import", json.dumps(str(image))])["state"]
        self.assertEqual(state["wallpaper"], "custom")
        saved = self.profile.parent / "wallpapers" / state["imported"]
        self.assertEqual(saved.read_bytes(), image.read_bytes())
        personal.save(self.profile, "wallpaper", "ridge")
        self.assertEqual(saved.read_bytes(), image.read_bytes())
        self.assertEqual(personal.save(self.profile, "wallpaper", "custom")["state"], state)
        self.assertEqual(runtime.read_profile(self.profile), self.old)
        saved.unlink()
        self.assertIsNone(personal.run(["load"])["state"]["wallpaper"])
        with self.assertRaises(ValueError):
            personal.save(self.profile, "wallpaper", "custom")

    def test_import_rejects_invalid_large_linked_targets_and_preview_escape(self):
        before = self.profile.read_bytes()
        image = self.work / "image.png"
        for data in (b"not an image", b"\x89PNG\r\n\x1a\ntruncated", b"\xff\xd8\xff"):
            image.write_bytes(data)
            with self.assertRaises(ValueError):
                personal.save(self.profile, "import", str(image))
        with image.open("wb") as stream:
            stream.truncate(personal.MAX_BYTES + 1)
        with self.assertRaises(ValueError):
            personal.save(self.profile, "import", str(image))
        directory = self.profile.parent / "wallpapers"
        if directory.exists():
            directory.rmdir()
        directory.symlink_to(self.work)
        with self.assertRaises(ValueError):
            personal.save(self.profile, "import", str(REPO / "kuon/shell/assets/higan.png"))
        with patch.dict(os.environ, KUON_PROFILE=str(self.work / "other")):
            with self.assertRaises(ValueError):
                personal.run(["wallpaper", '"mist"'])
        self.assertEqual(self.profile.read_bytes(), before)
        self.assertFalse(self.companion.exists())

    def test_device_configs_and_preview(self):
        theme, icon = next(iter(devices.themes().items()))
        png = base64.b64decode(devices.preview(icon, 32).split(",")[1])
        self.assertTrue(png.startswith(b"\x89PNG\r\n\x1a\n"))
        state = dict(personal.EMPTY, mouse=dict(speed=30, adaptive=False),
                     touchpad=dict(speed=-25, adaptive=True), cursor=dict(theme=theme, size=32))
        for motion, nested in ((True, False), (False, True)):
            path = devices.configuration(runtime.ROOT, self.work, runtime.controls(self.niri),
                                         nested, motion, state)
            source = path.read_text()
            self.assertEqual(source.count("input {"), 1)
            self.assertIn('mouse { accel-speed 0.30; accel-profile "flat"', source)
            self.assertIn('touchpad { accel-speed -0.25; accel-profile "adaptive"', source)
            self.assertIn(f'xcursor-theme "{theme}"; xcursor-size 32;', source)
            self.assertEqual("reduced" in source, not motion)
            runtime.checked([self.niri, "validate", "-c", path])
        udev = self.work / "udev"
        udev.mkdir()
        (udev / "c13:65").write_text("E:ID_INPUT_MOUSE=1\nE:ID_INPUT_TOUCHPAD=0\n")
        self.assertFalse(devices.touchpad(udev))
        (udev / "c13:66").write_text("E:ID_INPUT_TOUCHPAD=1\n")
        self.assertTrue(devices.touchpad(udev))

    def test_invalid_input_never_reaches_niri(self):
        before = snapshot(self.work)
        with patch.object(devices, "reload_config") as reload, patch.object(devices, "touchpad", return_value=False):
            for key, value in (("mouse", dict(speed=True, adaptive=True)),
                               ("mouse", dict(speed=101, adaptive=False)),
                               ("mouse", dict(speed=45, adaptive=1)),
                               ("touchpad", dict(speed=0, adaptive=True)),
                               ("cursor", dict(theme='test"; spawn "false', size=24)),
                               ("cursor", dict(theme="Adwaita", size=999)),
                               ("wallpaper", "../secret"), ("imported", "anything"), ("animations", 1)):
                with self.assertRaises(ValueError):
                    personal.save(self.profile, key, value)
            reload.assert_not_called()
        self.assertEqual(snapshot(self.work), before)

    def test_rejected_reload_and_write_restore_previous_config(self):
        mouse = dict(speed=-15, adaptive=False)
        original = runtime.config_path(runtime.ROOT, "preview-reduced", os.environ["KUON_CONTROLS"])
        with patch.object(runtime, "checked", side_effect=ValueError("invalid config")), \
             patch.object(devices, "reload_config") as reload:
            with self.assertRaisesRegex(ValueError, "invalid config"):
                personal.save(self.profile, "mouse", mouse)
            reload.assert_not_called()
        with patch.object(devices, "reload_config", side_effect=[ValueError("refused"), None]) as reload:
            with self.assertRaisesRegex(ValueError, "refused"):
                personal.save(self.profile, "mouse", mouse)
            self.assertEqual(reload.call_args_list[-1].args, (original,))
        self.assertFalse(self.companion.exists())
        with patch.object(devices, "reload_config") as reload:
            personal.save(self.profile, "mouse", mouse)
            prior = reload.call_args.args
            with patch.object(personal.os, "replace", side_effect=OSError("out of space")):
                with self.assertRaisesRegex(OSError, "out of space"):
                    personal.save(self.profile, "animations", True)
            self.assertEqual(reload.call_args.args, prior)
        self.assertEqual(personal.read(self.companion)["mouse"], mouse)
        self.assertEqual(runtime.read_profile(self.profile), self.old)
