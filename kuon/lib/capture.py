"""One interactive capture. Anonymous screen buffers, private temporary exports."""

from contextlib import ExitStack
from datetime import datetime
import json
import os
from pathlib import Path
import signal
import struct
import subprocess
import sys
import tempfile
import time

import gi

gi.require_version("GdkPixbuf", "2.0")
gi.require_version("GioUnix", "2.0")
from gi.repository import GdkPixbuf, GioUnix, GLib

NIRI = os.environ.get("KUON_NIRI", "/usr/bin/niri")
PNG = b"\x89PNG\r\n\x1a\n"
END = b"\x00\x00\x00\x00IEND\xaeB\x60\x82"
ERRORS = (OSError, ValueError, GLib.Error, subprocess.SubprocessError)


def niri(*args):
    result = subprocess.run([NIRI, "msg", "-j", *args], capture_output=True, timeout=4, check=True)
    return json.loads(result.stdout)


def pictures():
    root = GLib.get_user_special_dir(GLib.UserDirectory.DIRECTORY_PICTURES)
    return (Path(root) if root and Path(root).is_absolute() else Path.home() / "Pictures") / "Screenshots"


def save(directory, data):
    directory.mkdir(mode=0o700, parents=True, exist_ok=True)
    # Never replace another screenshot or follow a pre-existing filename.
    name = datetime.now().strftime("KUON-%Y-%m-%d-%H%M%S-%f.png")
    path = directory / name
    with path.open("xb") as stream:
        try:
            stream.write(data)
            stream.flush()
        except OSError:
            path.unlink(missing_ok=True)
            raise


def copy(data):
    # wl-copy owns only the chosen PNG until the clipboard changes. Detach
    # its descriptors so it cannot keep the capture process or IPC alive.
    subprocess.run(["/usr/bin/wl-copy", "--type", "image/png"], input=data,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True, timeout=5)


def freeze(resources, outputs):
    frames = {}
    # Each output keeps its own native density and orientation. No giant
    # virtual-desktop bitmap, padding or dependence on global offsets.
    for name, output in outputs.items():
        logical = output.get("logical")
        if not logical:
            continue
        # Anonymous memory, gone even on a shell crash. Qt opens the fd while
        # its owning child is alive, without caching the image after close.
        file = resources.enter_context(os.fdopen(os.memfd_create("kuon-frame"), "w+b"))
        try:
            subprocess.run(["/usr/bin/grim", "-l", "1", "-s", str(logical["scale"]),
                            "-o", name, "-"], stdout=file, stderr=subprocess.DEVNULL, check=True, timeout=6)
            file.seek(0)
            header = file.read(24)
            if not header.startswith(PNG) or len(header) != 24:
                continue
            width, height = struct.unpack(">II", header[16:24])
            path = Path(f"/proc/{os.getpid()}/fd/{file.fileno()}")
            frames[name] = dict(uri=path.as_uri(), width=width, height=height, fd=file.fileno())
        except ERRORS:
            continue
    return frames


def render(folder, frame, box, annotated):
    if not (isinstance(box, list) and len(box) == 4 and all(type(n) is int for n in box)):
        raise ValueError("Invalid selection")
    x, y, w, h = box
    if min(x, y) < 0 or min(w, h) < 1 or x + w > frame["width"] or y + h > frame["height"]:
        raise ValueError("Selection outside output")
    path = Path(f'/proc/self/fd/{frame["fd"]}')
    if not annotated and w == frame["width"] and h == frame["height"]:
        return path.read_bytes()
    # Crop the actual source pixels. Only the separate transparent ink layer
    # can need resampling, even on fractional-scale or rotated monitors.
    # Use a stream: some GdkPixbuf decoders canonicalize a procfs path to
    # the anonymous descriptor's synthetic name, which cannot be reopened.
    with path.open("rb") as source:
        stream = GioUnix.InputStream.new(source.fileno(), False)
        image = GdkPixbuf.Pixbuf.new_from_stream(stream, None).new_subpixbuf(x, y, w, h)
    if annotated:
        ink = GdkPixbuf.Pixbuf.new_from_file(str(folder / "ink.png"))
        ink.composite(image, 0, 0, w, h, 0, 0, w / ink.get_width(), h / ink.get_height(),
                      GdkPixbuf.InterpType.BILINEAR, 255)
    return image.save_to_bufferv("png", ["compression"], ["3"])[1]


def window_capture(folder, window, to_file):
    # Niri always copies a window. Never use that action to make a preview:
    # wait for explicit confirmation and keep the original window ID.
    if not window or not any(w["id"] == window["id"] for w in niri("windows")):
        raise ValueError("Window closed")
    args = ["action", "screenshot-window", "--id", str(window["id"]),
            "--write-to-disk", "true" if to_file else "false"]
    path = folder / "window.png"
    if to_file:
        path.unlink(missing_ok=True)
        args.extend(["--path", str(path)])
    subprocess.run([NIRI, "msg", *args], check=True, capture_output=True, timeout=4)
    if to_file:
        # Niri encodes asynchronously. Check only the temporary target for
        # this explicit save, with a deadline, before publishing a complete PNG.
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            if path.exists() and path.stat().st_size >= len(END):
                with path.open("rb") as stream:
                    stream.seek(-len(END), os.SEEK_END)
                    if stream.read() == END:
                        save(pictures(), path.read_bytes())
                        return
            time.sleep(.04)
        raise ValueError("Window capture failed")


def send(**reply):
    print(json.dumps(reply), flush=True)


def session(folder, resources):
    try:
        window = niri("focused-window")
    except ERRORS:
        window = None
    frames = freeze(resources, niri("outputs")) if os.access("/usr/bin/grim", os.X_OK) else {}
    directory = pictures()
    location = "~/" + str(directory.relative_to(Path.home())) if directory.is_relative_to(Path.home()) else str(directory)
    title = (window["title"] or window["app_id"] or "Niri") if window else ""
    send(frames=frames, window=" ".join(title.split())[:200],
         ink=str(folder / "ink.png"), directory=location, clipboard=os.access("/usr/bin/wl-copy", os.X_OK),
         error="" if frames else "backend")
    for line in sys.stdin:
        try:
            request = json.loads(line)
            action = request.get("action")
            if action not in ("copy", "save"):
                return
            if request.get("window"):
                window_capture(folder, window, action == "save")
            else:
                frame = frames.get(request.get("output"))
                if not frame:
                    raise ValueError("Missing output")
                data = render(folder, frame, request.get("box"), request.get("annotated"))
                if action == "save":
                    save(pictures(), data)
                else:
                    copy(data)
            send(done=True)
            return
        except ERRORS:
            send(error="export")


def stop(*_):
    raise SystemExit(0)


if __name__ == "__main__":
    os.umask(0o077)
    signal.signal(signal.SIGTERM, stop)
    try:
        with ExitStack() as resources:
            private = resources.enter_context(tempfile.TemporaryDirectory(
                dir=os.environ["XDG_RUNTIME_DIR"], prefix="kuon-capture-"))
            session(Path(private), resources)
    except ERRORS:
        send(error="backend")
