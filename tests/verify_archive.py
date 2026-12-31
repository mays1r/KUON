"""Exercise an actual git archive using only the published 0.2.1 update engine."""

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
        "f81ab10869200645f75bc09db29d7d83fe7d0a5e6f01de5846e7ea6ae1e1ba79")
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
    assert (base / "VERSION").read_text().strip() == "0.2.1"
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
    before = {p: p.read_bytes() for p in path.parent.rglob("*") if p.is_file()}
    payload = (Path(__file__).resolve().parents[1] / "installer/payload.json").read_bytes()

    def request(url, output=None):
        if output is None:
            assert url == f"https://raw.githubusercontent.com/mays1r/KUON/{sha}/installer/payload.json"
            return payload
        assert url == f"https://codeload.github.com/mays1r/KUON/tar.gz/{sha}"
        with archive.open("rb") as source:
            shutil.copyfileobj(source, output)

    tag = "v0.2.2"
    with (patch.object(release, "latest", return_value=dict(sha=sha, tag=tag, notes="test")),
          patch.object(release, "request", side_effect=request)):
        result = updates.result(["install", tag, sha])
    assert result["ok"] and result["installed"] == "0.2.2" and result["previous"] == "0.2.1", result
    # The new interpreter must read the existing v1 preferences verbatim.
    # A new panel preference must not change the old desktop schema.
    new = sp.check_output([sys.executable, "-IB", "-c", """
import json, sys
sys.path.insert(0, sys.argv[1])
import runtime, personal, desktop
p = runtime.profile_path()
original = desktop.read(p)
assert not p.with_name("workspaces.json").exists()
assert desktop.presentation(p, original)["workspaceStyle"] == "numbers"
assert not desktop.presentation(p, original)["occupiedOnly"]
assert desktop.presentation(p, original)["winMode"] == "gestures"
assert desktop.presentation(p, original)["showDate"] and desktop.presentation(p, original)["panelAccent"]
assert desktop.presentation(p, original)["listStart"] is False
keys = desktop.bindings(original).splitlines()
assert sum(line.strip().startswith("Mod+S ") for line in keys) == 1
assert any("Mod+S " in line and line.endswith("// browser") for line in keys)
assert any("Mod+I " in line and line.endswith("// settings") for line in keys)
personal.save(p, "workspaceStyle", "icons")
assert desktop.workspace_style(p) == "icons" and desktop.win_mode(p) == "gestures"
print(json.dumps([runtime.read_profile(p), personal.read(p.with_name("personal.json")), desktop.read(p)]))
""", str(base / "lib")])
    assert json.loads(new) == [profile, state, preferences]
    assert not (home / ".local/share/icons").exists()
    assert all(p.read_bytes() == contents for p, contents in before.items())
    styles = path.with_name("workspaces.json")
    extra = {styles: styles.read_bytes()}
    restored = updates.result(["rollback", result["backup"]])
    assert restored["ok"] and restored["installed"] == "0.2.1", restored
    assert runtime.read_profile(path) == profile and personal.read(companion) == state
    assert all(p.read_bytes() == contents for p, contents in before.items())
    assert desktop.read(path) == preferences
    assert desktop.win_mode(path) == "gestures" and desktop.interface(path)["showDate"]
    assert {p for p in path.parent.rglob("*") if p.is_file()} == set(before) | set(extra)
    assert all(p.read_bytes() == contents for p, contents in extra.items())
    print(f"PASS  Published 0.2.1 engine accepted full {sha} archive, preserved profile and rolled back")


if __name__ == "__main__":
    assert os.geteuid() != 0
    with tempfile.TemporaryDirectory() as folder:
        verify(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), sys.argv[3], Path(folder))
