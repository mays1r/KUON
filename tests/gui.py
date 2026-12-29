#!/usr/bin/python3 -B
"""Integration suite. Requires Xvfb, xdotool, grim and the real runtime."""

import json
import os
from pathlib import Path
import struct
import time

from nested import Nested, REPO, until


def key_view(session, key, view):
    session.key(key)
    session.expect(view)
    time.sleep(.23)


def check_windows(d):
    d.click(54, 745)
    d.expect("start")
    time.sleep(.25)
    d.key("Return")  # first suggested favorite is the installed Foot entry
    d.expect("")
    until(lambda: len(d.ipc("Windows")) == 1, what="Start launched Foot")
    first = d.ipc("Windows")[0]
    assert first["app_id"] == "foot"
    key_view(d, "Alt_L+space", "search")
    d.x("type", "--delay", 18, "kuon-no-such-program")
    d.key("Return")
    assert d.status()["view"] == "search"
    d.key("ctrl+a")
    d.x("type", "--delay", 24, "foot")
    d.x("key", "Down", "Up", "Return")
    d.expect("")
    until(lambda: len(d.ipc("Windows")) == 2, what="Search launched Foot")
    time.sleep(.25)
    windows = d.ipc("Windows")
    assert all(w["app_id"] == "foot" for w in windows)
    assert all(w["layout"]["window_size"] == [665, 702] for w in windows), windows
    assert d.status()["windows"] == 2
    d.key("Alt_L+Left")
    until(lambda: d.ipc("FocusedWindow")["id"] == first["id"], what="keyboard focus")
    d.click(480, 746)
    until(lambda: d.ipc("FocusedWindow")["id"] != first["id"], what="panel focus")
    d.key("Alt_L+Shift_L+f")
    until(lambda: d.ipc("FocusedWindow")["layout"]["window_size"] == [1366, 768], what="fullscreen")
    d.key("Alt_L+Shift_L+f")
    d.key("Alt_L+v")
    until(lambda: d.ipc("FocusedWindow")["is_floating"], what="floating")
    d.key("Alt_L+v")
    d.click(190, 747)
    until(lambda: any(s["idx"] == 2 and s["is_active"] for s in d.ipc("Workspaces")), what="workspace")
    time.sleep(.25)
    print("PASS  Start, separate search, two real windows, 50/50, focus, fullscreen, floating, workspaces")


def check_nimb(d):
    d.move(680, 744)
    d.expect("nimb")
    time.sleep(.25)
    d.move(682, 724)  # transparent seam above the trigger
    time.sleep(.4)
    assert d.status()["view"] == "nimb"
    d.move(680, 660)
    time.sleep(.4)
    assert d.status()["view"] == "nimb"
    d.move(70, 75)
    left = time.monotonic()
    time.sleep(.12)
    assert d.status()["view"] == "nimb"
    until(lambda: not d.status()["view"], interval=.01, what="leave timer")
    delay = time.monotonic() - left
    assert .18 <= delay < .55, delay
    d.move(683, 746)  # reverse an in-flight close
    d.expect("nimb")
    time.sleep(.38)
    assert d.status()["view"] == "nimb"
    d.key("Escape")
    d.expect("")
    d.move(300, 400)
    d.click(682, 746)
    d.expect("nimb")
    d.move(200, 400)
    d.expect("")
    print(f"PASS  Nimb seam, leave ({delay*1000:.0f} ms observed), re-entry, Escape and click")


def check_prefs(d):
    key_view(d, "Alt_L+i", "settings")
    d.click(758, 355)
    d.click(405, 277)
    d.click(903, 310)
    d.click(985, 464)
    until(lambda: not d.status()["motion"], what="reduced motion")
    d.key("Escape")
    d.expect("")
    profile = json.loads(d.profile.read_text())
    assert profile["language"] == "en" and profile["wallpaper"] == "grid" and not profile["animations"]
    d.checked_log()
    d.restart()
    state = d.status()
    assert state["lang"] == "en" and state["wallpaper"] == "grid" and not state["motion"]
    assert not state["profileError"] and not state["light"]
    key_view(d, "Alt_L+i", "settings")
    d.click(758, 288)
    d.click(405, 277)
    d.click(652, 310)
    d.click(985, 464)
    d.key("Escape")
    d.expect("")
    until(lambda: d.status()["motion"], what="motion restored")
    assert not (d.home / ".config/kuon").exists()
    print("PASS  Profile, RU/EN, wallpaper and reduced motion across shell restart")


def check_super(d):
    # Test real Super chords on the nested backend, with only its modifier overridden.
    test_kdl = d.work / "super.kdl"
    config = REPO / "kuon/niri/preview.kdl"
    test_kdl.write_text(f'include {json.dumps(str(config))}\ninput {{ mod-key-nested "Super"; }}\n')
    d.run_cmd("niri", "validate", "-c", test_kdl)
    d.action("LoadConfigFile", path=str(test_kdl))
    time.sleep(.45)
    d.key("Super_L")
    time.sleep(.2)
    assert not d.status()["view"]
    for key, view in [("space", "search"), ("i", "settings"), ("a", "start")]:
        key_view(d, "Super_L+" + key, view)
        d.key("Escape")
        d.expect("")
    before = len(d.ipc("Windows"))
    d.key("Super_L+Return")
    until(lambda: len(d.ipc("Windows")) == before + 1, what="Super+Enter")
    assert not d.status()["view"]
    d.key("Super_L+3")
    d.action("LoadConfigFile", path=str(config))
    time.sleep(.5)
    print("PASS  Injected Super+A/Space/I/Enter, unbound bare Super (nested backend)")


def check_sizes(d):
    for width, height, scale in [(1366, 768, 1), (1366, 768, 1.25), (1366, 768, 1.5), (1920, 1080, 1)]:
        d.size(width, height, scale)
        for key, view in (("a", "start"), ("space", "search"), ("i", "settings"), ("n", "nimb")):
            key_view(d, "Alt_L+" + key, view)
            out = d.work / "check.png"
            d.run_cmd("grim", out)
            png = out.read_bytes()
            assert png[:8] == b"\x89PNG\r\n\x1a\n"
            w, h = struct.unpack(">II", png[16:24])
            assert abs(w - width) <= 2 and abs(h - height) <= 2, (w, h)
            d.key("Escape")
            d.expect("")
        print(f"PASS  Real layer maps and PNG capture at {width}x{height}, {scale*100:.0f}%")


def check_cycles(d):
    pid = d.pid()
    for _ in range(6):
        for key in ("a", "space", "n", "i"):
            d.key("Alt_L+" + key)
    key_view(d, "Alt_L+a", "start")
    d.key("Escape")
    d.expect("")
    assert d.pid() == pid
    assert len(d.ipc("Layers")) == 2
    d.checked_log()
    print("PASS  Rapid switches, single shell and no stuck overlay")


def main():
    assert os.geteuid() != 0, "Run as an ordinary user"
    with Nested() as desktop:
        check_windows(desktop)
        check_nimb(desktop)
        check_prefs(desktop)
        check_super(desktop)
        check_sizes(desktop)
        check_cycles(desktop)
        key_view(desktop, "Alt_L+a", "start")
        desktop.x("key", "--delay", 40, "Tab", "Down", "Down", "Down", "Return", "Return")
        assert desktop.group.poll() is None
        desktop.x("key", "--delay", 60, "Down", "Return")
        assert desktop.group.wait(7) == 0
        assert not desktop.sock.parent.exists()
        print("PASS  Confirmed nested logout, temporary profile removed")


if __name__ == "__main__":
    main()
