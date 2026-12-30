"""Exercise an actual git archive using only the published 0.1.2 update engine."""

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
        "18dec3810c2167fe80b007e9c5d2ffe71342dbfe4a3c3689afd6f8eeab38016c")
    os.environ.update(HOME=str(home), KUON_PREVIEW="0")
    sp.run([old / "install"], check=True, cwd=home, stdout=sp.PIPE)
    base = home / ".local/share/kuon"
    sys.path.insert(0, str(base / "lib"))
    import devices
    import personal
    import release
    import runtime
    import session
    import updates
    assert Path(updates.__file__).resolve().parent == base / "lib"
    assert (base / "VERSION").read_text().strip() == "0.1.2"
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
    before = {p: p.read_bytes() for p in path.parent.rglob("*") if p.is_file()}
    payload = (Path(__file__).resolve().parents[1] / "installer/payload.json").read_bytes()

    def request(url, output=None):
        if output is None:
            assert url == f"https://raw.githubusercontent.com/mays1r/KUON/{sha}/installer/payload.json"
            return payload
        assert url == f"https://codeload.github.com/mays1r/KUON/tar.gz/{sha}"
        with archive.open("rb") as source:
            shutil.copyfileobj(source, output)

    tag = "v0.2.0"
    with (patch.object(release, "latest", return_value=dict(sha=sha, tag=tag, notes="test")),
          patch.object(release, "request", side_effect=request)):
        result = updates.result(["install", tag, sha])
    assert result["ok"] and result["installed"] == "0.2.0" and result["previous"] == "0.1.2", result
    # A fresh interpreter represents the new login. Check the new sidecar's
    # inherited motion setting before and after an explicit 0.2.0-only change.
    new = sp.check_output([sys.executable, "-IB", "-c", """
import json, sys
sys.path.insert(0, sys.argv[1])
import runtime, personal, desktop
p = runtime.profile_path()
data = desktop.read(p)
assert data["start"] == "compact" and data["windowMotion"] is False
personal.save(p, "start", "expanded")
assert desktop.read(p)["start"] == "expanded"
print(json.dumps([runtime.read_profile(p), personal.read(p.with_name("personal.json"))]))
""", str(base / "lib")])
    assert json.loads(new) == [profile, state]
    assert all(p.read_bytes() == contents for p, contents in before.items())
    restored = updates.result(["rollback", result["backup"]])
    assert restored["ok"] and restored["installed"] == "0.1.2", restored
    assert runtime.read_profile(path) == profile and personal.read(companion) == state
    assert all(p.read_bytes() == contents for p, contents in before.items())
    assert path.with_name("desktop.json").exists()
    print(f"PASS  Published 0.1.2 engine accepted full {sha} archive, migrated profile and rolled back")


if __name__ == "__main__":
    assert os.geteuid() != 0
    with tempfile.TemporaryDirectory() as folder:
        verify(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), sys.argv[3], Path(folder))
