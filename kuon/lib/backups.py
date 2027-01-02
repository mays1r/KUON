"""Checked snapshots and transactional restore. Local operations never call GitHub."""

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
import cursors
import desktop
import devices
import github_profile as github
import display
import personal
import plugins
import styles
import wallpapers
import portable
import runtime
from transaction import safe_directory

# Do not collect arbitrary files from ~/.config/kuon or follow its links.
LIMITS = {styles.FILE: styles.LIMIT, wallpapers.FILE: wallpapers.LIMIT,
          "settings.json": 65536, "desktop.json": 65536, "personal.json": 8192,
          "interface.json": 4096, "outputs.json": 65536, "win.json": 128, "workspaces.json": 128,
          "sensors.json": plugins.LIMIT, "plugins.json": plugins.LIMIT, "extensions.json": plugins.LIMIT, "panel.json": 128}
INDEX = "profile.json"
HEADER = {"project": "KUON", "format": 1}
MAX_TOTAL = 1024 ** 3
MAX_FILES = 512
HEX = re.compile(r"[a-f0-9]{64}")
NAME = re.compile(r"KUON-[0-9]{8}-[0-9]{6}-(manual|before|import|settings|wallpaper|portable|preset)-[a-f0-9]{8}\.zip")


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
    if name == portable.NAME:
        return 65536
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
    if wallpapers.FILE in data:
        wallpapers.validate(data[wallpapers.FILE], files)
    if styles.FILE in data:
        styles.validate(data[styles.FILE])
    if "sensors.json" in data:
        plugins.sensor_record(data["sensors.json"])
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
    if portable.NAME in files:
        value = decode(read(folder / portable.NAME, limit(portable.NAME)))
        if "preset" in value:
            kind = "preset"
        elif kind == "import":
            kind = "portable"
        else:
            kind = "wallpaper" if "wallpaper" in value else "settings"
    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    target = directory / f"KUON-{stamp}-{kind}-{secrets.token_hex(4)}.zip"
    fd = os.open(target, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_CLOEXEC, 0o600)
    try:
        with os.fdopen(fd, "wb") as out:
            with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_STORED, allowZip64=False) as archive:
                version = 2 if portable.NAME in files else 1
                archive.writestr(INDEX, json.dumps(dict(HEADER, files=files, format=version), sort_keys=True))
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


def unpack(path, stage, *, portable_only=False):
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
                    and type(index["format"]) is int and index["format"] in (1, 2) and index["project"] == "KUON")
            v2 = index["format"] == 2
            require(v2 or not portable_only, "remote")
            hashes = index["files"]
            require(isinstance(hashes, dict) and hashes.keys() == set(archive.namelist()) - {INDEX})
            if v2:
                require(portable.NAME in hashes and len(hashes) <= 2
                        and all(n == portable.NAME or n.startswith("wallpapers/") for n in hashes))
            else:
                require("settings.json" in hashes and portable.NAME not in hashes)
            (stage / "wallpapers").mkdir(mode=0o700)
            for name, checksum in hashes.items():
                raw = archive.read(name)
                require(digest(raw) == checksum)
                with (stage / name).open("xb") as output:
                    output.write(raw)
    if v2:
        value = portable.validate(decode(read(stage / portable.NAME, limit(portable.NAME))))
        if portable_only:
            require("preset" not in value and not value.get("visual", {}).get("presets"), "remote")
        image = portable.image(value)
        require(set(hashes) == ({portable.NAME, image} if image else {portable.NAME}))
        if image:
            check_image(stage, image, hashes[image])
        return hashes, value
    files, data = snapshot(stage, images=True)
    require(files == hashes)
    return files, data


def check_image(folder, name, checksum):
    require(name[11:75] == checksum)
    with opened(folder / name, personal.MAX_BYTES) as image:
        require(image.read(8).startswith(b"\xff\xd8\xff" if name.endswith(".jpg") else b"\x89PNG\r\n\x1a\n"))
    personal.validate_image(folder / name)


def prepare(folder, stage, value):
    """A portable archive always starts with freshly serialized, validated fields."""
    raw = portable.dumps(portable.validate(value))
    (stage / portable.NAME).write_bytes(raw)
    files = {portable.NAME: digest(raw)}
    name = portable.image(value)
    if name:
        safe_directory(folder / "wallpapers")
        (stage / "wallpapers").mkdir(mode=0o700)
        raw = read(folder / name, limit(name))
        (stage / name).write_bytes(raw)
        files[name] = digest(raw)
        check_image(stage, name, files[name])
    return files


def revision(current, incoming):
    return digest(json.dumps([current, incoming], sort_keys=True).encode())


