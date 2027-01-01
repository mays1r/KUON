"""Bounded local artwork collection and optional, device-local output preferences."""

import hashlib
import json
import os
from pathlib import Path
import re
import stat
import tempfile

from transaction import safe_directory

FILE = "wallpapers.json"
LIMIT = 32768
SCREEN = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,95}")
FITS = ("cover", "contain", "stretch")
WALLS = ("mist", "city", "ridge", "grid", "higan")
CUSTOM = re.compile(r"[0-9a-f]{64}\.(png|jpg)")
MAX_BYTES = 32 * 1024 * 1024


def validate_image(path):
    import gi
    gi.require_version("GdkPixbuf", "2.0")
    from gi.repository import GdkPixbuf, GLib

    try:
        info, w, h = GdkPixbuf.Pixbuf.get_file_info(str(path))
        if (not info or info.get_name() not in ("png", "jpeg") or w <= 0 or h <= 0
                or max(w, h) > 12000 or w * h > 40000000):
            raise ValueError("Unsupported or oversized image")
        GdkPixbuf.Pixbuf.new_from_file_at_scale(str(path), 512, 512, True)
    except GLib.Error as exc:
        raise ValueError("Image decoding failed") from exc


def import_wall(directory, source, *, remaining=None):
    """Keep a verified, content-addressed local copy independent of the installer."""
    path = Path(source)
    if not path.is_absolute() or path.is_symlink() or not path.is_file() or path.stat().st_size > MAX_BYTES:
        raise ValueError("Choose a local image up to 32 MiB")
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_CLOEXEC)
    with os.fdopen(fd, "rb") as src:
        if not stat.S_ISREG(os.fstat(fd).st_mode):
            raise ValueError("Choose a regular file")
        raw = src.read(MAX_BYTES + 1)
    if len(raw) > MAX_BYTES:
        raise ValueError("Image too large")
    if raw.startswith(b"\x89PNG\r\n\x1a\n"):
        suffix = ".png"
    elif raw.startswith(b"\xff\xd8\xff"):
        suffix = ".jpg"
    else:
        raise ValueError("Only JPEG and PNG are supported")
    safe_directory(directory)
    directory.mkdir(mode=0o700, exist_ok=True)
    name = hashlib.sha256(raw).hexdigest() + suffix
    target = directory / name
    if not target.exists():
        count, space = remaining if remaining is not None else budget(directory)
        if count < 1 or len(raw) > space:
            raise Full("No room in the KUON profile")
    with tempfile.NamedTemporaryFile(dir=directory, suffix=suffix, delete=False) as tmp:
        try:
            tmp.write(raw)
            tmp.flush()
            os.fsync(tmp.fileno())
            validate_image(tmp.name)
            if target.is_symlink():
                raise ValueError("Refusing linked wallpaper")
            if not target.exists():
                os.link(tmp.name, target)
            elif not target.is_file() or target.stat().st_size != len(raw) or target.read_bytes() != raw:
                raise ValueError("Existing image was modified")
        finally:
            Path(tmp.name).unlink(missing_ok=True)
    return name




class Full(ValueError):
    pass


def budget(directory):
    # Always leave enough space for every preference file in a full Profile ZIP.
    import backups
    count = backups.MAX_FILES - len(backups.LIMITS)
    space = backups.MAX_TOTAL - sum(backups.LIMITS.values())
    safe_directory(directory)
    if directory.exists():
        for path in directory.iterdir():
            if CUSTOM.fullmatch(path.name):
                count -= 1
                space -= path.lstat().st_size
    return count, space


def library(folder):
    directory = folder / "wallpapers"
    safe_directory(directory)
    if not directory.is_dir():
        return []
    ordered = []
    for path in directory.iterdir():
        if CUSTOM.fullmatch(path.name) and not path.is_symlink() and path.is_file():
            ordered.append((path.stat().st_mtime_ns, path.name))
    return [name for _, name in sorted(ordered, reverse=True)]


def import_folder(folder, source):
    """Import only directly selected, visible JPEG/PNG files. No recursive scan."""
    import backups
    location = Path(source)
    if not location.is_absolute() or location.is_symlink() or not location.is_dir():
        raise ValueError("Choose a local folder")
    directory = folder / "wallpapers"
    count, space = budget(directory)
    added, skipped = {}, 0
    with tempfile.TemporaryDirectory(dir=folder) as temp:
        stage = Path(temp)
        for path in location.iterdir():
            if path.name.startswith(".") or path.suffix.lower() not in (".jpg", ".jpeg", ".png"):
                continue
            if count <= 0 or space <= 0 or path.is_symlink() or not path.is_file():
                skipped += 1
                continue
            try:
                name = import_wall(stage / "wallpapers", path, remaining=(count, space))
            except (ValueError, FileNotFoundError, PermissionError):
                skipped += 1
                continue
            target = directory / name
            entry = "wallpapers/" + name
            if target.is_symlink() or target.exists() or entry in added:
                skipped += 1
                continue
            added[entry] = name[:64]
            count -= 1
            space -= (stage / entry).stat().st_size
        if added:
            backups.replace(folder, stage, {}, added)
    return dict(added=len(added), skipped=skipped)


def screen(name):
    if not isinstance(name, str) or not SCREEN.fullmatch(name) or name in ("constructor", "prototype"):
        raise ValueError("Invalid output name")
    return name


def frame(item):
    if (not isinstance(item, dict) or item.keys() != {"image", "fit", "dim"}
            or not isinstance(item["image"], str)
            or not (item["image"] in WALLS or CUSTOM.fullmatch(item["image"]))
            or item["fit"] not in FITS or type(item["dim"]) is not int or not 0 <= item["dim"] <= 65):
        raise ValueError("Invalid wallpaper")
    return item


def validate(data, files=None):
    if (not isinstance(data, dict) or data.keys() != {"version", "screens"}
            or type(data["version"]) is not int or data["version"] != 1
            or not isinstance(data["screens"], dict) or len(data["screens"]) > 64):
        raise ValueError("Invalid wallpaper profile")
    for output, item in data["screens"].items():
        screen(output)
        name = frame(item)["image"]
        if files is not None and name not in WALLS and "wallpapers/" + name not in files:
            raise ValueError("Missing wallpaper in backup")
    return data


def available(folder, name):
    if name in WALLS:
        return True
    if not CUSTOM.fullmatch(name):
        return False
    path = folder / "wallpapers" / name
    return (not path.parent.is_symlink() and not path.is_symlink()
            and path.is_file() and 0 < path.stat().st_size <= MAX_BYTES)


def read(profile):
    safe_directory(profile.parent)
    path = profile.with_name(FILE)
    if path.is_symlink():
        raise ValueError("Refusing linked preferences")
    if not path.exists():
        return {"version": 1, "screens": {}}
    if not path.is_file() or path.stat().st_size > LIMIT:
        raise ValueError("Invalid monitor preferences")
    return validate(json.loads(path.read_bytes()))


def presented(profile):
    try:
        screens = read(profile)["screens"]
        return {name: value for name, value in screens.items() if available(profile.parent, value["image"])}
    except (ValueError, OSError, RecursionError):
        return {}
