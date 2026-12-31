#!/usr/bin/python3 -B
"""Run both released installer paths against a throwaway home, offline."""

import errno
import json
import os
from pathlib import Path
import subprocess as sp
import sys
import tempfile
from types import SimpleNamespace
from unittest.mock import patch

from test_install import REPO, inventory, runtime, snapshot, transaction
from test_release import ROOT, SHA, TAG, archive
import personal
import release
import session
import updates


def run(checkout, home, command, *args):
    return sp.run([checkout / command, *args], cwd=home, env=dict(os.environ, HOME=str(home)),
                  check=True, timeout=30, text=True, stdout=sp.PIPE).stdout


def verify(home, old):
    base = home / ".local/share/kuon"
    profile = home / ".config/kuon/settings.json"
    profile.parent.mkdir(parents=True)
    profile.write_text(json.dumps(dict(runtime.DEFAULTS, language="en", wallpaper="grid",
                                      favorites=["foot.desktop", "mpv.desktop"], animations=False)))
    personal.atomic(profile.with_name("win.json"), {"mode": "gestures"})
    personal.atomic(profile.with_name("workspaces.json"), {"style": "numbers"})
    config = snapshot(profile.parent, True)
    external = home / ".local/bin/niri"
    external.parent.mkdir(parents=True)
    external.write_text("unrelated local niri\n")
    initial = snapshot(external.parent, True)
    run(old, home, "install")
    before = snapshot(home, True)
    installed_old = snapshot(base)
    desired = inventory.verified_source()
    plan = transaction.plan(home, desired, desired["files"])
    assert plan.old["release"] == "0.3.0" and plan.new["release"] == "1.0.0"
    changed = {name for name, h in desired["files"].items() if plan.old["files"].get(name) != h}
    assert set(plan.writes) == changed and not plan.deletes
    assert {"lib/plugins.py", "shell/services/Extensions.qml", "shell/plugins/Plugin.qml"} <= changed
    assert "shell/assets/eclipse.svg" not in changed
    assert {"shell/assets/mark.svg", "shell/assets/cat.png", "shell/assets/kitten.jpg",
            "shell/assets/sakura.svg", "shell/plugins/Cat.qml", "shell/nimb/Monitors.qml"} <= changed
    assert "shell/assets/higan.png" not in changed
    assert not any(name.startswith(("niri/", "shell/start/")) for name in changed)
    run(REPO, home, "install", "--check")
    assert snapshot(home, True) == before

    # Force the last rename to fail after adding the new directories and
    # modifying existing files. Recovery must restore the entire prior tree.
    replace = os.replace
    def fail_manifest(src, dst):
        if Path(dst).name == inventory.MARKER and "new" in Path(src).parts:
            raise OSError("fixture: manifest rename")
        replace(src, dst)

    with patch.object(transaction.os, "replace", side_effect=fail_manifest):
        try:
            transaction.apply(plan, inventory.SOURCE)
        except OSError as e:
            assert str(e) == "fixture: manifest rename"
        else:
            raise AssertionError("Failed to exercise rollback")
    assert snapshot(home, True) == before
    run(REPO, home, "install")
    assert (base / "VERSION").read_text().strip() == "1.0.0"
    assert not transaction.plan(home, desired, desired["files"]).changed
    saved, = (base.parent / ".kuon-backups").glob("0.3.0-*")
    backups = {f.relative_to(saved).as_posix() for f in saved.rglob("*") if f.is_file()}
    assert backups == (changed & plan.old["files"].keys()) | {inventory.MARKER}
    for name in backups:
        assert inventory.digest(saved / name) == before[".local/share/kuon/" + name][0]
    state = snapshot(home, True)
    run(REPO, home, "install")
    assert snapshot(home, True) == state
    assert snapshot(profile.parent, True) == config
    run(REPO, home, "uninstall")
    assert not base.exists()
    run(old, home, "install")  # documented manual rollback after a successful upgrade
    assert snapshot(base) == installed_old
    assert snapshot(profile.parent, True) == config
    run(REPO, home, "install")
    assert json.loads(profile.with_name("win.json").read_text()) == {"mode": "gestures"}
    assert snapshot(profile.parent, True) == config
    assert snapshot(external.parent, True) == initial
    print(f"PASS  v0.3.0 → 1.0.0, {len(changed)} writes, rollback on failure, backups, repeat, "
          "remove and restore v0.3.0, profile and local Niri untouched")


