"""Capture one-shot boundaries, native crop, clipboard isolation and file safety."""

from contextlib import ExitStack
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from test_install import runtime
import capture


class Capture(unittest.TestCase):
    def test_private_frames_native_crop_and_cleanup(self):
        outputs = {"off": {"logical": None}, "DP-2": {"logical": {"scale": 1.5, "x": -1280}},
                   "eDP-1": {"logical": {"scale": 1.25, "x": 0}}}
        calls = []

        def grim(args, stdout, **kwargs):
            calls.append(args)
            image = capture.GdkPixbuf.Pixbuf.new(capture.GdkPixbuf.Colorspace.RGB, False, 8, 16, 8)
            image.fill(0x111013ff)
            image.new_subpixbuf(9, 1, 3, 4).fill(0xe89ab1ff)
            stdout.write(image.save_to_bufferv("png", [], [])[1])

        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp)
            with ExitStack() as resources, patch.object(capture.subprocess, "run", side_effect=grim):
                frames = capture.freeze(resources, outputs)
                self.assertEqual([a[-4:] for a in calls], [["1.5", "-o", "DP-2", "-"], ["1.25", "-o", "eDP-1", "-"]])
                self.assertEqual(list(frames), ["DP-2", "eDP-1"])
                self.assertFalse(list(folder.iterdir()))
                frame = frames["DP-2"]
                path = Path(f"/proc/{os.getpid()}/fd/{frame['fd']}")
                self.assertEqual(capture.render(folder, frame, [0, 0, 16, 8], False), path.read_bytes())
                for bad in ([0, 0, 0, 1], [-1, 0, 2, 3], [2, 2, 15, 3], [2, 2, 3, 7], [1, 1, True, 2], [0.5]):
                    with self.assertRaises(ValueError):
                        capture.render(folder, frame, bad, False)
                data = capture.render(folder, frame, [9, 1, 3, 4], False)
            self.assertFalse(path.exists())
            capture.save(folder, data)
            png, = folder.glob("*.png")
            crop = capture.GdkPixbuf.Pixbuf.new_from_file(str(png))
            self.assertEqual((crop.get_width(), crop.get_height()), (3, 4))
            self.assertEqual(crop.get_pixels()[:3], bytes.fromhex("e89ab1"))

    def test_no_arbitrary_target_or_window_substitution(self):
        with tempfile.TemporaryDirectory() as temp:
            folder = Path(temp)
            with patch.object(capture, "datetime") as clock:
                clock.now.return_value.strftime.return_value = "fixed.png"
                path = folder / "fixed.png"
                path.symlink_to(folder / "other")
                with self.assertRaises(FileExistsError):
                    capture.save(folder, b"data")
                self.assertFalse((folder / "other").exists())
            with patch.object(capture, "niri", return_value=[{"id": 2}]), patch.object(capture.subprocess, "run") as run:
                with self.assertRaises(ValueError):
                    capture.window_capture(folder, {"id": 1}, False)
                run.assert_not_called()
