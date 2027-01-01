"""Shared checks. This module must never create files when imported."""

import ctypes
import json
import os
from pathlib import Path
import re
import shutil
import subprocess


ROOT = Path(__file__).resolve().parents[1]
CONFIGS = ("config", "reduced", "preview", "preview-reduced")
BASE_PACKAGES = ("niri", "quickshell", "qt6-svg", "qt6-wayland", "foot",
                 "python", "python-gobject", "gdk-pixbuf2", "libxcursor", "dbus", "xdg-desktop-portal-gtk",
                 "grim", "wl-clipboard")
OPTIONAL = ("pipewire", "wireplumber", "networkmanager", "upower", "brightnessctl",
            "bluez", "power-profiles-daemon", "github-cli",
            "noto-fonts", "noto-fonts-cjk", "ttf-jetbrains-mono", "xwayland-satellite")
DEFAULTS = {
    "version": 1, "language": "ru", "wallpaper": "grid", "animations": True,
    "favorites": None,
}


def profile_path():
    return Path.home() / ".config" / "kuon" / "settings.json"


def read_profile(path):
    if path.is_symlink() or path.parent.is_symlink():
        raise ValueError(f"Refusing a symlinked profile: {path}")
    if not path.exists():
        return DEFAULTS.copy()
    if not path.is_file() or path.stat().st_size > 65536:
        raise ValueError(f"Invalid profile file: {path}")
    return validate_profile(json.loads(path.read_text(encoding="utf-8")), path)


def validate_profile(data, path="settings.json"):
    if not isinstance(data, dict) or data.keys() != DEFAULTS.keys():
        raise ValueError(f"Unrecognized KUON profile: {path}")
    pins = [] if data["favorites"] is None else data["favorites"]
    if not (type(data["version"]) is int and data["version"] == 1
            and data["language"] in ("ru", "en")
            and data["wallpaper"] in ("higan", "grid")
            and type(data["animations"]) is bool
            and isinstance(pins, list) and len(pins) <= 8
            and all(isinstance(k, str) and k.endswith(".desktop") and "/" not in k
                    and 8 < len(k) <= 255 for k in pins)
            and len(set(pins)) == len(pins)):
        raise ValueError(f"Invalid KUON settings in {path}")
    return data


def executable(*names):
    # Prefer the distro binary even if another desktop ships a ~/bin/niri shim.
    search = os.pathsep.join(("/usr/bin", os.environ.get("PATH", "")))
    for name in names:
        command = shutil.which(name, path=search)
        if command:
            return command
    raise ValueError("Missing executable: " + " or ".join(names))


def checked(command):
    result = subprocess.run(command, text=True, capture_output=True, timeout=10)
    message = (result.stdout + result.stderr).strip()
    if result.returncode:
        raise ValueError(f"{Path(command[0]).name} check failed: {message}")
    return message


def controls(binary, root=ROOT):
    # Probe the actual parser, including release-only modifier syntax. Distros
    # can ship backports or a modified build with the same version number.
    probe = subprocess.run([binary, "validate", "--config", root / "niri/release.kdl"],
                           capture_output=True, timeout=10)
    if probe.returncode == 0:
        return "release"
    # libxkbcommon 1.11 introduced v2 RMLVO and LockGroup(lockOnRelease).
    # Older parsers can silently ignore the flag and switch during Alt+Tab.
    try:
        xkb = ctypes.CDLL("libxkbcommon.so.0")
        if hasattr(xkb, "xkb_keymap_new_from_names2"):
            return "xkb"
    except OSError:
        pass
    return "base"


def config_path(root, config, mode):
    prefix = "" if mode == "base" else mode + "-"
    return root / "niri" / (prefix + config + ".kdl")


def graphics_report(drm=Path("/sys/class/drm"), devices=Path("/dev/dri")):
    """Read-only preflight. Neither a vendor ID nor an open node selects a renderer."""
    vendors = {"0x8086": "Intel", "0x1002": "AMD", "0x10de": "NVIDIA"}
    cards = []
    for card in sorted(drm.glob("card[0-9]*")):
        if not card.name[4:].isdigit():
            continue
        try:
            vendor = (card / "device/vendor").read_text().strip().lower()
        except OSError:
            vendor = "unknown"
        cards.append(f"{card.name} {vendors.get(vendor, vendor)}")
    nodes = [p.name for p in sorted(devices.glob("renderD*")) if os.access(p, os.R_OK | os.W_OK)]
    return f"DRM {', '.join(cards) or 'not reported'}, accessible render nodes {', '.join(nodes) or 'none'}"


def dependencies(root=ROOT):
    tools = {"NIRI": executable("niri"), "QS": executable("qs", "quickshell"),
             "FOOT": executable("foot"), "DBUS": executable("dbus-run-session")}
    checked(["/usr/bin/python3", "-IB", "-c", "import ctypes, gi; "
             "gi.require_version('GdkPixbuf', '2.0'); from gi.repository import Gio, GLib, GdkPixbuf; "
             "ctypes.CDLL('libXcursor.so.1')"])
    versions = {}
    for name, product, minimum in (("NIRI", "niri", (26, 4)), ("QS", "quickshell", (0, 3, 2)),
                                   ("FOOT", "foot", (1, 23))):
        output = checked([tools[name], "--version"])
        match = re.search(rf"(?im)^\s*{product}(?: version:?)?\s+v?(\d+\.\d+(?:\.\d+)?)\b", output)
        if not match or tuple(map(int, match[1].split("."))) < minimum:
            raise ValueError(f"{name} needs {'.'.join(map(str, minimum))} or later: {output}")
        versions[name] = match[1]
    tools["CONTROLS"] = controls(tools["NIRI"], root)
    for mode in dict.fromkeys(("base", tools["CONTROLS"])):
        for config in CONFIGS:
            checked([tools["NIRI"], "validate", "--config", config_path(root, config, mode)])
    checked([tools["FOOT"], "--check-config", "--config", root / "foot.ini"])
    return tools, versions
