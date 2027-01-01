"""Discover one CPU sensor on demand. Only Linux sysfs determines the path."""

import json
from pathlib import Path
import re


def read(path):
    try:
        return path.read_text(encoding="ascii").strip()
    except (OSError, UnicodeError):
        return ""


def available(path):
    value = read(path)
    return bool(re.fullmatch(r"-?\d{1,6}", value)) and -40000 <= int(value) <= 150000


def find(root=Path("/sys/class")):
    # Prefer the package channel over individual cores. Never assume that
    # hwmon0 or thermal_zone0 represents the processor.
    channels = []
    for folder in sorted((root / "hwmon").glob("hwmon[0-9]*")):
        if read(folder / "name") != "coretemp":
            continue
        for path in sorted(folder.glob("temp*_input")):
            if not re.fullmatch(r"temp[0-9]+_input", path.name):
                continue
            label = read(path.with_name(path.name.replace("_input", "_label")))
            if label.startswith("Package id") and available(path):
                channels.append(dict(path=str(path), source="coretemp"))
    if channels:
        return channels[0]
    for zone in sorted((root / "thermal").glob("thermal_zone[0-9]*")):
        label = read(zone / "type")
        if label in ("x86_pkg_temp", "cpu-thermal", "cpu_thermal") and available(zone / "temp"):
            return dict(path=str(zone / "temp"), source=label)
    return {}


if __name__ == "__main__":
    print(json.dumps(find()))
