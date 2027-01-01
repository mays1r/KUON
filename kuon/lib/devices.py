"""KUON input choices. Read system descriptions, never open input devices."""

import base64
import ctypes as c
import hashlib
import json
import os
from pathlib import Path
import re
import socket
import struct
import tempfile
import time
import zlib

import cursors
import desktop
import runtime

NAME = re.compile(r"[A-Za-z0-9_.+-][A-Za-z0-9_.+ -]{0,95}")
SIZES = cursors.SIZES


def touchpad(udev=Path("/run/udev/data")):
    for entry in udev.glob("c13:*"):
        try:
            if "E:ID_INPUT_TOUCHPAD=1" in entry.read_text(errors="replace").splitlines():
                return True
        except OSError:
            continue
    return False


def themes():
    home = Path.home()
    paths = [Path(s).expanduser() for s in os.getenv("XCURSOR_PATH", "").split(":") if s]
    paths += [Path(os.getenv("XDG_DATA_HOME", home / ".local/share")) / "icons",
              home / ".local/share/icons", home / ".icons", Path("/usr/local/share/icons"),
              Path("/usr/share/icons"), Path("/usr/share/pixmaps")]
    result = {}
    for root in dict.fromkeys(paths):
        if not root.is_absolute():
            continue
        try:
            folders = sorted(root.iterdir())
        except OSError:
            continue
        for folder in folders:
            if not NAME.fullmatch(folder.name) or folder.name in result:
                continue
            for pointer in ("left_ptr", "default", "arrow"):
                icon = folder / "cursors" / pointer
                if icon.is_file():
                    result[folder.name] = icon
                    break
    return {k: v for k, v in result.items() if k not in cursors.VARIANTS}


class CursorImage(c.Structure):
    _fields_ = [(key, c.c_uint32) for key in ("version", "size", "width", "height", "xhot", "yhot", "delay")]
    _fields_.append(("pixels", c.POINTER(c.c_uint32)))