def config(work, data, preview):
    profile = data["settings.json"]
    options = data.get("desktop.json", dict(desktop.DEFAULTS, windowMotion=profile["animations"]))
    state = data.get("personal.json", personal.EMPTY)
    return devices.configuration(runtime.ROOT, work, os.getenv("KUON_CONTROLS", "base"), preview,
                                 profile["animations"], state, options, styles.ring(data.get(styles.FILE)))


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


def stage_portable(stage, original, current, value, files):
    data = portable.merge(original, value)
    incoming = current.copy()
    for name, item in data.items():
        if original.get(name) != item:
            raw = portable.dumps(item)
            require(len(raw) <= LIMITS[name])
            (stage / name).write_bytes(raw)
            incoming[name] = digest(raw)
    wall = portable.image(value)
    if wall:
        incoming[wall] = files[wall]
    validate(data, incoming)
    return incoming, data


def check_config(stage, data, preview):
    # Only locally generated KDL is ever fed to Niri.
    candidate = config(stage, data, preview)
    runtime.checked([runtime.executable("niri"), "validate", "--config", candidate])


def connection(folder):
    # Device-local link only. A missing or damaged link cannot break local ZIPs.
    try:
        link = decode(read(folder / "github.json", 512))
        if (isinstance(link, dict) and link.keys() == {"repo", "id"}
                and type(link["id"]) is int and link["id"] > 0 and github.name(link["repo"])):
            return link
    except (OSError, ValueError, RecursionError, Refused, github.Error):
        pass
    return None


def remote(folder, store, args, stage):
    action, *values = args
    path = folder / "github.json"
    if action == "link" and len(values) == 1:
        require(not connection(folder), "conflict")
        link, _ = github.identify(github.name(values[0]))
        personal.atomic(path, link)
        return {}
    if action == "unlink" and not values:
        require(not path.is_symlink())
        path.unlink(missing_ok=True)
        return {}
    require(action in ("push", "pull") and len(values) in (2, 4) and values[1] in ("settings", "wallpaper"))
    link = connection(folder)
    require(link and link["repo"] == values[0], "conflict")
    include = values[1] == "wallpaper"
    confirm = len(values) == 4
    current, original = snapshot(folder, images=confirm and action == "pull")
    local = portable.collect(original, include, local=False)
    verified, branch = github.identify(link["repo"], link["id"])
    require(verified == link, "conflict")
    sha, raw = github.fetch(link["repo"])
    remote_value = None
    if raw is not None:
        path = stage / github.FILE
        path.write_bytes(raw)
        del raw
        files, remote_value = unpack(path, stage, portable_only=True)
    require(action == "push" or remote_value, "missing")
    # Bind confirmation to operation, exact repository, branch, blob, opt-in
    # and local revision. A second device cannot silently overwrite a review.
    token = revision(current, [action, link, branch, sha, include])
    if confirm:
        require(values[2] == "--confirm" and values[3] == token, "conflict")
    if action == "push":
        chosen = local
        outgoing = stage / "outgoing"
        outgoing.mkdir(mode=0o700)
        send = prepare(folder, outgoing, chosen)
        if confirm:
            archive = pack(outgoing, send, stage, "manual")
            require(snapshot(folder)[0] == current, "changed")
            github.save(link, branch, sha, read(archive, github.MAX_ARCHIVE))
            return {}
        previous = remote_value
    else:
        chosen = remote_value.copy()
        if not include:
            chosen.pop("wallpaper", None)
        restored = chosen.copy()
        if "visual" in restored:
            library = original.get(styles.FILE, styles.EMPTY)["presets"]
            restored["visual"] = dict(restored["visual"], presets=library)
        incoming, data = stage_portable(stage, original, current, restored, files)
        check_config(stage, data, False)
        if confirm:
            return restore(folder, store, stage, False, original, current, data, incoming)
        previous = portable.collect(original, "wallpaper" in chosen, local=False)
    return dict(review=dict(remote=action, repo=link["repo"], token=token, sha=sha, scope=values[1],
                            hadWallpaper=bool(remote_value and "wallpaper" in remote_value),
                            values=portable.preview(chosen), differences=portable.differences(previous, chosen),
                            changes=portable.changes(previous, chosen) if previous else []))


