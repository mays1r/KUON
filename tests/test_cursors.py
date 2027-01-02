"""Read the generated pack through the system's libXcursor, including animation frames."""

import ctypes as c
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "kuon/lib"))
import cursors
import devices
import personal
import session


class Frames(c.Structure):
    _fields_ = [("count", c.c_int), ("images", c.POINTER(c.POINTER(devices.CursorImage))),
                ("name", c.c_char_p)]


class Cursors(unittest.TestCase):
    def setUp(self):
        self.work = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.pointer = {"theme": "KUON-Archive", "size": 32}
        lib = c.CDLL("libXcursor.so.1")
        self.load = cursors.bind(lib, "XcursorFilenameLoadImages", c.POINTER(Frames), c.c_char_p, c.c_int)
        self.free = cursors.bind(lib, "XcursorImagesDestroy", None, c.POINTER(Frames))

    def test_pack_hotspots_animations_and_aliases(self):
        self.assertEqual(set(cursors.ALSO), {p.stem for p in cursors.ART.glob("*.svg")})
        folder = cursors.ensure(self.work, self.pointer).parent
        self.assertTrue((folder / "5c6cd98b3f3ebcb1f9c7f1c204630408").samefile(folder / "help"))
        self.assertTrue((folder / "640fb0e74195791501fd1ed57b41487f").samefile(folder / "alias"))
        actions = {"default": (4, 3), "right_ptr": (28, 3), "pointer": (12, 3),
                   "grab": (15, 16), "grabbing": (15, 16), "zoom-in": (12, 12), "zoom-out": (12, 12)}
        for badge in ("progress", "alias", "copy", "dnd-move", "no-drop", "context-menu", "help"):
            actions[badge] = (3, 3)
        for name, aliases in cursors.ALSO.items():
            path = folder / name
            for alias in aliases.split():
                other = folder / alias
                self.assertTrue(other.samefile(path) and not other.is_symlink(), alias)
            for side in cursors.PIXELS:
                with self.subTest(name=name, pixels=side):
                    frames = self.load(os.fsencode(path), side)
                    self.assertTrue(frames)
                    try:
                        n = 8 if name in ("progress", "wait") else 1
                        self.assertEqual(frames.contents.count, n)
                        unique = set()
                        for i in range(n):
                            img = frames.contents.images[i].contents
                            self.assertEqual((img.width, img.height, img.size), (side,) * 3)
                            expected = tuple(int(v * side / 32 + .5) for v in actions.get(name, (16, 16)))
                            self.assertEqual((img.xhot, img.yhot), expected)
                            self.assertEqual(img.delay, 90 if n == 8 else 0)
                            raw = c.string_at(img.pixels, side * side * 4)
                            self.assertIn(255, raw)
                            self.assertEqual(img.pixels[0], 0)
                            unique.add(raw)
                        self.assertEqual(len(unique), n)
                    finally:
                        self.free(frames)
        self.assertEqual(cursors.ensure(self.work, self.pointer), folder / "default")

    def test_real_samples_are_private_and_leave_no_installation(self):
        images = set()
        for name in cursors.VARIANTS:
            samples = devices.samples(self.work, name, 32)
            self.assertEqual(len(set(samples)), len(cursors.SAMPLES))
            self.assertTrue(all(s.startswith("data:image/png;base64,") for s in samples))
            images.add(samples[0])
        self.assertEqual(len(images), len(cursors.VARIANTS))
        self.assertIsNone(cursors.ensure(self.work, None))
        self.assertIsNone(cursors.ensure(self.work, dict(theme="Adwaita", size=24)))
        self.assertFalse(list(self.work.iterdir()))
        env = dict(XCURSOR_PATH="/original", XDG_DATA_DIRS="/system", XCURSOR_THEME="Original")
        cursors.environment(env, self.work)
        self.assertEqual(env["XCURSOR_THEME"], "Original")
        self.assertTrue(env["XCURSOR_PATH"].endswith(":/original"))
        self.assertTrue(env["XDG_DATA_DIRS"].endswith(":/system"))
        with self.assertRaises(ValueError):
            cursors.ensure(self.work / "unsafe:path", self.pointer)
        cursors.data_path(self.work).symlink_to(self.work)
        with self.assertRaises(ValueError):
            cursors.ensure(self.work, self.pointer)

    def test_selection_size_revert_and_failed_application(self):
        profile = self.work / "config/kuon/settings.json"
        session.initialize(profile)
        desktop = profile.with_name("personal.json")
        old = next(iter(devices.themes()))
        with (patch.dict(os.environ, KUON_WORK=str(self.work), KUON_CONTROLS="base", KUON_PREVIEW="1",
                         KUON_NIRI="niri"), patch.object(devices, "reload_config") as reload):
            original = dict(theme=old, size=36)
            personal.save(profile, "cursor", original)
            before = desktop.read_bytes()
            reload.side_effect = [OSError("offline"), None]
            with self.assertRaises(OSError):
                personal.save(profile, "cursor", self.pointer)
            self.assertEqual(desktop.read_bytes(), before)
            reload.side_effect = None
            for value in (self.pointer, dict(self.pointer, size=48), original, None):
                personal.save(profile, "cursor", value)
                self.assertEqual(personal.read(desktop)["cursor"], value)
                kdl = reload.call_args[0][0].read_text()
                if value:
                    self.assertIn('xcursor-theme "' + value["theme"] + '"', kdl)
                else:
                    self.assertNotIn("KUON-Archive", kdl)
