"""KUON shell palettes. Profiles contain checked values, never QML, URLs or CSS."""

import json
import re

from transaction import safe_directory

FILE = "style.json"
LIMIT = 32768
MAX_PRESETS = 24
HEX = re.compile(r"#[0-9a-f]{6}")
TITLE = re.compile(r"[\w .+\-・]{1,32}")
SWATCHES = {"rose": "#e89ab1", "wine": "#efa0a8", "iris": "#d7b3ea"}
RINGS = {"#e89ab1": "#b55b79", "#efa0a8": "#c35268", "#d7b3ea": "#a982b8"}
RANGES = {"opacity": (75, 100), "stroke": (0, 3), "rounding": (0, 20),
          "barOpacity": (55, 100), "nimbOpacity": (65, 100),
          "nimbHeight": (28, 44), "nimbWidth": (200, 324), "nimbTime": (200, 440)}
SHARED = {"height", "speed"}
KEYS = set(RANGES) | {"palette", "canvas", "ink", "accent"}
EMPTY = {"version": 1, "current": None, "presets": []}
ARCHIVE = dict(palette="archive", canvas="#111013", ink="#e9e3e1", accent="#e89ab1",
               opacity=100, stroke=1, rounding=12, barOpacity=100, nimbOpacity=100,
               nimbHeight=34, nimbWidth=254, nimbTime=308, speed=100, height=44)
BUILTINS = (
    ARCHIVE,
    dict(ARCHIVE, palette="silver", canvas="#101010", ink="#f2f2f2", accent="#ebebeb",
         rounding=0, height=40, nimbHeight=30, nimbWidth=229, nimbTime=260),
    dict(ARCHIVE, palette="claret", canvas="#1c0d13", ink="#f6e6d9", accent="#ff8792",
         opacity=97, rounding=16, height=48, barOpacity=92, nimbHeight=38, nimbWidth=286, nimbTime=346),
    dict(ARCHIVE, palette="polar", canvas="#101923", ink="#e0ecf6", accent="#8fd5f7",
         opacity=96, rounding=7, height=42, barOpacity=87, nimbHeight=32, nimbWidth=262,
         nimbOpacity=91, nimbTime=280, speed=125),
)


def require(ok):
    if not ok:
        raise ValueError("Invalid KUON style")


def luma(color):
    return sum(int(color[n:n + 2], 16) * weight for n, weight in ((1, 299), (3, 587), (5, 114))) / 1000


def check(style, full=True):
    require(isinstance(style, dict) and style.keys() == (KEYS | SHARED if full else KEYS))
    require(style["palette"] in [v["palette"] for v in BUILTINS])
    for key in ("canvas", "ink", "accent"):
        require(isinstance(style[key], str) and HEX.fullmatch(style[key]))
    # The editor is part of the preview. Never let its controls disappear.
    require(luma(style["canvas"]) <= 55 and luma(style["ink"]) >= 177 and luma(style["accent"]) >= 120)
    for key, (low, high) in RANGES.items():
        require(type(style[key]) is int and low <= style[key] <= high)
    if full:
        require(type(style["height"]) is int and 36 <= style["height"] <= 60)
        require(type(style["speed"]) is int and style["speed"] in (75, 100, 125, 150))
    return style


def title(value):
    require(isinstance(value, str) and value == value.strip()
            and TITLE.fullmatch(value) and any(c.isalnum() for c in value))
    return value


def preset(item):
    require(isinstance(item, dict) and item.keys() == {"name", "style"})
    return dict(name=title(item["name"]), style=check(item["style"]))


def validate(data):
    require(isinstance(data, dict) and data.keys() == EMPTY.keys()
            and type(data["version"]) is int and data["version"] == 1)
    if data["current"] is not None:
        check(data["current"], False)
    rows = data["presets"]
    require(isinstance(rows, list) and len(rows) <= MAX_PRESETS)
    require(len({preset(x)["name"].casefold() for x in rows}) == len(rows))
    return data


def read(profile):
    safe_directory(profile.parent)
    path = profile.with_name(FILE)
    require(not path.is_symlink())
    if not path.exists():
        return dict(EMPTY, presets=[])
    require(path.is_file() and path.stat().st_size <= LIMIT)
    return validate(json.loads(path.read_bytes()))


def loaded(profile):
    try:
        data = read(profile)
    except (OSError, ValueError, RecursionError):
        data = EMPTY
    return data


def presented(profile, desk, height):
    data = loaded(profile)
    selected = data["current"] or dict(ARCHIVE, accent=SWATCHES[desk["accent"]])
    return dict(current=dict(selected, height=height, speed=desk["uiSpeed"]),
                builtins=list(BUILTINS), presets=data["presets"])


def ring(data):
    if not data or not data.get("current"):
        return None
    accent = data["current"]["accent"]
    return RINGS.get(accent, accent)


def change(data, request):
    require(isinstance(request, dict))
    action = request.get("action")
    rows = data["presets"].copy()
    if action == "apply":
        value = check(request["style"])
        return dict(data, current={k: v for k, v in value.items() if k not in SHARED})
    if action == "save":
        rows.append(preset(request["item"]))
    else:
        name = title(request["name"])
        index = next((i for i, row in enumerate(rows) if row["name"] == name), -1)
        require(index >= 0)
        if action == "rename":
            rows[index] = dict(rows[index], name=title(request["newName"]))
        elif action == "remove":
            del rows[index]
        else:
            raise ValueError("Unknown preset action")
    return validate(dict(data, presets=rows))


def imported(data, item):
    """Never replace an existing preset, including a differently cased name."""
    checked = preset(item)
    used = {entry["name"].casefold() for entry in data["presets"]}
    for suffix in [""] + [f" {i}" for i in range(2, MAX_PRESETS + 2)]:
        name = checked["name"][:32 - len(suffix)].rstrip() + suffix
        if name.casefold() not in used:
            return change(data, dict(action="save", item=dict(checked, name=name)))
    raise ValueError("Preset limit reached")
