"""Build KUON's own SVG artwork into Unix Xcursor files. SPDX-License-Identifier: 0BSD

Copyright (c) 2027 KUON contributors
Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted.
THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR ANY
SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES WHATSOEVER
RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN ACTION OF CONTRACT,
NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF OR IN CONNECTION WITH THE
USE OR PERFORMANCE OF THIS SOFTWARE.
"""

import ctypes as c
import os
from pathlib import Path
import re
import struct
import sys
import tempfile

from transaction import safe_directory

ART = Path(__file__).resolve().parents[1] / "shell/cursors"
VARIANTS = {
    "KUON-Archive": ("#111013", "#e9dfd6", "#e89ab1"),
    "KUON-Pearl": ("#f9f0e6", "#161116", "#a3375a"),
    "KUON-Frost": ("#101f30", "#edf9ff", "#68d6ff"),
}
SIZES = (16, 20, 24, 28, 32, 36, 40, 48, 56, 64)
# Clients may ask for a scaled buffer even at a fractional output scale.
PIXELS = SIZES + (72, 80, 96, 112, 128)
IMAGE = 0xfffd0002
ANIMATED = {"progress", "wait"}
SAMPLES = ("default", "pointer", "text", "wait", "nwse-resize", "move", "not-allowed")
# Wayland cursor-shape names, CSS, Qt, GDK and legacy X11 names/hashes.
ALSO = {
    "default": "left_ptr arrow top_left_arrow left_ptr_only draft_small",
    "right_ptr": "right_arrow",
    "pointer": "hand2 hand pointing_hand link 9d800788f1b08800ae810202380a0822 e29285e634086352946a0e7090d73106",
    "grab": "hand1 openhand open_hand 9141b49c8149039304290b508d208c40",
    "grabbing": "closedhand closed_hand 05e88622050804100c200440aa634080",
    "text": "xterm ibeam I-beam",
    "vertical-text": "vertical_text",
    "crosshair": "cross cross_reverse tcross diamond_cross plus precision",
    "cell": "cross_cell",
    "not-allowed": "forbidden crossed_circle circle pirate 03b6e0fcb3499374a867c041f52298f0",
    "no-drop": "dnd-no-drop dnd-none no_drop dnd-forbidden",
    "X_cursor": "x-cursor x_cursor",
    "dnd-move": "drag-move dnd_move 4498f0e0c1937ffe01fd06f973665830 9081237383d90e509aa00f00170e968f fcf21c00b30f7e3f83fe0dfd12e71cff",
    "copy": "dnd-copy drag-copy 1081e37283d90000800003c07f3ef6bf 6407b0e94181790501fd1e167b474872 b66166c04f8c3109214a4fbd64a50fc8",
    "alias": "dnd-link drag-link 3085a0e285430894940527032f8b26df 640fb0e74195791501fd1ed57b41487f a2a266d0498c3104214a47bd64ab0fc8",
    "context-menu": "dnd-ask context_menu",
    "help": "question_arrow left_ptr_help whats_this 5c6cd98b3f3ebcb1f9c7f1c204630408 d9ce0ab605698f320427677b458ad60b",
    "zoom-in": "zoom_in",
    "zoom-out": "zoom_out",
    "wait": "watch clock busy",
    "progress": "left_ptr_watch half-busy 08e8e1c95fe2fc01f976f1e063a24ccd 3ecb610c1bf2410f44200f48c40d3599 00000000000000020006000e7e9ffc3f",
    "n-resize": "top_side sb_up_arrow top_tee",
    "s-resize": "bottom_side sb_down_arrow bottom_tee",
    "e-resize": "right_side sb_right_arrow right_tee",
    "w-resize": "left_side sb_left_arrow left_tee",
    "ne-resize": "top_right_corner ur_angle",
    "nw-resize": "top_left_corner ul_angle",
    "se-resize": "bottom_right_corner lr_angle",
    "sw-resize": "bottom_left_corner ll_angle",
    "ew-resize": "sb_h_double_arrow h_double_arrow size_hor size-hor 028006030e0e7ebffc7f7070c0600140",
    "ns-resize": "sb_v_double_arrow v_double_arrow double_arrow size_ver size-ver 00008160000006810000408080010102",
    "nesw-resize": "fd_double_arrow size_bdiag size-bdiag fcf1c3c7cd4491d801f1e1c78f100000",
    "nwse-resize": "bd_double_arrow size_fdiag size-fdiag c7088f0f3e6c8088236ef8e1e3e70000",
    "col-resize": "split_h h_split split-h 043a9f68147c53184671403ffa811cc5",
    "row-resize": "split_v v_split split-v 2870a09082c103050810ffdffffe0204",
    "move": "fleur size_all all-resize 5aca4d189052212118709018842178c0",
    "all-scroll": "all_scroll",
}


class Rect(c.Structure):
    _fields_ = [(name, c.c_double) for name in ("x", "y", "width", "height")]


def bind(lib, name, result, *args):
    fn = getattr(lib, name)
    fn.restype, fn.argtypes = result, args
    return fn


