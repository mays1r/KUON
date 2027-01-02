"""Exercise an actual git archive using only the published 1.1.0 update engine."""

import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess as sp
import sys
import tempfile
from unittest.mock import patch


def verify(old, archive, sha, home):
    assert hashlib.sha256((old / "installer/payload.json").read_bytes()).hexdigest() == (
        "2c57cf00af1ccfc9c35e94e75b42ec48e40b4de751af6514015831b7abf5eeca")
    os.environ.update(HOME=str(home), KUON_PREVIEW="0")
    sp.run([old / "install"], check=True, cwd=home, stdout=sp.PIPE)
    base = home / ".local/share/kuon"
    sys.path.insert(0, str(base / "lib"))
    import desktop
    import devices
    import personal
    import release
    import runtime
    import session
    import updates
    assert Path(updates.__file__).resolve().parent == base / "lib"
    assert (base / "VERSION").read_text().strip() == "1.1.0"
    work = home / "session"
    work.mkdir()
    runtime.ROOT = session.session_copy(base, work)
    os.environ["KUON_WORK"] = str(work)
    path = runtime.profile_path()
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    profile = dict(runtime.DEFAULTS, language="en", favorites=["foot.desktop"], animations=False)
    personal.atomic(path, profile)
    personal.save(path, "import", str(base / "shell/assets/city.jpg"))
    companion = path.with_name("personal.json")
    state = personal.read(companion)
    state.update(cursor=dict(theme=next(iter(devices.themes())), size=36),
                 mouse=dict(speed=24, adaptive=False), touchpad=dict(speed=-15, adaptive=True))
    personal.atomic(companion, personal.validate(state))
    preferences = dict(desktop.DEFAULTS, accent="iris", start="expanded", gaps=28,
                       windowMotion=True, compactPanel=True, terminal="foot.desktop", browserKey="S", nimbKey="E")
    personal.atomic(path.with_name("desktop.json"), desktop.validate(preferences))
    personal.save(path, "winMode", "gestures")
    personal.save(path, "clipboard", "on")
    personal.save(path, "showDate", True)
    personal.save(path, "panelAccent", True)
    personal.save(path, "occupiedOnly", True)
    personal.atomic(path.with_name("workspaces.json"), {"style": "numbers"})
    personal.save(path, "panelHeight", 47)
    personal.save(path, "plugin", ["cat", "caption", False])
    personal.save(path, "plugin", ["network", "enabled", False])
    personal.save(path, "plugin", ["system", "enabled", True])
    personal.save(path, "plugin", ["system", "position", "left"])
    personal.save(path, "plugin", ["network", "units", "bits"])
    before = {p: p.read_bytes() for p in path.parent.rglob("*") if p.is_file()}
    payload = (Path(__file__).resolve().parents[1] / "installer/payload.json").read_bytes()

    def request(url, output=None):
        if output is None:
            assert url == f"https://raw.githubusercontent.com/mays1r/KUON/{sha}/installer/payload.json"
            return payload
        assert url == f"https://codeload.github.com/mays1r/KUON/tar.gz/{sha}"
        with archive.open("rb") as source:
            shutil.copyfileobj(source, output)

    tag = "v1.2.0"
    with (patch.object(release, "latest", return_value=dict(sha=sha, tag=tag, notes="test")),
          patch.object(release, "request", side_effect=request)):
        result = updates.result(["install", tag, sha])
    assert result["ok"] and result["installed"] == "1.2.0" and result["previous"] == "1.1.0", result
    # The new interpreter must read the existing v1 preferences verbatim.
    new = sp.check_output([sys.executable, "-IB", "-c", """
import json, sys
sys.path.insert(0, sys.argv[1])
import runtime, personal, desktop
p = runtime.profile_path()
original = desktop.read(p)
options = desktop.presentation(p, original)
assert options["occupiedOnly"] and "workspaceStyle" not in options
assert options["panelHeight"] == 47 and p.with_name("panel.json").exists()
assert p.with_name("extensions.json").exists()
catalog = options["plugins"]["catalog"]
assert options["plugins"]["order"] == ["cat", "system", "network", "thermal"]
assert options["style"]["current"]["accent"] == "#d7b3ea" and options["style"]["current"]["height"] == 47
assert not options["wallScreens"] and not options["style"]["presets"]
assert all(s["available"] for s in catalog)
items = {s["id"]: s["state"] for s in catalog}
assert items["system"]["enabled"] and items["system"]["position"] == "left"
assert not items["network"]["enabled"] and items["network"]["options"]["units"] == "bits"
assert items["cat"]["enabled"] and items["cat"]["position"] == "right"
assert not items["cat"]["options"]["caption"] and not items["thermal"]["enabled"]
assert options["winMode"] == "gestures" and options["clipboard"] == "on"
assert options["showDate"] and options["panelAccent"] and not options["listStart"]
assert (runtime.ROOT / "shell/assets/sakura.svg").is_file()
keys = desktop.bindings(original).splitlines()
assert sum(line.strip().startswith("Mod+E ") for line in keys) == 1
assert any("Mod+E " in line and line.endswith("// nimb") for line in keys)
assert any("Mod+V " in line and line.endswith("// clipboard") for line in keys)
assert any("Mod+Shift+Space " in line and line.endswith("// floating") for line in keys)
assert any("Mod+Shift+S " in line and line.endswith("// shot") for line in keys)
assert sum(line.strip().startswith("Mod+S ") for line in keys) == 1
assert any("Mod+S " in line and line.endswith("// browser") for line in keys)
assert any("Mod+I " in line and line.endswith("// settings") for line in keys)
print(json.dumps([runtime.read_profile(p), personal.read(p.with_name("personal.json")), desktop.read(p)]))
""", str(base / "lib")])
    assert json.loads(new) == [profile, state, preferences]
    assert not (home / ".local/share/icons").exists()
    assert all(p.read_bytes() == contents for p, contents in before.items())
    assert {p for p in path.parent.rglob("*") if p.is_file()} == set(before)
    sp.run([sys.executable, "-IB", "-c", """
import sys
sys.path.insert(0, sys.argv[1])
import runtime, personal
p = runtime.profile_path()
personal.save(p, "plugin", ["system", "interval", 5])
personal.save(p, "plugin", ["network", "enabled", True])
personal.save(p, "plugin", ["network", "position", "nimb"])
personal.save(p, "panelHeight", 51)
personal.save(p, "clipboard", "paused")
personal.save(p, "plugin", ["network", "move", -1])
personal.save(p, "plugin", ["thermal", "enabled", True])
personal.save(p, "plugin", ["thermal", "interval", 10])
personal.save(p, "plugin", ["thermal", "move", -1])
import styles, desktop
personal.save(p, "style", dict(action="save", item=dict(name="Frost", style=styles.BUILTINS[3])))
personal.save(p, "wall", dict(output="eDP-1", image="mist", fit="contain", dim=20))
options = desktop.presentation(p, desktop.read(p))
assert options["plugins"]["order"] == ["cat", "network", "thermal", "system"]
assert options["style"]["presets"][0]["name"] == "Frost"
assert options["wallScreens"]["eDP-1"] == dict(image="mist", fit="contain", dim=20)
""", str(base / "lib")], check=True)
    plugin_file = path.with_name("extensions.json")
    panel_file = path.with_name("panel.json")
    consent = path.with_name("clipboard.json")
    for name in ("style.json", "wallpapers.json", "sensors.json"):
        added = path.with_name(name)
        assert added not in before
        before[added] = added.read_bytes()
    before[consent] = consent.read_bytes()
    assert json.loads(before[consent]) == {"mode": "paused"}
    before[plugin_file] = plugin_file.read_bytes()
    before[panel_file] = panel_file.read_bytes()
    assert json.loads(before[panel_file]) == {"height": 51}
    cat, net, system = json.loads(before[plugin_file])["items"]
    assert net["id"] == "network" and net["enabled"] and net["position"] == "nimb"
    assert system["id"] == "system" and system["enabled"] and system["options"]["interval"] == 5
    assert cat["id"] == "cat" and not cat["options"]["caption"]
    restored = updates.result(["rollback", result["backup"]])
    assert restored["ok"] and restored["installed"] == "1.1.0", restored
    assert runtime.read_profile(path) == profile and personal.read(companion) == state
    assert all(p.read_bytes() == contents for p, contents in before.items())
    assert desktop.read(path) == preferences
    assert desktop.win_mode(path) == "gestures" and desktop.interface(path)["showDate"]
    assert desktop.interface(path)["occupiedOnly"]
    assert {p for p in path.parent.rglob("*") if p.is_file()} == set(before)
    assert (base / "shell/assets/sakura.svg").is_file()
    assert (base / "shell/plugins/Cat.qml").is_file() and (base / "lib/capture.py").is_file()
    assert (base / "lib/clipboard.py").is_file() and desktop.clipboard_mode(path) == "paused"
    assert not (base / "lib/styles.py").exists() and not (base / "shell/cursors").exists()
    assert not (base / "lib/thermal.py").exists()
    import backups
    # The old engine must still be able to make a Profile backup after downgrade.
    os.environ["KUON_PROFILE"] = str(path)
    assert backups.result(["create", "full"])["ok"]
    prior = desktop.presentation(path, preferences)
    assert prior["panelHeight"] == 51
    assert prior["plugins"]["order"] == ["cat", "network", "system"] and not prior["plugins"]["error"]
    restored_plugins = {s["id"]: s["state"] for s in prior["plugins"]["catalog"]}
    assert restored_plugins == {"cat": cat, "network": net, "system": system}
    print(f"PASS  Published 1.1.0 engine accepted full {sha} archive, preserved profile and rolled back")


if __name__ == "__main__":
    assert os.geteuid() != 0
    with tempfile.TemporaryDirectory() as folder:
        verify(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), sys.argv[3], Path(folder))
