"""Local KUON profile snapshots. No directory dumps, shell commands or remote storage."""

import contextlib
import datetime
import errno
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import signal
import stat
import struct
import subprocess
import sys
import tempfile
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parent))
import desktop
import devices
import display
import personal
import plugins
import runtime
from transaction import safe_directory

# Do not collect arbitrary files from ~/.config/kuon or follow its links.
LIMITS = {"settings.json": 65536, "desktop.json": 65536, "personal.json": 8192,
          "interface.json": 4096, "outputs.json": 65536, "win.json": 128, "workspaces.json": 128,
          "plugins.json": plugins.LIMIT, "extensions.json": plugins.LIMIT, "panel.json": 128}
INDEX = "profile.json"
HEADER = {"project": "KUON", "format": 1}
MAX_TOTAL = 1024 ** 3
MAX_FILES = 512
HEX = re.compile(r"[a-f0-9]{64}")
NAME = re.compile(r"KUON-[0-9]{8}-[0-9]{6}-(manual|before|import)-[a-f0-9]{8}\.zip")


class Refused(Exception):
    """Only stable reason codes cross the IPC boundary."""


def require(ok, reason="invalid"):
    if not ok:
        raise Refused(reason)


def unique(pairs):
    data = dict(pairs)
    require(len(data) == len(pairs))
    return data


def decode(raw):
    return json.loads(raw.decode("utf-8"), object_pairs_hook=unique)


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def limit(name):
    if name in LIMITS:
        return LIMITS[name]
    require(name.startswith("wallpapers/") and personal.CUSTOM.fullmatch(name[11:]))
    return personal.MAX_BYTES


@contextlib.contextmanager
def opened(path, cap):
    fd = os.open(path, os.O_RDONLY | os.O_CLOEXEC | os.O_NOFOLLOW | os.O_NONBLOCK)
    with os.fdopen(fd, "rb") as source:
        info = os.fstat(fd)
        require(stat.S_ISREG(info.st_mode) and 0 < info.st_size <= cap)
        yield source


def read(path, cap):
    with opened(path, cap) as source:
        raw = source.read(cap + 1)
    require(0 < len(raw) <= cap)
    return raw


def outputs(data):
    require(isinstance(data, dict) and data.keys() == {"version", "outputs"}
            and type(data["version"]) is int and data["version"] == 1
            and isinstance(data["outputs"], dict) and len(data["outputs"]) <= 64)
    for key, item in data["outputs"].items():
        require(HEX.fullmatch(key) and isinstance(item, dict) and item.keys() == {"rotation", "mode", "scale"})
        require(isinstance(item["mode"], list) and len(item["mode"]) == 3
                and all(type(n) is int and 0 < n <= 2**31 - 1 for n in item["mode"])
                and item["rotation"] in display.ROTATIONS + ("Flipped", "Flipped90", "Flipped180", "Flipped270")
                and type(item["scale"]) in (int, float) and 0.25 <= item["scale"] <= 8)


def validate(data, files):
    profile = runtime.validate_profile(data["settings.json"])
    require(all(map(desktop.desktop_id, profile["favorites"] or [])))
    if "desktop.json" in data:
        desktop.validate(data["desktop.json"])
    state = personal.validate(data.get("personal.json", personal.EMPTY))
    if state["imported"]:
        require("wallpapers/" + state["imported"] in files)
    if "interface.json" in data:
        desktop.check_interface(data["interface.json"])
    if "panel.json" in data:
        desktop.check_panel(data["panel.json"])
    if "extensions.json" in data:
        plugins.entries(data["extensions.json"], archive=True)
    if "plugins.json" in data:
        old = plugins.entries(data["plugins.json"], archive=True)
        require(all(key in ("system", "network") and item["position"] in ("left", "right")
                    for key, item in old.items()))
    if "workspaces.json" in data:
        # Preserve the retired 0.2.2 choice for rollback, without applying it.
        require(data["workspaces.json"] in ({"style": "icons"}, {"style": "numbers"}))
    if "win.json" in data:
        require(data["win.json"] in [{"mode": v} for v in desktop.WIN_MODES])
    if "outputs.json" in data:
        outputs(data["outputs.json"])


