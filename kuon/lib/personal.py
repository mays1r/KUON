"""An optional companion to the v1 profile, which stays usable by 0.1.1."""

import fcntl
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parent))
import desktop
import cursors
import devices
import plugins
import styles
import runtime
import wallpapers
from wallpapers import WALLS, CUSTOM, MAX_BYTES, validate_image, import_wall
from transaction import safe_directory

EMPTY = dict(version=1, mouse=None, touchpad=None, cursor=None, wallpaper=None, imported="")


def validate(data):
    if (not isinstance(data, dict) or data.keys() != EMPTY.keys() or type(data["version"]) is not int
            or data["version"] != 1 or not isinstance(data["imported"], str)
            or data["imported"] and not CUSTOM.fullmatch(data["imported"])
            or data["wallpaper"] not in (*WALLS, None) and not
                (data["imported"] and data["wallpaper"] == "custom")):
        raise ValueError("Invalid KUON personalization")
    for key in ("mouse", "touchpad", "cursor"):
        devices.check(key, data[key])
    return data


def read(path):
    safe_directory(path.parent)
    if path.is_symlink():
        raise ValueError("Refusing linked preferences")
    if not path.exists():
        return EMPTY.copy()
    if not path.is_file() or path.stat().st_size > 8192:
        raise ValueError("Invalid KUON preferences")
    return validate(json.loads(path.read_bytes()))


def atomic(path, data):
    if path.is_symlink() or path.exists() and not path.is_file():
        raise ValueError("Invalid preferences path")
    with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as file:
        try:
            json.dump(data, file, ensure_ascii=False, indent=2)
            file.write("\n")
            file.flush()
            os.fsync(file.fileno())
            os.replace(file.name, path)
        finally:
            Path(file.name).unlink(missing_ok=True)


def commit(folder, changes, reload=None):
    """Small grouped preference writes share Profile's checked rollback path."""
    import backups
    safe_directory(folder)
    old, new = {}, {}
    try:
        with tempfile.TemporaryDirectory(dir=folder) as temp:
            stage = Path(temp)
            for name, item in changes.items():
                cap = backups.LIMITS[name]
                path = folder / name
                if path.exists() or path.is_symlink():
                    old[name] = backups.digest(backups.read(path, cap))
                raw = (json.dumps(item, ensure_ascii=False, indent=2) + "\n").encode()
                if len(raw) > cap:
                    raise ValueError("Preferences too large")
                new[name] = backups.digest(raw)
                with (stage / name).open("xb") as out:
                    os.fchmod(out.fileno(), 0o600)
                    out.write(raw)
                    out.flush()
                    os.fsync(out.fileno())
            backups.replace(folder, stage, old, new, reload)
    except backups.Refused as exc:
        raise ValueError("Could not commit preferences") from exc


def view(data, folder):
    result = dict(data)
    if data["imported"]:
        item = folder / "wallpapers" / data["imported"]
        if item.parent.is_symlink() or item.is_symlink() or not item.is_file():
            result["imported"] = ""
            if data["wallpaper"] == "custom":
                result["wallpaper"] = None
    return result


def configure(state, motion, options=None, ring=None):
    return devices.configuration(runtime.ROOT, Path(os.environ["KUON_WORK"]),
                                 os.environ["KUON_CONTROLS"], os.environ["KUON_PREVIEW"] == "1",
                                 motion, state, options, ring)


def apply_style(profile, request, state, original, previous):
    current = styles.read(profile)
    data = styles.change(current, request)
    if request["action"] != "apply":
        atomic(profile.with_name(styles.FILE), data)
        return previous
    look = request["style"]
    options = desktop.change(previous, "uiSpeed", look["speed"])
    for name, color in styles.SWATCHES.items():
        if look["accent"] == color:
            options = desktop.change(options, "accent", name)
    before = configure(state, original["animations"], previous, styles.ring(current))
    after = configure(state, original["animations"], options, styles.ring(data))
    runtime.checked([os.environ["KUON_NIRI"], "validate", "--config", after])

    def reload():
        if before != after:
            try:
                devices.reload_config(after)
            except Exception:
                devices.reload_config(before)
                raise
    # Existing sliders, Niri and the appearance editor share one source of
    # truth. A failed write or rejected configuration rolls back the group.
    commit(profile.parent, {styles.FILE: data, "desktop.json": options,
                            "panel.json": desktop.check_panel({"height": look["height"]})}, reload)
    return options


