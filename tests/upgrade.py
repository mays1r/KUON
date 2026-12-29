#!/usr/bin/python3 -B
"""Run both released installer paths against a throwaway home, offline."""

import json
import os
from pathlib import Path
import subprocess as sp
import sys
import tempfile
from unittest.mock import patch

from test_install import REPO, inventory, runtime, snapshot, transaction


def run(checkout, home, command, *args):
    return sp.run([checkout / command, *args], cwd=home, env=dict(os.environ, HOME=str(home)),
                  check=True, timeout=30, text=True, stdout=sp.PIPE).stdout


def verify(home, old):
    base = home / ".local/share/kuon"
    profile = home / ".config/kuon/settings.json"
    profile.parent.mkdir(parents=True)
    profile.write_text(json.dumps(dict(runtime.DEFAULTS, language="en", wallpaper="grid",
                                      favorites=["foot.desktop", "mpv.desktop"], animations=False)))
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
    assert plan.old["release"] == "0.1.0" and plan.new["release"] == "0.1.1"
    changed = {name for name, h in desired["files"].items() if plan.old["files"].get(name) != h}
    assert set(plan.writes) == changed and not plan.deletes
    assert "shell/assets/higan.png" not in changed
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
    assert (base / "VERSION").read_text().strip() == "0.1.1"
    assert not transaction.plan(home, desired, desired["files"]).changed
    saved, = (base.parent / ".kuon-backups").glob("0.1.0-*")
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
    assert snapshot(external.parent, True) == initial
    print(f"PASS  v0.1.0 → 0.1.1, {len(changed)} writes, rollback on failure, backups, repeat, "
          "remove and restore v0.1.0, profile and local Niri untouched")


if __name__ == "__main__":
    assert os.geteuid() != 0
    previous = Path(sys.argv[1]).resolve(strict=True)
    assert inventory.digest(previous / "installer/payload.json") == (
        "c0fd3c0ae4ef995edf81f894c735982591d16e0b99aa383e3b65546ec6220150")
    with tempfile.TemporaryDirectory() as tmp:
        verify(Path(tmp), previous)
