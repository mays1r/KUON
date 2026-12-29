"""Shared checks. This module must never create files when imported."""

import json
import os
from pathlib import Path
import re
import shutil
import subprocess


ROOT = Path(__file__).resolve().parents[1]
CONFIGS = ("config", "reduced", "preview", "preview-reduced")
BASE_PACKAGES = ("niri", "quickshell", "qt6-svg", "qt6-wayland", "foot",
                 "python", "python-gobject", "dbus", "xdg-desktop-portal-gtk")
OPTIONAL = ("pipewire", "wireplumber", "networkmanager", "upower", "brightnessctl",
            "noto-fonts", "noto-fonts-cjk", "ttf-jetbrains-mono", "xwayland-satellite")
DEFAULTS = {
    "version": 1, "language": "ru", "wallpaper": "higan", "animations": True,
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
    data = json.loads(path.read_text(encoding="utf-8"))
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


def dependencies(root=ROOT):
    tools = {"NIRI": executable("niri"), "QS": executable("qs", "quickshell"),
             "FOOT": executable("foot"), "DBUS": executable("dbus-run-session")}
    checked(["/usr/bin/python3", "-IB", "-c", "from gi.repository import Gio, GLib"])
    versions = {}
    for name, product, minimum in (("NIRI", "niri", (26, 4)), ("QS", "quickshell", (0, 3, 2)),
                                   ("FOOT", "foot", (1, 23))):
        output = checked([tools[name], "--version"])
        match = re.search(rf"(?im)^\s*{product}(?: version:?)?\s+v?(\d+\.\d+(?:\.\d+)?)\b", output)
        if not match or tuple(map(int, match[1].split("."))) < minimum:
            raise ValueError(f"{name} needs {'.'.join(map(str, minimum))} or later: {output}")
        versions[name] = match[1]
    for config in CONFIGS:
        checked([tools["NIRI"], "validate", "--config", root / "niri" / (config + ".kdl")])
    checked([tools["FOOT"], "--check-config", "--config", root / "foot.ini"])
    return tools, versions
