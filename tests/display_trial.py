"""Exercise the real watchdog against an isolated winit output, never a host monitor."""

import json
import os
import subprocess as sp
import sys
import time

from nested import REPO, until


def check(d):
    def info():
        return d.ipc("Outputs")["winit"]

    initial = info()
    mode = initial["modes"][initial["current_mode"]]
    original = initial["logical"]
    assert original["scale"] == 1 and d.sock.is_relative_to(d.work)
    home = d.work / "watchdog"
    profile = home / ".config/kuon/settings.json"
    profile.parent.mkdir(parents=True)
    saved = profile.with_name("outputs.json")
    candidate = dict(mode=[mode[k] for k in ("width", "height", "refresh_rate")],
                     scale=1.25, rotation=original["transform"])
    command = [sys.executable, "-IB", REPO / "kuon/lib/display.py"]
    trial = [*command, "try", "winit", json.dumps(candidate)]
    env = dict(d.env, HOME=str(home), KUON_PROFILE=str(profile), KUON_PREVIEW="1")
    assert json.loads(sp.check_output(trial, env=env))["status"] == "error"
    assert info()["logical"] == original and not saved.exists()
    # The helper alone sees a disposable login directory and the nested Niri socket.
    env["KUON_PREVIEW"] = "0"
    with sp.Popen(trial, stdin=sp.PIPE, stdout=sp.PIPE, text=True, env=env) as process:
        first = json.loads(process.stdout.readline())
        assert first == {"status": "confirm", "seconds": 15}, first
        start = time.monotonic()
        assert info()["logical"]["scale"] == 1.25 and not saved.exists()
        process.wait(timeout=21)
        assert json.loads(process.stdout.readline())["status"] == "reverted"
        assert time.monotonic() - start >= 14.9
        assert info()["logical"] == original and not saved.exists()
    with sp.Popen(trial, stdin=sp.PIPE, stdout=sp.PIPE, text=True, env=env) as process:
        assert json.loads(process.stdout.readline())["status"] == "confirm"
        data, _ = process.communicate("keep\n", timeout=5)
        assert json.loads(data)["status"] == "saved"
        assert list(json.loads(saved.read_text())["outputs"].values()) == [candidate]
    d.size(1366, 768)
    sp.run([*command, "restore"], check=True, stdout=sp.PIPE, env=env, timeout=6)
    until(lambda: info()["logical"]["scale"] == 1.25, what="read back confirmed display settings")
    d.size(1366, 768)
    assert info()["logical"] == original
    print("PASS  Isolated Niri trial, 15 s automatic restore, confirmation and login replay")


if __name__ == "__main__":
    from nested import Nested
    with Nested() as display:
        check(display)