def apply_wall(profile, value, state, options):
    if not isinstance(value, dict) or not isinstance(value.get("output"), str):
        raise ValueError("Invalid wallpaper request")
    output = value["output"]
    if output:
        wallpapers.screen(output)
        data = wallpapers.read(profile)
        if value.keys() == {"output", "inherit"} and value["inherit"] is True:
            data["screens"].pop(output, None)
            commit(profile.parent, {wallpapers.FILE: wallpapers.validate(data)})
            return options
    item = {key: v for key, v in value.items() if key != "output"}
    if "source" in item:
        source = item.pop("source")
        if item.keys() != {"fit", "dim"} or not isinstance(source, str):
            raise ValueError("Invalid wallpaper source")
        wallpapers.frame(dict(item, image="grid"))
        item["image"] = import_wall(profile.parent / "wallpapers", source)
    name = wallpapers.frame(item)["image"]
    if not wallpapers.available(profile.parent, name):
        raise ValueError("Missing wallpaper")
    if output:
        data["screens"][output] = item
        commit(profile.parent, {wallpapers.FILE: wallpapers.validate(data)})
    else:
        if name in WALLS:
            state["wallpaper"] = name
        else:
            state.update(wallpaper="custom", imported=name)
        changes = {"personal.json": validate(state)}
        if item["fit"] != options["fit"]:
            options = desktop.change(options, "fit", item["fit"])
            changes["desktop.json"] = options
        extra = desktop.interface(profile)
        if extra["wallpaperDim"] != item["dim"]:
            extra["wallpaperDim"] = item["dim"]
            changes["interface.json"] = desktop.check_interface(extra)
        commit(profile.parent, changes)
    return options


def save(profile, key, value):
    companion = profile.with_name("personal.json")
    previous = read(companion)
    original = runtime.read_profile(profile)
    state = previous.copy()
    motion = original["animations"]
    old = options = desktop.read(profile, motion)
    settings = profile.with_name("desktop.json")
    if key in ("wall", "folder"):
        report = None
        if key == "folder":
            report = wallpapers.import_folder(profile.parent, value)
        else:
            options = apply_wall(profile, value, state, old)
        return dict(state=view(state, profile.parent), motion=motion, desktop=desktop.presentation(profile, options),
                    report=report, gallery=wallpapers.library(profile.parent))
    if key == "accent" and styles.loaded(profile)["current"] is not None:
        desktop.change(old, key, value)
        look = styles.presented(profile, old, desktop.panel_height(profile, old))["current"]
        key, value = "style", dict(action="apply", style=dict(look, accent=styles.SWATCHES[value]))
    if key == "style":
        options = apply_style(profile, value, state, original, old)
        return dict(state=view(state, profile.parent), motion=motion, desktop=desktop.presentation(profile, options))
    if key in ("plugin", "winMode", "panelHeight", "clipboard") or key in desktop.INTERFACE:
        if key == "plugin":
            commit(profile.parent, plugins.split(plugins.change(profile, value)))
        elif key == "clipboard":
            if value not in desktop.CLIPBOARD_MODES:
                raise ValueError("Invalid clipboard preference")
            atomic(profile.with_name("clipboard.json"), {"mode": value})
        elif key == "panelHeight":
            atomic(profile.with_name("panel.json"), desktop.check_panel({"height": value}))
        elif key == "winMode":
            if value not in desktop.WIN_MODES or (value == "gestures" and os.getenv("KUON_PREVIEW") != "0"):
                raise ValueError("Invalid Win gesture preference")
            atomic(profile.with_name("win.json"), {"mode": value})
        else:
            extra = desktop.check_interface(desktop.interface(profile) | {key: value})
            atomic(profile.with_name("interface.json"), extra)
        return dict(state=view(state, profile.parent), motion=motion, desktop=desktop.presentation(profile, options))
    if key in desktop.DEFAULTS:
        if key in ("tap", "padNatural") and not devices.touchpad():
            raise ValueError("No touchpad detected")
        options = desktop.change(old, key, value)
    elif key == "import":
        state["imported"] = import_wall(profile.parent / "wallpapers", value)
        state["wallpaper"] = "custom"
    elif key == "wallpaper":
        state[key] = value
        validate(state)
        if view(state, profile.parent)["wallpaper"] != value:
            raise ValueError("Missing wallpaper")
    elif key == "animations":
        if type(value) is not bool:
            raise ValueError("Invalid motion preference")
        motion = value
    else:
        devices.check(key, value)
        if key == "cursor" and value:
            icon = cursors.ensure(Path(os.environ["KUON_WORK"]), value) or devices.themes().get(value["theme"])
            if not icon:
                raise ValueError("Cursor theme is unavailable")
            devices.preview(icon, value["size"])
        if key == "touchpad" and value and not devices.touchpad():
            raise ValueError("No touchpad detected")
        state[key] = value
    validate(state)
    if key in ("wallpaper", "import"):
        atomic(companion, state)
    elif key == "animations":
        # Split the old shared motion setting only once, preserving the Niri choice.
        if not settings.exists():
            atomic(settings, options)
        if runtime.read_profile(profile) != original:
            raise ValueError("Profile changed")
        atomic(profile, dict(original, animations=motion))
    elif key in desktop.DEFAULTS and key not in desktop.NIRI:
        atomic(settings, options)
    else:
        ring = styles.ring(styles.loaded(profile))
        current = configure(previous, original["animations"], old, ring)
        candidate = configure(state, motion, options, ring)
        runtime.checked([os.environ["KUON_NIRI"], "validate", "--config", candidate])
        try:
            devices.reload_config(candidate)
            if key in desktop.NIRI:
                atomic(settings, options)
            else:
                atomic(companion, state)
        except Exception:
            try:
                devices.reload_config(current)
            except Exception as exc:
                raise RuntimeError("Could not restore Niri. Sign in again.") from exc
            raise
    return dict(state=view(state, profile.parent), motion=motion, desktop=desktop.presentation(profile, options))


