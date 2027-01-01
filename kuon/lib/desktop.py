"""KUON-only desktop preferences. The two older v1 files remain readable by 0.1.2."""

import json
import re

import plugins
import styles
import wallpapers
import runtime
from transaction import safe_directory

ACCENTS = {"rose": "#b55b79", "wine": "#c35268", "iris": "#a982b8"}
BINDS = {"browser": "B", "terminal": "T", "nimb": "N"}
ROLES = ("terminal", "browser", "files")
CHOICES = {
    "night": (0, 1, 2, 3), "accent": tuple(ACCENTS), "size": (100, 110, 120),
    "start": ("compact", "expanded"), "fit": wallpapers.FITS,
    "layouts": ("us,ru", "ru,us", "us", "ru", "us,de", "us,fr", "us,ua", "us,ru,ua"),
    "delay": range(150, 1001), "rate": range(5, 81),
    "gaps": range(0, 41), "ring": range(0, 7), "radius": range(0, 21),
    "width": (33, 50, 67, 75, 100), "center": ("never", "on-overflow", "always"),
    "windowSpeed": (75, 100, 125, 150), "uiSpeed": (75, 100, 125, 150)
}
DEFAULTS = dict(version=1, night=0, accent="rose", size=100, start="compact", fit="cover",
                compactPanel=False, labels=True, mouseNatural=False, padNatural=True, tap=True,
                layouts="us,ru", delay=320, rate=32, gaps=12, ring=2, radius=3, width=50,
                center="never", workspaceBack=False, windowMotion=True, windowSpeed=100,
                uiSpeed=100, terminal="", files="", browser="", startup=[],
                **{k + "Key": key for k, key in BINDS.items()})
NIRI = {"accent", "mouseNatural", "padNatural", "tap", "layouts", "delay", "rate",
        "gaps", "ring", "radius", "width", "center", "workspaceBack", "windowSpeed",
        "windowMotion", *(k + "Key" for k in BINDS)}


# The v0.2.0 reader validates the exact key set of desktop.json. Keep additions
# in an optional sibling so a rollback can use the original profile unchanged.
INTERFACE = dict(listStart=False, occupiedOnly=False, showDate=False, twelveHour=False,
                 panelAccent=False, wallpaperDim=0)


def interface(profile):
    safe_directory(profile.parent)
    path = profile.with_name("interface.json")
    if path.is_symlink():
        raise ValueError("Refusing linked interface preferences")
    if not path.exists():
        return INTERFACE.copy()
    if not path.is_file() or path.stat().st_size > 4096:
        raise ValueError("Invalid interface preferences")
    return check_interface(json.loads(path.read_bytes()))


def check_interface(values):
    if (not isinstance(values, dict) or values.keys() != INTERFACE.keys()
            or any(type(values[k]) is not type(v) for k, v in INTERFACE.items())
            or not 0 <= values["wallpaperDim"] <= 65):
        raise ValueError("Invalid interface preferences")
    return values


# Opt-in is separate from the strict desktop.json and RC1 interface.json.
# "native" never grants device access, even after a compositor downgrade.
WIN_MODES = ("off", "native", "gestures")


def win_mode(profile):
    path = profile.with_name("win.json")
    try:
        safe_directory(profile.parent)
        if path.is_symlink():
            return "off"
        if not path.exists():
            return "native"
        if path.is_file() and path.stat().st_size <= 128:
            data = json.loads(path.read_bytes())
            if isinstance(data, dict) and data.keys() == {"mode"} and data["mode"] in WIN_MODES:
                return data["mode"]
    except (OSError, ValueError):
        pass
    return "off"


def check_panel(data):
    if (not isinstance(data, dict) or data.keys() != {"height"}
            or type(data["height"]) is not int or not 36 <= data["height"] <= 60):
        raise ValueError("Invalid panel height")
    return data


def panel_height(profile, options):
    # The legacy compact flag remains readable by a rolled-back shell.
    path = profile.with_name("panel.json")
    try:
        safe_directory(path.parent)
        if not path.is_symlink() and path.is_file() and path.stat().st_size <= 128:
            return check_panel(json.loads(path.read_bytes()))["height"]
    except (OSError, ValueError, RecursionError):
        pass
    return 36 if options["compactPanel"] else 44


CLIPBOARD_MODES = ("off", "on", "paused")


def clipboard_mode(profile):
    # Device-local consent is never part of a portable or restored profile.
    path = profile.with_name("clipboard.json")
    try:
        safe_directory(path.parent)
        if not path.is_symlink() and path.is_file() and path.stat().st_size <= 128:
            data = json.loads(path.read_bytes())
            if isinstance(data, dict) and data.keys() == {"mode"} and data["mode"] in CLIPBOARD_MODES:
                return data["mode"]
    except (OSError, ValueError, RecursionError):
        pass
    return "off"


def presentation(profile, options):
    # A damaged optional file must not block login or other preferences.
    try:
        extra = interface(profile)
    except (OSError, ValueError, RecursionError):
        extra = INTERFACE
    height = panel_height(profile, options)
    return options | extra | {"winMode": win_mode(profile), "panelHeight": height,
                              "style": styles.presented(profile, options, height),
                              "wallScreens": wallpapers.presented(profile),
                              "clipboard": clipboard_mode(profile), "plugins": plugins.presentation(profile)}