def snapshot(folder, images=False):
    safe_directory(folder)
    walls = folder / "wallpapers"
    safe_directory(walls)
    names = [name for name in LIMITS if (folder / name).exists() or (folder / name).is_symlink()]
    if walls.is_dir():
        names += ["wallpapers/" + p.name for p in walls.iterdir() if personal.CUSTOM.fullmatch(p.name)]
    require("settings.json" in names)
    require(len(names) <= MAX_FILES, "size")
    files, data, size = {}, {}, 0
    for name in sorted(names):
        raw = read(folder / name, limit(name))
        size += len(raw)
        require(size <= MAX_TOTAL, "size")
        files[name] = digest(raw)
        if name in LIMITS:
            data[name] = decode(raw)
        else:
            require(name[11:75] == files[name])
            require(raw.startswith(b"\xff\xd8\xff" if name.endswith(".jpg") else b"\x89PNG\r\n\x1a\n"))
            if images:
                personal.validate_image(folder / name)
    validate(data, files)
    return files, data


def pack(folder, files, directory, kind):
    """Publish a new private file, without ever replacing another export."""
    safe_directory(directory)
    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    target = directory / f"KUON-{stamp}-{kind}-{secrets.token_hex(4)}.zip"
    fd = os.open(target, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_CLOEXEC, 0o600)
    try:
        with os.fdopen(fd, "wb") as out:
            with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_STORED, allowZip64=False) as archive:
                archive.writestr(INDEX, json.dumps(dict(HEADER, files=files), sort_keys=True))
                for name, expected in files.items():
                    raw = read(folder / name, limit(name))
                    require(digest(raw) == expected, "changed")
                    archive.writestr(name, raw)
            out.flush()
            os.fsync(out.fileno())
    except BaseException:
        target.unlink(missing_ok=True)
        raise
    return target


def unpack(path, stage):
    """Read only our bounded, uncompressed ZIP dialect. Never use extractall()."""
    with opened(path, MAX_TOTAL + 512 * 1024) as source:
        # Bound the central directory before zipfile allocates a list of all entries.
        require(os.fstat(source.fileno()).st_size >= 22)
        source.seek(-22, os.SEEK_END)
        magic, disk, start, count, total, length, offset, comment = struct.unpack("<4s4H2IH", source.read(22))
        require(magic == b"PK\x05\x06" and disk == start == comment == 0 and count == total
                and 2 <= count <= MAX_FILES + 1 and length <= 128 * 1024
                and offset + length == source.tell() - 22)
        with zipfile.ZipFile(source) as archive:
            entries = archive.infolist()
            require(len(entries) == count and len(set(archive.namelist())) == count)
            require(sum(item.file_size for item in entries) <= MAX_TOTAL + 128 * 1024, "size")
            for item in entries:
                name = item.filename
                require(name == item.orig_filename and not item.is_dir() and not item.flag_bits
                        and not item.extra and not item.comment
                        and stat.S_IFMT(item.external_attr >> 16) in (0, stat.S_IFREG)
                        and item.compress_type == zipfile.ZIP_STORED and item.compress_size == item.file_size
                        and 0 < item.file_size <= (128 * 1024 if name == INDEX else limit(name)))
            index = decode(archive.read(INDEX))
            require(isinstance(index, dict) and index.keys() == {"project", "format", "files"}
                    and type(index["format"]) is int and index == dict(HEADER, files=index["files"]))
            hashes = index["files"]
            require(isinstance(hashes, dict) and hashes.keys() == set(archive.namelist()) - {INDEX}
                    and "settings.json" in hashes)
            (stage / "wallpapers").mkdir(mode=0o700)
            for name, checksum in hashes.items():
                raw = archive.read(name)
                require(digest(raw) == checksum)
                with (stage / name).open("xb") as output:
                    output.write(raw)
    files, data = snapshot(stage, images=True)
    require(files == hashes)
    return files, data


