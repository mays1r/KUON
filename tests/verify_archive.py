"""Exercise an actual git archive using only the published 0.2.3 update engine."""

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
        "746c97ef6675cbb3346f46c196d036676f0884eed9918462fac11536616cafc9")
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
    assert (base / "VERSION").read_text().strip() == "0.2.3"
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
                       windowMotion=True, compactPanel=True, terminal="foot.desktop", browserKey="S")
    personal.atomic(path.with_name("desktop.json"), desktop.validate(preferences))
    personal.save(path, "winMode", "gestures")
    personal.save(path, "showDate", True)
    personal.save(path, "panelAccent", True)
    personal.save(path, "occupiedOnly", True)
    personal.atomic(path.with_name("workspaces.json"), {"style": "numbers"})
    before = {p: p.read_bytes() for p in path.parent.rglob("*") if p.is_file()}
    payload = (Path(__file__).resolve().parents[1] / "installer/payload.json").read_bytes()

    def request(url, output=None):
        if output is None:
            assert url == f"https://raw.githubusercontent.com/mays1r/KUON/{sha}/installer/payload.json"
            return payload
        assert url == f"https://codeload.github.com/mays1r/KUON/tar.gz/{sha}"
        with archive.open("rb") as source:
            shutil.copyfileobj(source, output)

    tag = "v0.3.0"
    with (patch.object(release, "latest", return_value=dict(sha=sha, tag=tag, notes="test")),
          patch.object(release, "request", side_effect=request)):
        result = updates.result(["install", tag, sha])
    assert result["ok"] and result["installed"] == "0.3.0" and result["previous"] == "0.2.3", result
    # The new interpreter must read the existing v1 preferences verbatim.
    new = sp.check_output([sys.executable, "-IB", "-c", """
import json, sys
sys.path.insert(0, sys.argv[1])
import runtime, personal, desktop
p = runtime.profile_path()
original = desktop.read(p)
options = desktop.presentation(p, original)
assert options["occupiedOnly"] and "workspaceStyle" not in options
assert not p.with_name("plugins.json").exists()
catalog = options["plugins"]["catalog"]
assert [s["id"] for s in catalog] == ["system", "network"]
assert all(s["available"] and not s["state"]["enabled"] for s in catalog)
assert options["winMode"] == "gestures"
assert options["showDate"] and options["panelAccent"] and not options["listStart"]
assert (runtime.ROOT / "shell/assets/eclipse.svg").is_file()
keys = desktop.bindings(original).splitlines()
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
personal.save(p, "plugin", ["system", "enabled", True])
personal.save(p, "plugin", ["network", "move", -1])
""", str(base / "lib")], check=True)
    plugin_file = path.with_name("plugins.json")
    before[plugin_file] = plugin_file.read_bytes()
    item = json.loads(before[plugin_file])["items"][1]
    assert item["id"] == "system" and item["enabled"] and item["options"]["interval"] == 5
    restored = updates.result(["rollback", result["backup"]])
    assert restored["ok"] and restored["installed"] == "0.2.3", restored
    assert runtime.read_profile(path) == profile and personal.read(companion) == state
    assert all(p.read_bytes() == contents for p, contents in before.items())
    assert desktop.read(path) == preferences
    assert desktop.win_mode(path) == "gestures" and desktop.interface(path)["showDate"]
    assert desktop.interface(path)["occupiedOnly"]
    assert {p for p in path.parent.rglob("*") if p.is_file()} == set(before)
    assert (base / "shell/assets/eclipse.svg").is_file()
    assert not (base / "lib/plugins.py").exists()
    print(f"PASS  Published 0.2.3 engine accepted full {sha} archive, preserved profile and rolled back")


if __name__ == "__main__":
    assert os.geteuid() != 0
    with tempfile.TemporaryDirectory() as folder:
        verify(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), sys.argv[3], Path(folder))
