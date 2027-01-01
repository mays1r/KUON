"""Trusted KUON extensions. A profile can select values, never entry points."""

import json
import re

import runtime
from transaction import safe_directory

API = 1
LIMIT = 16384
INTERVAL = dict(key="interval", title=["Обновление", "Refresh"], default=2,
                values=[1, 2, 5], labels=[["1 с", "1 s"], ["2 с", "2 s"], ["5 с", "5 s"]])
# Order in the catalog is the default order. Manifests belong to the verified
# application, independently of the configuration that travels with a profile.
BUILTINS = (
    dict(id="cat", module="Cat", api=1, version="1.0.0", icon="cat",
         positions=["left", "right"], name=["котик.exe", "kitty.exe"],
         description=["Движение меняется с загрузкой CPU.",
                      "Activity follows processor load."],
         parameters=[INTERVAL, dict(key="caption", title=["Подпись", "Caption"], default=True,
                                    values=[True, False], labels=[["Да", "On"], ["Нет", "Off"]])]),
    dict(id="system", module="SystemMonitor", api=1, version="1.1.0", icon="cpu",
         positions=["nimb", "left", "right"],
         name=["Системный монитор", "System Monitor"],
         description=["Загрузка CPU и занятая память.",
                      "Processor load and memory in use."],
         parameters=[INTERVAL, dict(key="memory", title=["Память", "Memory"], default="percent",
                                    values=["percent", "used"], labels=[["%", "%"], ["ГиБ", "GiB"]])]),
    dict(id="network", module="NetworkMonitor", api=1, version="1.1.0", icon="traffic",
         positions=["nimb", "left", "right"],
         name=["Сетевой монитор", "Network Monitor"],
         description=["Приём и передача по активному интерфейсу.",
                      "Download and upload on the active interface."],
         parameters=[INTERVAL, dict(key="units", title=["Скорость", "Speed"], default="bytes",
                                    values=["bytes", "bits"], labels=[["Б/с", "B/s"], ["бит/с", "bit/s"]])]),
    dict(id="thermal", module="Thermal", api=1, version="1.0.0", icon="thermal",
         positions=["right", "left", "nimb"], defaultEnabled=False,
         name=["Температура CPU", "CPU temperature"],
         description=["Датчик процессора Linux.", "Processor sensor from Linux."],
         parameters=[dict(INTERVAL, default=5, values=[2, 5, 10],
                          labels=[["2 с", "2 s"], ["5 с", "5 s"], ["10 с", "10 s"]]),
                     dict(key="scale", title=["Единицы", "Units"], default="C", values=["C", "F"],
                          labels=[["°C", "°C"], ["°F", "°F"]])]),
)


def default(spec):
    return dict(id=spec["id"], api=spec["api"], enabled=spec.get("defaultEnabled", True),
                position=spec["positions"][0] if spec["id"] != "cat" else "right",
                options={p["key"]: p["default"] for p in spec["parameters"]})


def compatible(spec):
    name = spec["module"]
    if spec["api"] != API or not re.fullmatch("[A-Z][A-Za-z0-9]*", name):
        return False
    path = runtime.ROOT / "shell/plugins" / (name + ".qml")
    return not path.is_symlink() and path.is_file()


def valid(item, spec):
    return (item.keys() == {"id", "api", "enabled", "position", "options"}
            and type(item["api"]) is int and item["api"] == spec["api"]
            and type(item["enabled"]) is bool and item["position"] in spec["positions"]
            and isinstance(item["options"], dict)
            and item["options"].keys() == {p["key"] for p in spec["parameters"]}
            and all(type(item["options"][p["key"]]) is type(p["default"])
                    and item["options"][p["key"]] in p["values"] for p in spec["parameters"]))


def entries(data, *, archive=False):
    if (not isinstance(data, dict) or data.keys() != {"format", "items"}
            or type(data["format"]) is not int or data["format"] != 1
            or not isinstance(data["items"], list) or len(data["items"]) > 64):
        raise ValueError("Invalid plugin profile")
    result = {}
    specs = {p["id"]: p for p in BUILTINS}
    for item in data["items"]:
        if (not isinstance(item, dict) or not isinstance(item.get("id"), str)
                or not re.fullmatch("[a-z][a-z0-9-]{0,47}", item["id"]) or item["id"] in result):
            raise ValueError("Invalid plugin ID")
        key = item["id"]
        # Refuse opaque or extra data in portable archives. Locally, leave
        # an unavailable module's record intact when editing a different one.
        if archive and (key not in specs or not valid(item, specs[key])):
            raise ValueError("Unrecognized plugin settings")
        result[key] = item
    return result