def revision(current, incoming):
    return digest(json.dumps([current, incoming], sort_keys=True).encode())


def config(work, data, preview):
    profile = data["settings.json"]
    options = data.get("desktop.json", dict(desktop.DEFAULTS, windowMotion=profile["animations"]))
    state = data.get("personal.json", personal.EMPTY)
    return devices.configuration(runtime.ROOT, work, os.getenv("KUON_CONTROLS", "base"), preview,
                                 profile["animations"], state, options)


def replace(folder, stage, old, new, reload=None):
    """Keep a local undo set on this filesystem. Unmanaged files are never moved."""
    walls = folder / "wallpapers"
    safe_directory(walls)
    undo = stage / "previous"
    undo.mkdir(mode=0o700)
    written, made_walls = [], False
    for name in LIMITS:
        if old.get(name) != new.get(name) and name in old:
            os.link(folder / name, undo / name, follow_symlinks=False)
    signals = signal.pthread_sigmask(signal.SIG_BLOCK, {signal.SIGTERM, signal.SIGHUP, signal.SIGINT})
    try:
        # Images are content-addressed. Keep existing images, including newer imports.
        for name in sorted(set(new) - LIMITS.keys() - old.keys()):
            if not walls.exists():
                walls.mkdir(mode=0o700)
                made_walls = True
            os.link(stage / name, folder / name)
            written.append(name)
        for name in LIMITS:
            if old.get(name) == new.get(name):
                continue
            path = folder / name
            if name in old:
                require(digest(read(path, LIMITS[name])) == old[name], "changed")
            else:
                require(not path.exists() and not path.is_symlink(), "changed")
            if name in new:
                os.replace(stage / name, path)
            else:
                path.unlink()
            written.append(name)
        if reload:
            reload()
    except BaseException:
        failed = False
        for name in reversed(written):
            try:
                if name in old:
                    os.replace(undo / name, folder / name)
                else:
                    (folder / name).unlink(missing_ok=True)
            except OSError:
                failed = True
        if made_walls:
            with contextlib.suppress(OSError):
                walls.rmdir()
        if failed:
            raise Refused("recovery")
        raise
    finally:
        signal.pthread_sigmask(signal.SIG_SETMASK, signals)


def catalog(directory):
    result = []
    if directory.exists():
        for item in directory.iterdir():
            match = NAME.fullmatch(item.name)
            if match:
                info = item.lstat()
                if stat.S_ISREG(info.st_mode):
                    result.append(dict(path=str(item), kind=match[1], time=int(info.st_mtime * 1000),
                                       size=info.st_size))
    return sorted(result, key=lambda row: (row["time"], row["path"]), reverse=True)