def preview(icon, size):
    """Load one real Xcursor frame at the nearest available size for QML."""
    lib = c.CDLL("libXcursor.so.1")
    load = lib.XcursorFilenameLoadImage
    load.argtypes, load.restype = [c.c_char_p, c.c_int], c.POINTER(CursorImage)
    destroy = lib.XcursorImageDestroy
    destroy.argtypes, destroy.restype = [c.POINTER(CursorImage)], None
    image = load(os.fsencode(icon), size)
    if not image:
        raise ValueError("Unsupported cursor")
    try:
        data = image.contents
        w, h = data.width, data.height
        if not (1 <= w <= 512 and 1 <= h <= 512):
            raise ValueError("Invalid cursor size")
        rgba = bytearray()
        for row in range(h):
            rgba.append(0)
            for col in range(w):
                p = data.pixels[row * w + col]
                a = p >> 24
                rgba.extend(min(255, ((p >> shift) & 255) * 255 // max(1, a)) for shift in (16, 8, 0))
                rgba.append(a)

        def chunk(kind, value):
            return (struct.pack(">I", len(value)) + kind + value +
                    struct.pack(">I", zlib.crc32(kind + value)))
        png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
               + chunk(b"IDAT", zlib.compress(bytes(rgba))) + chunk(b"IEND", b""))
        return "data:image/png;base64," + base64.b64encode(png).decode("ascii")
    finally:
        destroy(image)


def samples(work, theme, size):
    """Decode precisely the frames that would be used. Preview never installs."""
    if theme in cursors.VARIANTS:
        renderer = cursors.Renderer()
        with tempfile.TemporaryDirectory(dir=work) as temp:
            frames = []
            for name in cursors.SAMPLES:
                path = Path(temp) / name
                renderer.write(path, name, theme, (size,))
                frames.append(preview(path, size))
            return frames
    pointer = themes()[theme]
    frames = [preview(pointer, size)]
    for name in cursors.SAMPLES[1:]:
        for key in [name, *cursors.ALSO[name].split()]:
            path = pointer.parent / key
            if path.is_file():
                try:
                    frames.append(preview(path, size))
                    break
                except (OSError, ValueError):
                    continue
    return frames


def check(key, value):
    if key not in ("mouse", "touchpad", "cursor"):
        raise ValueError("Unknown device")
    if value is None:
        return
    if key == "cursor":
        if (not isinstance(value, dict) or set(value) != {"theme", "size"}
                or type(value["size"]) is not int or value["size"] not in SIZES
                or not isinstance(value["theme"], str) or not NAME.fullmatch(value["theme"])
                or value["theme"] in (".", "..")):
            raise ValueError("Invalid cursor")
    elif (not isinstance(value, dict) or set(value) != {"speed", "adaptive"}
          or type(value["speed"]) is not int or abs(value["speed"]) > 100
          or type(value["adaptive"]) is not bool):
        raise ValueError("Invalid pointer configuration")


def configuration(root, work, mode, nested, motion, state, options=None, ring=None):
    if options is not None:
        motion = options["windowMotion"]
    cfg = ("preview" if motion else "preview-reduced") if nested else ("config" if motion else "reduced")
    base = runtime.config_path(root, cfg, mode)
    custom = desktop.NIRI - {"windowMotion", "tap", "mouseNatural", "padNatural"}
    if options and (ring is not None or any(options[k] != desktop.DEFAULTS[k] for k in custom)):
        base = materialize(work, desktop.render(root, mode, nested, options, ring).encode())
    lines = [f'include {json.dumps(str(base), ensure_ascii=False)}']
    pointers = []
    prefs = options or desktop.DEFAULTS
    for key in ("mouse", "touchpad", "cursor"):
        v = state[key]
        check(key, v)
        if key == "cursor":
            if v:
                lines.append(f'cursor {{ xcursor-theme "{v["theme"]}"; xcursor-size {v["size"]}; }}')
            continue
        # Niri replaces each complete device block across includes. Preserve
        # scrolling, tap and disable-while-typing alongside acceleration.
        pad = key == "touchpad"
        natural = prefs["padNatural" if pad else "mouseNatural"]
        if not v and natural == pad and (not pad or prefs["tap"]):
            continue
        fields = []
        if v:
            profile = "adaptive" if v["adaptive"] else "flat"
            fields.extend([f'accel-speed {v["speed"]/100:.2f}', f'accel-profile "{profile}"'])
        if natural:
            fields.append("natural-scroll")
        if pad:
            if prefs["tap"]:
                fields.append("tap")
            fields.append("dwt")
        pointers.append(f"    {key} {{ {'; '.join(fields)}; }}")
    if pointers:
        lines.extend(["input {", *pointers, "}"])
    if len(lines) == 1:
        return base
    return materialize(work, ("\n".join(lines) + "\n").encode())


def materialize(work, raw):
    # New path for every distinct candidate. Never edit a file Niri is watching.
    path = work / ("input-" + hashlib.sha256(raw).hexdigest() + ".kdl")
    if path.is_symlink():
        raise ValueError("Unexpected link")
    if not path.exists():
        with tempfile.NamedTemporaryFile(dir=work) as out:
            out.write(raw)
            out.flush()
            os.fsync(out.fileno())
            try:
                os.link(out.name, path)
            except FileExistsError:
                if path.is_symlink():
                    raise ValueError("Unexpected link")
    if path.read_bytes() != raw:
        raise ValueError("Configuration changed")
    return path


def reload_config(path):
    """Wait for the compositor to acknowledge the actual reload, not just IPC receipt."""
    def connect(sock, request):
        sock.settimeout(4)
        sock.connect(os.environ["NIRI_SOCKET"])
        sock.sendall(json.dumps(request).encode() + b"\n")
        stream = sock.makefile("rb")
        if "Ok" not in json.loads(stream.readline()):
            stream.close()
            raise ValueError("Niri refused request")
        return stream

    def next_config(events):
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            event = json.loads(events.readline())
            if "ConfigLoaded" in event:
                return not event["ConfigLoaded"]["failed"]
        raise TimeoutError("No ConfigLoaded reply")

    with socket.socket(socket.AF_UNIX) as watch, connect(watch, "EventStream") as events:
        next_config(events)  # initial snapshot
        with socket.socket(socket.AF_UNIX) as cmd:
            connect(cmd, {"Action": {"LoadConfigFile": {"path": str(path)}}}).close()
        if not next_config(events):
            raise ValueError("Niri rejected configuration")