def sensor_record(data):
    spec = next(s for s in BUILTINS if s["id"] == "thermal")
    if (not isinstance(data, dict) or data.keys() != {"index", "plugin"}
            or type(data["index"]) is not int or not 0 <= data["index"] < 64
            or not isinstance(data["plugin"], dict) or data["plugin"].get("id") != spec["id"]
            or not valid(data["plugin"], spec)):
        raise ValueError("Invalid sensor module")
    return data


def split(data):
    # v1.1 validates its three IDs on ZIP creation. Keep that file readable
    # after rollback. This is one ordered catalog with one runtime loader.
    items = data["items"].copy()
    result = {}
    for i, item in enumerate(items):
        if item["id"] == "thermal":
            result["sensors.json"] = sensor_record(dict(index=i, plugin=items.pop(i)))
            break
    result["extensions.json"] = dict(format=1, items=items)
    return result


def complete(saved, sensor=None):
    for spec in BUILTINS:
        saved.setdefault(spec["id"], default(spec))
    if sensor is None:
        return saved
    sensor_record(sensor)
    saved.pop("thermal", None)
    items = list(saved.items())
    items.insert(sensor["index"], ("thermal", sensor["plugin"]))
    return dict(items)


def read(profile):
    # 0.3.0 only knows its two panel monitors and rejects other records in
    # backups. Seed the new preferences from it without touching that file.
    safe_directory(profile.parent)
    path = profile.with_name("extensions.json")
    if not path.is_symlink() and not path.exists():
        path = profile.with_name("plugins.json")
    if path.is_symlink():
        raise ValueError("Refusing linked plugin preferences")
    saved = {}
    if path.exists():
        if not path.is_file() or path.stat().st_size > LIMIT:
            raise ValueError("Invalid plugin file")
        saved = entries(json.loads(path.read_bytes()))
    extra = profile.with_name("sensors.json")
    if extra.is_symlink() or (extra.exists() and (not extra.is_file() or extra.stat().st_size > LIMIT)):
        raise ValueError("Invalid sensor preferences")
    return complete(saved, json.loads(extra.read_bytes()) if extra.exists() else None)


def presentation(profile):
    try:
        saved = read(profile)
    except (OSError, ValueError, RecursionError):
        return dict(catalog=[], order=[], error=True)
    catalog = []
    for spec in BUILTINS:
        item = saved[spec["id"]]
        available = compatible(spec) and valid(item, spec)
        catalog.append(dict(spec, available=available, state=item if available else dict(default(spec), enabled=False)))
    order = [key for key in saved if any(p["id"] == key for p in catalog)]
    return dict(catalog=catalog, order=order, error=len(order) != len(saved))


def change(profile, request):
    if not isinstance(request, list) or len(request) != 3:
        raise ValueError("Invalid plugin request")
    key, field, value = request
    saved = read(profile)
    spec = next((p for p in BUILTINS if p["id"] == key), None)
    if not spec or not compatible(spec) or not valid(saved[key], spec):
        raise ValueError("Plugin unavailable")
    item = saved[key]
    order = list(saved)
    if field == "move":
        visible = [k for k in order if any(p["id"] == k for p in BUILTINS)]
        if type(value) is not int or value not in (-1, 1) or not 0 <= visible.index(key) + value < len(visible):
            raise ValueError("Invalid plugin order")
        a, b = order.index(key), order.index(visible[visible.index(key) + value])
        order[a], order[b] = order[b], order[a]
    elif field in ("enabled", "position"):
        item[field] = value
    elif isinstance(field, str) and field in item["options"]:
        item["options"][field] = value
    else:
        raise ValueError("Unknown plugin option")
    if not valid(item, spec):
        raise ValueError("Invalid plugin option")
    data = dict(format=1, items=[saved[k] for k in order])
    if len(order) > 64 or len(json.dumps(data, ensure_ascii=False, indent=2).encode()) + 1 > LIMIT:
        raise ValueError("Plugin profile too large")
    return data