def operation(folder, store, home, preview, args, stage):
    action, *values = args
    if action == "list" and not values:
        return {}
    if action == "create" and not values:
        files, _ = snapshot(folder, images=True)
        return dict(saved=str(pack(folder, files, store, "manual")))
    require(action in ("inspect", "export", "import", "restore") and values)
    source = Path(values[0])
    require(source.is_absolute() and source.suffix.lower() == ".zip")
    local = source.parent == store and bool(NAME.fullmatch(source.name))
    incoming, data = unpack(source, stage)
    if action == "export" and len(values) == 2:
        target = Path(values[1])
        require(local and target.is_absolute() and target.is_dir() and not target.is_symlink())
        dest = target.resolve(strict=True)
        require(not dest.is_relative_to(folder.resolve()) and not dest.is_relative_to(store.resolve()))
        require(not preview or dest.is_relative_to(home.resolve()), "preview")
        return dict(exported=str(pack(stage, incoming, dest, "manual")))
    # Validate derived KDL with the session's Niri. No KDL, programs or commands
    # are taken from the archive, even when restoring shortcuts or startup IDs.
    candidate = config(stage, data, preview)
    runtime.checked([runtime.executable("niri"), "validate", "--config", candidate])
    current, original = snapshot(folder, images=action == "restore")
    token = revision(current, incoming)
    skip_win = (data.get("win.json", {}).get("mode") == "gestures"
                and (preview or desktop.win_mode(folder / "settings.json") != "gestures"))
    if action == "inspect" and len(values) == 1:
        return dict(review=dict(path=str(source), local=local, token=token, settings=len(incoming.keys() & LIMITS.keys()),
                                images=len(incoming.keys() - LIMITS.keys()), skipWin=skip_win,
                                startup=data.get("desktop.json", {}).get("startup", []),
                                language=data["settings.json"]["language"]))
    require(len(values) == 3 and values[1] == "--confirm" and values[2] == token, "changed")
    if action == "import":
        return dict(saved=str(pack(stage, incoming, store, "import")))
    require(action == "restore")
    # Consent is local. A backup can turn access off, never silently turn it on.
    if skip_win:
        incoming.pop("win.json")
    # Retaining newer wallpapers must not leave the profile too large to back up.
    retained = current.keys() - LIMITS.keys() - incoming.keys()
    if "win.json" not in incoming and "win.json" in current:
        retained.add("win.json")
    size = sum((stage / name).stat().st_size for name in incoming)
    size += sum((folder / name).stat().st_size for name in retained)
    require(len(incoming) + len(retained) <= MAX_FILES and size <= MAX_TOTAL, "size")
    incoming.update({name: current[name] for name in retained})
    undo = pack(folder, current, store, "before")
    require(snapshot(folder)[0] == current, "changed")
    reload = None
    if os.getenv("NIRI_SOCKET") and os.getenv("KUON_WORK"):
        work = Path(os.environ["KUON_WORK"])
        before = config(work, original, preview)
        after = config(work, data, preview)
        if before != after:
            def reload():
                try:
                    devices.reload_config(after)
                except Exception as exc:
                    try:
                        devices.reload_config(before)
                    except Exception:
                        raise Refused("recovery") from exc
                    raise Refused("config") from exc
    replace(folder, stage, current, incoming, reload)
    profile = folder / "settings.json"
    return dict(saved=str(undo), settings=runtime.read_profile(profile),
                desktop=desktop.presentation(profile, desktop.read(profile)),
                personal=personal.view(personal.read(folder / "personal.json"), folder))


def run(args):
    require(os.geteuid() != 0 and os.getenv("KUON_PREVIEW") in ("0", "1") and args)
    preview = os.environ["KUON_PREVIEW"] == "1"
    home = Path(os.environ["XDG_RUNTIME_DIR"]) if preview else Path.home()
    folder = home / ("config" if preview else ".config") / "kuon"
    require(home.is_absolute() and os.getenv("KUON_PROFILE") == str(folder / "settings.json"))
    safe_directory(folder)
    store = home
    for part in (("state",) if preview else (".local", "state")) + ("kuon", "backups"):
        store = store / part
        safe_directory(store)
        if args[0] in ("create", "import", "restore"):
            store.mkdir(mode=0o700, exist_ok=True)
    fd = os.open(folder, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    try:
        fcntl.flock(fd, fcntl.LOCK_NB | fcntl.LOCK_EX)
        with tempfile.TemporaryDirectory(prefix=".kuon-profile-", dir=folder.parent) as temp:
            result = operation(folder, store, home, preview, args, Path(temp))
        return dict(result, items=catalog(store), folder=str(store), home=home.as_uri())
    finally:
        os.close(fd)


def result(args):
    try:
        return dict(run(args), ok=True)
    except Refused as exc:
        return dict(ok=False, error=str(exc))
    except BlockingIOError:
        return dict(ok=False, error="busy")
    except OSError as exc:
        return dict(ok=False, error="space" if exc.errno in (errno.ENOSPC, errno.EDQUOT) else "access")
    except (ValueError, TypeError, KeyError, RecursionError, struct.error, zipfile.BadZipFile,
            zipfile.LargeZipFile, RuntimeError, EOFError, subprocess.SubprocessError):
        return dict(ok=False, error="invalid")


if __name__ == "__main__":
    os.umask(0o077)
    print(json.dumps(result(sys.argv[1:])))
