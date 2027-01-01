"""Format 2 is data only. This allowlist is shared by local and private GitHub ZIPs."""

import json

import desktop
import personal
import plugins
import runtime
import styles

NAME = "preferences.json"
# Positive lists, including when new local fields are added. No app IDs, commands,
# hardware IDs, access grants, custom paths, accounts or clipboard state.
GROUPS = {
    "appearance": ("accent", "size", "start", "fit"),
    "panel": ("compactPanel", "labels"),
    "bindings": ("browserKey", "terminalKey", "nimbKey"),
    "layout": ("gaps", "ring", "radius", "width", "center", "workspaceBack"),
    "motion": ("windowMotion", "windowSpeed", "uiSpeed"),
}
FIELDS = frozenset(k for group in GROUPS.values() for k in group)
KEYS = {"version", "language", "animations", "desktop", "interface", "panel", "extensions"}


def check(ok):
    if not ok:
        raise ValueError("Invalid portable profile")


def validate(value):
    check(isinstance(value, dict) and type(value.get("version")) is int and value["version"] == 1)
    if value.keys() == {"version", "preset"}:
        styles.preset(value["preset"])
        return value
    check(KEYS <= value.keys() <= KEYS | {"wallpaper", "visual"})
    if "visual" in value:
        styles.validate(value["visual"])
    runtime.validate_profile(dict(runtime.DEFAULTS, language=value["language"], animations=value["animations"]))
    options = value["desktop"]
    check(isinstance(options, dict) and options.keys() == FIELDS)
    desktop.validate(desktop.DEFAULTS | options)
    desktop.check_interface(value["interface"])
    desktop.check_panel(value["panel"])
    known = plugins.entries(value["extensions"], archive=True)
    check(set(known) in ({"cat", "system", "network"}, {spec["id"] for spec in plugins.BUILTINS}))
    if "wallpaper" in value:
        wall = value["wallpaper"]
        check(isinstance(wall, str) and (wall in personal.WALLS or personal.CUSTOM.fullmatch(wall)))
    return value


def options(data):
    return data.get("desktop.json", dict(desktop.DEFAULTS, windowMotion=data["settings.json"]["animations"]))


def collect(data, wallpaper=False, *, local=True):
    state = data["settings.json"]
    desk = options(data)
    panel = data.get("panel.json", {"height": 36 if desk["compactPanel"] else 44})
    extra = data.get("extensions.json", data.get("plugins.json", {"format": 1, "items": []}))
    items = plugins.complete(plugins.entries(extra, archive=True), data.get("sensors.json"))
    value = dict(version=1, language=state["language"], animations=state["animations"],
                 desktop={k: desk[k] for k in FIELDS}, panel=panel,
                 interface=data.get("interface.json", desktop.INTERFACE),
                 extensions={"format": 1, "items": list(items.values())})
    if styles.FILE in data:
        visual = styles.validate(data[styles.FILE])
        # User-chosen names travel only in local ZIPs. A private transfer
        # carries the active, typed palette and geometry, never free text.
        value["visual"] = visual if local else dict(visual, presets=[])
    if wallpaper:
        appearance = data.get("personal.json", personal.EMPTY)
        wall = appearance["wallpaper"] or state["wallpaper"]
        value["wallpaper"] = appearance["imported"] if wall == "custom" else wall
    return validate(value)


def image(value):
    name = value.get("wallpaper", "")
    return "wallpapers/" + name if personal.CUSTOM.fullmatch(name) else ""


def merge(original, value):
    """Overlay only portable keys. Keep the local profile and consent boundaries."""
    validate(value)
    merged = original.copy()
    if "preset" in value:
        merged[styles.FILE] = styles.imported(original.get(styles.FILE, styles.EMPTY), value["preset"])
        return merged
    if "visual" in value:
        merged[styles.FILE] = value["visual"]
    elif styles.FILE in original:
        merged[styles.FILE] = dict(original[styles.FILE], current=None)
    profile = original["settings.json"]
    merged["settings.json"] = dict(profile, language=value["language"], animations=value["animations"])
    merged["desktop.json"] = desktop.validate(options(original) | value["desktop"])
    merged.update(plugins.split(value["extensions"]))
    for name in ("panel", "interface"):
        merged[name + ".json"] = value[name]
    if "wallpaper" in value:
        state = original.get("personal.json", personal.EMPTY).copy()
        if image(value):
            state.update(wallpaper="custom", imported=value["wallpaper"])
        else:
            state["wallpaper"] = value["wallpaper"]
        merged["personal.json"] = personal.validate(state)
    return merged


def changes(before, after):
    """Return safe categories and a few typed values, never opaque file data."""
    changed = []
    for name, keys in GROUPS.items():
        if any(before["desktop"][k] != after["desktop"][k] for k in keys):
            changed.append(name)
    for key, name in (("language", "language"), ("animations", "motion"), ("panel", "panel"),
                      ("interface", "interface"), ("extensions", "plugins"), ("visual", "appearance"), ("wallpaper", "wallpaper")):
        if before.get(key) != after.get(key) and name not in changed:
            changed.append(name)
    return changed


def local_options(data):
    # A full v1 restore can also change device-specific settings and app IDs.
    return (data["settings.json"]["favorites"],
            {k: v for k, v in options(data).items() if k not in FIELDS},
            {k: data.get("personal.json", personal.EMPTY)[k] for k in ("mouse", "touchpad", "cursor")},
            data.get("outputs.json"), data.get("workspaces.json"), data.get("win.json"), data.get("wallpapers.json"))


def fields(value):
    if not value:
        return {}
    result = dict(language=value["language"], animations=value["animations"], height=value["panel"]["height"])
    result.update(value["desktop"])
    result.update(value["interface"])
    if "visual" in value:
        visual = value["visual"]
        result.update({"theme." + k: v for k, v in (visual["current"] or {}).items()})
        result["presets"] = " · ".join(p["name"] for p in visual["presets"]) or "—"
    items = value["extensions"]["items"]
    result["order"] = " / ".join(p["id"] for p in items)
    for p in items:
        for key in ("enabled", "position"):
            result[p["id"] + "." + key] = p[key]
        for key, setting in p["options"].items():
            result[p["id"] + "." + key] = setting
    if "wallpaper" in value:
        result["wallpaper"] = value["wallpaper"]
    return result


def differences(before, after):
    # Only audited scalars reach the expanded comparison. No raw file views.
    old, new = fields(before), fields(after)
    return [[key, old.get(key), new.get(key)] for key in sorted(old.keys() | new.keys())
            if old.get(key) != new.get(key)]


def preview(value):
    desk = value["desktop"]
    color = ((value.get("visual") or {}).get("current") or {}).get("accent", desk["accent"])
    return dict(language=value["language"], accent=color, height=value["panel"]["height"],
                bindings=[desk[k] for k in GROUPS["bindings"]], animations=value["animations"],
                plugins=[p["id"] for p in value["extensions"]["items"] if p["enabled"]],
                wallpaper="custom" if image(value) else value.get("wallpaper", ""))


def dumps(value):
    return (json.dumps(value, sort_keys=True, separators=(",", ":")) + "\n").encode()