class Conflict(ValueError):
    pass


def bindings(data, root=runtime.ROOT):
    # Substitute simultaneously so a remap can't accidentally capture another binding.
    mapped = {old: data[key + "Key"] for key, old in BINDS.items()}
    source = (root / "niri/bindings.kdl").read_text()
    # Saved launch shortcuts take priority over new defaults.
    for letter, action in (("S", "settings"), ("E", "files"), ("V", "clipboard")):
        if letter in mapped.values():
            source = re.sub(rf"(?m)^    Mod\+{letter} .*// {action}\n", "", source)
    changed = re.sub(r"(?m)^(\s*Mod\+)([A-Z])(?=\s)",
                     lambda m: m[1] + mapped.get(m[2], m[2]), source)
    keys = re.findall(r"(?m)^\s*Mod\+([A-Z])\s", changed)
    if len(keys) != len(set(keys)):
        raise Conflict("Shortcut is in use")
    return changed


def desktop_id(value):
    return (isinstance(value, str) and 8 < len(value) <= 255 and value.endswith(".desktop")
            and "/" not in value and value.isprintable())


def validate(data):
    if not isinstance(data, dict) or data.keys() != DEFAULTS.keys() or data["version"] != 1:
        raise ValueError("Invalid desktop profile")
    for k, v in data.items():
        if (type(v) is not type(DEFAULTS[k]) or k in CHOICES and v not in CHOICES[k]
                or k.endswith("Key") and not re.fullmatch("[A-Z]", v)
                or k in ROLES and v and not desktop_id(v)):
            raise ValueError("Invalid setting: " + k)
    apps = data["startup"]
    if len(apps) > 32 or not all(map(desktop_id, apps)) or len(set(apps)) != len(apps):
        raise ValueError("Invalid startup list")
    bindings(data)
    return data


def read(profile, motion=None):
    safe_directory(profile.parent)
    path = profile.with_name("desktop.json")
    if path.is_symlink():
        raise ValueError("Refusing linked desktop profile")
    if not path.exists():
        if motion is None:
            motion = runtime.read_profile(profile)["animations"]
        return dict(DEFAULTS, startup=[], windowMotion=motion)
    if not path.is_file() or path.stat().st_size > 65536:
        raise ValueError("Invalid desktop profile")
    return validate(json.loads(path.read_bytes()))


def change(previous, key, value):
    if key == "version" or key not in DEFAULTS:
        raise ValueError("Unknown preference")
    data = validate({**previous, key: value})
    if key in ROLES or key == "startup":
        import apps
        added = set(value) - set(previous[key]) if key == "startup" else ({value} if value else set())
        if added and not added.issubset({app["id"] for app in apps.catalog()}):
            raise ValueError("Application not available")
    return data


def render(root, mode, nested, data, ring=None):
    """Derive a complete KUON KDL from the shipped config, never from a user's KDL."""
    validate(data)
    source = (root / "niri/config.kdl").read_text()

    def replace(old, new):
        nonlocal source
        if source.count(old) != 1:
            raise ValueError("Incompatible KUON config")
        source = source.replace(old, new)

    rules = 'rules "kuon"; ' if mode == "xkb" else ""
    replace('layout "us,ru";', f'{rules}layout "{data["layouts"]}";')
    replace("repeat-delay 320", f'repeat-delay {data["delay"]}')
    replace("repeat-rate 32", f'repeat-rate {data["rate"]}')
    extra = ""
    if data["workspaceBack"]:
        extra += "    workspace-auto-back-and-forth\n"
    replace("    keyboard {", extra + "    keyboard {")
    replace("gaps 12", f'gaps {data["gaps"]}')
    replace('center-focused-column "never"', f'center-focused-column "{data["center"]}"')
    replace("geometry-corner-radius 3", f'geometry-corner-radius {data["radius"]}')
    replace("        width 2", f'        width {data["ring"]}' if data["ring"] else "        off")
    if ring is not None and (not isinstance(ring, str) or not styles.HEX.fullmatch(ring)):
        raise ValueError("Invalid focus ring")
    replace("#b55b79", ring or ACCENTS[data["accent"]])
    size = {33: 1/3, 67: 2/3}.get(data["width"], data["width"]/100)
    replace("default-column-width { proportion 0.5;", f"default-column-width {{ proportion {size:.5f};")
    replace('include "bindings.kdl"', bindings(data, root))
    if not data["windowMotion"]:
        source = re.sub(r"(?ms)^animations \{.*?^\}", "animations { off; }", source)
    elif data["windowSpeed"] != 100:
        source = re.sub(r"duration-ms (\d+)",
                        lambda m: f'duration-ms {round(int(m[1])*100/data["windowSpeed"])}', source)
    if mode == "xkb":
        source += "environment { XKB_CONFIG_EXTRA_PATH null; }\n"
    if mode == "release":
        # Like release-config.kdl, keep the release bindings in a separate
        # include. Niri accepts only one top-level binds block per file.
        release = (root / "niri/release.kdl").resolve()
        source += f'include {json.dumps(str(release), ensure_ascii=False)}\n'
    if nested:
        source += "xwayland-satellite { off; }\n"
    return source