def verify_updater(home, old, work):
    """Run 1.0.0's actual update engine on a real 0.3.0 installation.

    Only the network is substituted. The candidate has no public tag yet.
    """
    home.mkdir()
    work.mkdir()
    profile = home / ".config/kuon/settings.json"
    profile.parent.mkdir(parents=True)
    profile.write_text(json.dumps(dict(runtime.DEFAULTS, language="en", wallpaper="higan",
                                      favorites=["foot.desktop"], animations=False)))
    run(old, home, "install")
    base = home / ".local/share/kuon"
    frozen = session.session_copy(base, work)
    # An imported image lives outside the managed payload, even after downgrade.
    personal.save(profile, "import", str(inventory.SOURCE / "shell/assets/city.jpg"))
    (base / "shell/local.qml").write_text("unmanaged\n")
    (home / ".config-angelos").mkdir()
    (home / ".config-angelos/keep").write_text("untouched\n")
    original = snapshot(home, True)
    before = snapshot(base)
    active = snapshot(frozen, True)
    config = snapshot(profile.parent, True)
    desired = inventory.verified_source()
    data = inventory.INVENTORY.read_bytes()
    items = [(ROOT + "/kuon/" + name, (inventory.SOURCE / name).read_bytes())
             for name in desired["files"]]
    items += [(ROOT + "/installer/payload.json", data),
              (ROOT + "/installer/main.py", b"raise RuntimeError('remote code executed')")]
    packed = archive(items)

    def request(url, output=None):
        if output is None:
            assert url == f"https://raw.githubusercontent.com/mays1r/KUON/{SHA}/installer/payload.json"
            return data
        assert url == f"https://codeload.github.com/mays1r/KUON/tar.gz/{SHA}"
        output.write(packed)

    replace = os.replace
    def fail_last(src, dst):
        if Path(dst) == base / inventory.MARKER and "new" in Path(src).parts:
            raise OSError(errno.ENOSPC, "fixture: disk full during commit")
        replace(src, dst)

    args = ["install", TAG, SHA]
    with (patch.dict(os.environ, HOME=str(home), KUON_PREVIEW="0", KUON_WORK=str(work)),
          patch.object(runtime, "ROOT", frozen),
          patch.object(release, "latest", return_value=dict(sha=SHA, tag=TAG, notes="test")),
          patch.object(release, "request", side_effect=request) as network):
        assert updates.result(["check"])["newer"]
        assert updates.result(["install", TAG, "f" * 40])["error"] == "changed"
        with patch.object(updates.shutil, "disk_usage", return_value=SimpleNamespace(free=1)):
            assert updates.result(args)["error"] == "space"
        network.assert_not_called()
        with patch.object(release, "request", side_effect=[data, ConnectionError()]):
            assert updates.result(args)["error"] == "network"
        with patch.object(runtime, "dependencies", side_effect=ValueError("missing dependency")):
            status = updates.result(args)
            assert status["error"] == "dependency" and status["detail"] == "missing dependency"
        assert snapshot(home, True) == original
        with patch.object(transaction.os, "replace", side_effect=fail_last):
            assert updates.result(args)["error"] == "space"
        assert snapshot(home, True) == original, "late failure lost data"
        result = updates.result(args)
        assert result["ok"] and result["installed"] == "1.0.0", result
        assert result["previous"] == "0.3.0" and result["backup"]
        assert inventory.build(frozen)["release"] == "0.3.0"
        assert snapshot(frozen, True) == active and snapshot(profile.parent, True) == config
        assert not transaction.plan(home, desired, desired["files"]).changed
        assert updates.result(["status"]) == result
        network.reset_mock()
        assert updates.result(["rollback", "../../escape"])["error"] == "changed"
        backup = base.parent / ".kuon-backups" / result["backup"] / "VERSION"
        previous = backup.read_bytes()
        backup.write_text("modified")
        undo = ["rollback", result["backup"]]
        assert updates.result(undo)["error"] == "integrity"
        assert not transaction.plan(home, desired, desired["files"]).changed
        backup.write_bytes(previous)
        restored = updates.result(undo)
        assert restored["ok"] and restored["installed"] == "0.3.0", restored
        network.assert_not_called()
    assert snapshot(base) == before and snapshot(frozen, True) == active
    assert snapshot(profile.parent, True) == config
    assert (home / ".config-angelos/keep").read_text() == "untouched\n"
    assert not list(base.parent.glob(".kuon-stage-*"))
    assert not list(base.parent.glob(".kuon-update-*"))
    print("PASS  Updater 0.3.0 → candidate → 0.3.0, pinned archive, network, dependency, late disk "
          "failure, tampered backup refused, running snapshot and custom image unchanged")


if __name__ == "__main__":
    assert os.geteuid() != 0
    previous = Path(sys.argv[1]).resolve(strict=True)
    assert inventory.digest(previous / "installer/payload.json") == (
        "7f68f98b7ffd61f2e222d3cee9a6e87059d7c5ad8c2f0dd19e52d4486488f514")
    with tempfile.TemporaryDirectory() as tmp:
        verify(Path(tmp), previous)
    with tempfile.TemporaryDirectory() as tmp:
        verify_updater(Path(tmp) / "home", previous, Path(tmp) / "run")