class Renderer:
    """One short-lived librsvg context per build. Cairo ARGB32 is premultiplied."""

    def __init__(self):
        cairo, rsvg = c.CDLL("libcairo.so.2"), c.CDLL("librsvg-2.so.2")
        obj = c.CDLL("libgobject-2.0.so.0")
        p, i = c.c_void_p, c.c_int
        self.parse = bind(rsvg, "rsvg_handle_new_from_data", p, c.c_char_p, c.c_size_t, p)
        self.render = bind(rsvg, "rsvg_handle_render_document", i, p, p, c.POINTER(Rect), p)
        self.unref = bind(obj, "g_object_unref", None, p)
        self.surface = bind(cairo, "cairo_image_surface_create_for_data", p, p, i, i, i, i)
        self.create = bind(cairo, "cairo_create", p, p)
        self.status = bind(cairo, "cairo_status", i, p)
        self.flush = bind(cairo, "cairo_surface_flush", None, p)
        self.destroy = bind(cairo, "cairo_destroy", None, p)
        self.release = bind(cairo, "cairo_surface_destroy", None, p)

    def pixels(self, handle, side):
        buffer = c.create_string_buffer(side * side * 4)
        surface = self.surface(buffer, 0, side, side, side * 4)
        context = self.create(surface)
        try:
            if not self.render(handle, context, c.byref(Rect(0, 0, side, side)), None) or self.status(context):
                raise ValueError("Cannot render KUON cursor")
            self.flush(surface)
            if sys.byteorder == "little":
                return buffer.raw
            import array
            data = array.array("I", buffer.raw)
            data.byteswap()
            return data.tobytes()
        finally:
            self.destroy(context)
            self.release(surface)

    def write(self, path, name, theme, sizes=PIXELS):
        if name not in ALSO or theme not in VARIANTS or not sizes or not set(sizes) <= set(PIXELS):
            raise ValueError("Unsupported cursor")
        source = (ART / (name + ".svg")).read_text(encoding="utf-8")
        coords = re.search(r'data-hotspot="(\d+) (\d+)"', source)
        if not coords:
            raise ValueError("Missing hotspot")
        x, y = map(int, coords.groups())
        if max(x, y) >= 32:
            raise ValueError("Invalid hotspot")
        for default, new in zip(VARIANTS["KUON-Archive"], VARIANTS[theme]):
            source = source.replace(default, new)
        n = 8 if name in ANIMATED else 1
        offset = 16 + 12 * len(sizes) * n
        with path.open("xb") as out:
            out.write(struct.pack("<4sIII", b"Xcur", 16, 0x10000, len(sizes) * n))
            entries = {}
            for side in sizes:
                for frame in range(n):
                    entries[side, frame] = offset
                    out.write(struct.pack("<III", IMAGE, side, offset))
                    offset += 36 + side * side * 4
            for frame in range(n):
                svg = source.replace("rotate(0)", f"rotate({frame * 45})").encode()
                handle = self.parse(svg, len(svg), None)
                if not handle:
                    raise ValueError("Invalid KUON artwork")
                try:
                    for side in sizes:
                        out.seek(entries[side, frame])
                        out.write(struct.pack("<9I", 36, IMAGE, side, 1, side, side,
                                              (x * side + 16) // 32, (y * side + 16) // 32,
                                              90 if n > 1 else 0))
                        out.write(self.pixels(handle, side))
                finally:
                    self.unref(handle)


def data_path(work):
    data = work / "cursor-data"
    if ":" in str(data):
        raise ValueError("Invalid KUON cursor search path")
    return data


def environment(env, work):
    # Set the search path before Niri starts, so live changes work too.
    # A path alone selects no theme and creates nothing in the user's home.
    data = data_path(work)
    home = Path.home()
    local = Path(env.get("XDG_DATA_HOME", home / ".local/share"))
    system = env.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"
    usual = [str(local / "icons"), str(home / ".local/share/icons"), str(home / ".icons")]
    usual.extend(str(Path(d) / "icons") for d in system.split(":") if d.startswith("/"))
    usual.append("/usr/share/pixmaps")
    old = env.get("XCURSOR_PATH") or ":".join(dict.fromkeys(usual))
    env["XCURSOR_PATH"] = f"{data}/icons:{old}"
    env["XDG_DATA_DIRS"] = f"{data}:{system}"


def ensure(work, selection):
    """Publish a complete private tree atomically. Never modify a system theme."""
    if not selection or selection["theme"] not in VARIANTS:
        return None
    theme = selection["theme"]
    data = data_path(work)
    icons = data / "icons"
    for directory in (data, icons):
        safe_directory(directory)
        directory.mkdir(mode=0o700, exist_ok=True)
    target = icons / theme
    safe_directory(target)
    if not target.exists():
        renderer = Renderer()
        with tempfile.TemporaryDirectory(dir=icons) as temp:
            stage = Path(temp) / theme
            folder = stage / "cursors"
            folder.mkdir(mode=0o700, parents=True)
            (stage / "index.theme").write_text(f"[Icon Theme]\nName={theme}\nInherits=Adwaita\n")
            for name, aliases in ALSO.items():
                renderer.write(folder / name, name, theme)
                for alias in aliases.split():
                    os.link(folder / name, folder / alias)
            stage.rename(target)
    pointer = target / "cursors/default"
    if not pointer.is_file() or pointer.is_symlink():
        raise ValueError("Incomplete session cursor")
    return pointer
