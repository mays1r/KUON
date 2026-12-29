"""Build/check the release inventory. Run this file after editing kuon/."""

import hashlib
import json
from pathlib import Path, PurePosixPath
import re

SOURCE = Path(__file__).resolve().parents[1] / "kuon"
INVENTORY = Path(__file__).with_name("payload.json")
MARKER = ".kuon-manifest.json"
# Limit paths to the KUON tree, even when parsing an on-disk manifest.
PATTERN = re.compile(
    r"VERSION|foot\.ini|bin/kuon[a-z-]*|lib/[a-z_]+\.py|niri/[a-z-]+\.kdl|"
    r"niri/xkb/(?:rules|symbols)/kuon|"
    r"shell/(?:[a-z]+/)?(?:qmldir|[A-Za-z0-9_-]+\.(?:qml|js|svg|png))"
)
REQUIRED = {"VERSION", "bin/kuon-session", "bin/kuon-shell", "bin/kuonctl",
            "bin/kuon-terminal", "lib/runtime.py", "lib/session.py", "lib/apps.py",
            "lib/machine.py", "shell/shell.qml", "niri/config.kdl", "niri/preview.kdl",
            "niri/reduced.kdl", "niri/preview-reduced.kdl", "niri/bindings.kdl", "foot.ini"}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def contents(obj):
    return (json.dumps(obj, sort_keys=True, indent=2, ensure_ascii=False) + "\n").encode()


def directories(files):
    return sorted({str(parent) for name in files for parent in PurePosixPath(name).parents},
                  key=lambda p: (len(PurePosixPath(p).parts), p))


def validate(record, installed=False):
    keys = {"format", "project", "release", "files"}
    if installed:
        keys.add("directories")
    if (not isinstance(record, dict) or record.keys() != keys
            or type(record["format"]) is not int or record["format"] != 1
            or record["project"] != "KUON"
            or not re.fullmatch(r"\d+\.\d+\.\d+", str(record["release"]))
            or not isinstance(record["files"], dict)
            or not REQUIRED.issubset(record["files"])):
        raise ValueError("Invalid KUON manifest, nothing changed")
    for name, checksum in record["files"].items():
        if not PATTERN.fullmatch(name) or not re.fullmatch(r"[0-9a-f]{64}", str(checksum)):
            raise ValueError(f"Invalid manifest entry: {name}")
    if installed:
        dirs = record["directories"]
        if (not isinstance(dirs, list) or not all(isinstance(d, str) for d in dirs)
                or len(set(dirs)) != len(dirs)
                or not set(dirs).issubset(directories(record["files"]))):
            raise ValueError("Invalid managed directories")
    return record


def build(source=SOURCE):
    files = {}
    if source.is_symlink() or not source.is_dir():
        raise ValueError(f"Invalid source: {source}")
    for path in sorted(source.rglob("*")):
        name = path.relative_to(source).as_posix()
        if path.is_symlink():
            raise ValueError(f"Unexpected symbolic link: {path}")
        if path.is_dir() or "__pycache__" in path.parts:
            continue
        if not path.is_file() or not PATTERN.fullmatch(name):
            raise ValueError(f"Unexpected file in payload: {path}")
        files[name] = digest(path)
    return validate({"format": 1, "project": "KUON",
                     "release": (source / "VERSION").read_text().strip(), "files": files})


def verified_source(source=SOURCE):
    expected = validate(json.loads(INVENTORY.read_bytes()))
    if build(source) != expected:
        raise ValueError("Source files differ from installer/payload.json. Check the checkout.")
    return expected


if __name__ == "__main__":
    INVENTORY.write_bytes(contents(build()))