def operation(folder, store, home, preview, args, stage):
    action, *values = args
    if action in ("link", "unlink", "push", "pull"):
        require(not preview, "preview")
        return remote(folder, store, args, stage)
    if action == "list" and not values:
        return {}
    if action == "create" and len(values) == 2 and values[0] == "preset":
        rows = styles.read(folder / "settings.json")["presets"]
        item = next((x for x in rows if x["name"] == values[1]), None)
        require(item is not None)
        files = prepare(folder, stage, dict(version=1, preset=item))
        return dict(saved=str(pack(stage, files, store, "preset")))
    if action == "create" and values in ([], ["settings"], ["wallpaper"], ["full"]):
        full = values == ["full"]
        files, data = snapshot(folder, images=full)
        if not full:
            files = prepare(folder, stage, portable.collect(data, values == ["wallpaper"]))
        return dict(saved=str(pack(folder if full else stage, files, store, "manual")))
    require(action in ("inspect", "export", "import", "restore") and values)
    source = Path(values[0])
    require(source.is_absolute() and source.suffix.lower() == ".zip")
    local = source.parent == store and bool(NAME.fullmatch(source.name))
    files, contents = unpack(source, stage)
    if action == "export" and len(values) == 2:
        target = Path(values[1])
        require(local and target.is_absolute() and target.is_dir() and not target.is_symlink())
        dest = target.resolve(strict=True)
        require(not dest.is_relative_to(folder.resolve()) and not dest.is_relative_to(store.resolve()))
        require(not preview or dest.is_relative_to(home.resolve()), "preview")
        return dict(exported=str(pack(stage, files, dest, "manual")))
    current, original = snapshot(folder, images=action == "restore")
    token = revision(current, files)
    partial = portable.NAME in files
    if partial:
        incoming, data = stage_portable(stage, original, current, contents, files)
        before = portable.collect(original, "wallpaper" in contents)
        after = portable.collect(data, "wallpaper" in contents)
    else:
        incoming, data = files.copy(), contents
        before, after = portable.collect(original, True), portable.collect(data, True)
    check_config(stage, data, preview)
    skip_win = (not partial and data.get("win.json", {}).get("mode") == "gestures"
                and (preview or desktop.win_mode(folder / "settings.json") != "gestures"))
    if action == "inspect" and len(values) == 1:
        imported_name = data[styles.FILE]["presets"][-1]["name"] if partial and "preset" in contents else ""
        changes = portable.changes(before, after)
        if not partial and portable.local_options(original) != portable.local_options(data):
            changes.append("local")
        return dict(review=dict(path=str(source), preset=imported_name, local=local, partial=partial, token=token,
                                theme=contents["preset"]["style"] if imported_name else None,
                                settings=len(files.keys() & LIMITS.keys()) + int(partial),
                                images=sum(name.startswith("wallpapers/") for name in files), skipWin=skip_win,
                                startup=[] if partial else data.get("desktop.json", {}).get("startup", []),
                                language=data["settings.json"]["language"], changes=changes, values=portable.preview(after),
                                differences=portable.differences(before, after)))
    require(len(values) == 3 and values[1] == "--confirm" and values[2] == token, "changed")
    if action == "import":
        return dict(saved=str(pack(stage, files, store, "import")))
    require(action == "restore")
    if skip_win:
        incoming.pop("win.json")
    result = restore(folder, store, stage, preview, original, current, data, incoming)
    if partial and "preset" in contents:
        result["addedPreset"] = data[styles.FILE]["presets"][-1]["name"]
    return result


def restore(folder, store, stage, preview, original, current, data, incoming):
    # Retaining newer wallpapers must not leave the profile too large to back up.
    retained = current.keys() - LIMITS.keys() - incoming.keys()
    if "win.json" not in incoming and "win.json" in current:
        retained.add("win.json")
    size = sum(((folder if current.get(name) == incoming[name] else stage) / name).stat().st_size
               for name in incoming)
    size += sum((folder / name).stat().st_size for name in retained)
    require(len(incoming) + len(retained) <= MAX_FILES and size <= MAX_TOTAL, "size")
    incoming.update({name: current[name] for name in retained})
    undo = pack(folder, current, store, "before")
    require(snapshot(folder)[0] == current, "changed")
    reload = None
    if os.getenv("NIRI_SOCKET") and os.getenv("KUON_WORK"):
        work = Path(os.environ["KUON_WORK"])
        cursors.ensure(work, data.get("personal.json", {}).get("cursor"))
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
        if args[0] in ("create", "import", "restore") or (args[0] == "pull" and "--confirm" in args):
            store.mkdir(mode=0o700, exist_ok=True)
    fd = os.open(folder, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    try:
        fcntl.flock(fd, fcntl.LOCK_NB | fcntl.LOCK_EX)
        with tempfile.TemporaryDirectory(prefix=".kuon-profile-", dir=folder.parent) as temp:
            result = operation(folder, store, home, preview, args, Path(temp))
        return dict(result, items=catalog(store), folder=str(store), home=home.as_uri(),
                    repo=(connection(folder) or {}).get("repo", "") if not preview else "")
    finally:
        os.close(fd)


def result(args):
    try:
        return dict(run(args), ok=True)
    except (Refused, github.Error) as exc:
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