def run(args):
    profile = Path(os.environ["KUON_PROFILE"])
    if os.environ.get("KUON_PREVIEW") == "1":
        if profile != Path(os.environ["XDG_RUNTIME_DIR"]) / "config/kuon/settings.json":
            raise ValueError("Invalid preview profile")
    elif profile != runtime.profile_path():
        raise ValueError("Invalid login profile")
    if args == ["load"]:
        return dict(state=view(read(profile.with_name("personal.json")), profile.parent),
                    touchpad=devices.touchpad(), desktop=desktop.presentation(profile, desktop.read(profile)))
    if args == ["gallery"]:
        return dict(gallery=wallpapers.library(profile.parent))
    if args == ["themes"]:
        return dict(themes=sorted(devices.themes()), sizes=list(devices.SIZES), variants=list(cursors.VARIANTS))
    if len(args) == 2:
        key, raw = args
        data = json.loads(raw)
        if key == "preview":
            devices.check("cursor", data)
            frames = devices.samples(Path(os.environ["KUON_WORK"]), data["theme"], data["size"])
            return dict(frames=frames, **data)
        safe_directory(profile.parent)
        fd = os.open(profile.parent, os.O_RDONLY | os.O_DIRECTORY)
        try:
            fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
            return save(profile, key, data)
        finally:
            os.close(fd)
    raise ValueError("Unknown request")


if __name__ == "__main__":
    try:
        print(json.dumps(dict(run(sys.argv[1:]), ok=True)))
    except wallpapers.Full:
        print(json.dumps(dict(ok=False, error="full")))
    except desktop.Conflict:
        print(json.dumps(dict(ok=False, error="conflict")))
    except RuntimeError as exc:
        print(json.dumps(dict(ok=False, error="restore", detail=str(exc)[:180])))
    except (ImportError, ValueError, TypeError, KeyError, OSError, subprocess.SubprocessError) as exc:
        print(json.dumps(dict(ok=False, error="apply", detail=str(exc)[:180])))
