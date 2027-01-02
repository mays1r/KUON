#!/usr/bin/python3 -B
"""Integration suite. Requires Xvfb, xdotool, grim and the real runtime."""

from functools import partial
import json
import os
from pathlib import Path
import shlex
import shutil
import struct
import time

from measure import Probe
from nested import Nested, REPO, until


def key_view(session, key, view):
    session.key(key)
    session.expect(view)
    time.sleep(.32)


def check_windows(d):
    d.click(54, 745)
    d.expect("start")
    time.sleep(.25)
    d.key("Down")  # Search → Terminal on the quick actions panel
    d.key("Return")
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
    assert all(w["layout"]["window_size"] == [665, 676] for w in windows), windows
    assert d.status()["windows"] == 2
    d.key("Alt_L+Left")
    until(lambda: d.ipc("FocusedWindow")["id"] == first["id"], what="keyboard focus")
    assert d.status()["visibleSpaces"] == [1] and "workspaceStyle" not in d.status()
    d.click(422, 746)
    until(lambda: d.ipc("FocusedWindow")["id"] != first["id"], what="panel focus")
    # Both points are inside the transparent part of the persistent surface.
    d.click(599, 94)
    until(lambda: d.ipc("FocusedWindow")["id"] == first["id"], what="left click-through")
    d.click(758, 94)
    until(lambda: d.ipc("FocusedWindow")["id"] != first["id"], what="right click-through")
    d.key("Alt_L+n")
    d.expect("nimb")
    d.click(213, 305)
    d.expect("")
    until(lambda: (d.ipc("FocusedWindow") or {}).get("id") == first["id"], what="outside window click")
    d.key("Alt_L+f")
    until(lambda: d.ipc("FocusedWindow")["layout"]["window_size"] == [1366, 768], what="fullscreen")
    time.sleep(.4)
    d.move(683, 10)
    time.sleep(.32)
    assert not d.status()["view"] and d.ipc("FocusedWindow")
    d.move(605, 400)
    d.key("Alt_L+f")
    d.key("Alt_L+Shift_L+space")
    until(lambda: d.ipc("FocusedWindow")["is_floating"], what="floating")
    d.key("Alt_L+Shift_L+space")
    check_switcher(d)
    d.key("Alt_L+2")
    until(lambda: d.status()["visibleSpaces"] == [1, 2], what="active + occupied")
    d.click(158, 747)
    until(lambda: d.status()["visibleSpaces"] == [1], what="remove inactive empty workspace")
    d.key("Alt_L+2")
    until(lambda: any(s["idx"] == 2 and s["is_active"] for s in d.ipc("Workspaces")), what="workspace")
    time.sleep(.25)
    print("PASS  Start, separate search, two real windows, 50/50, focus, fullscreen, floating, workspaces")


def check_nimb(d):
    assert d.status()["motion"], "fresh profiles should animate"
    island, = [s for s in d.ipc("Layers") if s["namespace"] == "kuon-nimb"]
    assert island["layer"] == "Top" and island["keyboard_interactivity"] == "None"
    d.key("Alt_L+n")
    d.expect("nimb")
    d.click(325, 355)
    d.expect("")
    time.sleep(.23)
    d.move(680, 744)
    time.sleep(.28)
    assert not d.status()["view"], "bottom duplicate"
    d.move(680, 12)
    d.expect("nimb")
    time.sleep(.25)
    d.move(682, 34)  # boundary between handle and controls
    time.sleep(.4)
    assert d.status()["view"] == "nimb"
    d.move(680, 138)
    time.sleep(.4)
    assert d.status()["view"] == "nimb"
    d.move(70, 75)
    left = time.monotonic()
    time.sleep(.12)
    assert d.status()["view"] == "nimb"
    until(lambda: not d.status()["view"], interval=.01, what="leave timer")
    delay = time.monotonic() - left
    assert .18 <= delay < .55, delay
    time.sleep(.045)
    d.move(683, 12)  # reverse an in-flight close
    d.expect("nimb")
    time.sleep(.38)
    assert d.status()["view"] == "nimb"
    d.key("Escape")
    d.expect("")
    d.move(300, 400)
    d.click(682, 12)
    d.expect("nimb")
    d.move(200, 400)
    d.expect("")
    time.sleep(.22)
    probe = Probe(d)
    try:
        time.sleep(.18)
        # A pure opacity animation would affect all three points together.
        # The seam appears while the shoulder and lower edge are still wallpaper.
        def extent():
            return probe.strip(610, 34, 254), probe.strip(458, 34)
        off, edge = extent()
        probe.hover(True)
        def partial():
            now, side = extent()
            return now[0] - off[0] >= 12 and now[-12:] == off[-12:] and side == edge
        until(partial, interval=.003, timeout=1, what="intermediate Nimb mask on open")
        until(lambda: extent()[1][0] >= 160, what="full Nimb width")
        assert extent()[0][-12:] != off[-12:], "full Nimb height"
        probe.hover(False)
        until(partial, interval=.003, timeout=1, what="intermediate Nimb mask on close")
        until(lambda: extent() == (off, edge), what="restored desktop")
        # Repeatedly reverse a close before its final frame, without waiting
        # for the compositor to destroy or reconfigure a surface.
        for _ in range(8):
            probe.hover(True)
            d.expect("nimb")
            time.sleep(.09)
            probe.hover(False)
            until(lambda: not d.status()["view"], interval=.01, what="automatic close")
            time.sleep(.035)
        probe.hover(True)
        d.expect("nimb")
        until(lambda: extent()[1][0] >= 160, what="reopened Nimb")
        assert max(probe.strip(610, 34)[:2]) >= 160
        d.key("Escape")
        d.expect("")
        time.sleep(.25)
        assert not d.status()["view"], "Escape immediately reopened on hover"
        probe.hover(False)
    finally:
        probe.close(probe.display)
    print(f"PASS  Nimb geometry, seam, leave ({delay*1000:.0f} ms observed), re-entry, Escape and click")


def settings_page(d, term, slug):
    d.key("ctrl+f")
    d.key("ctrl+a")
    d.x("type", "--delay", 20, term)
    d.key("Return")
    until(lambda: d.status()["page"] == slug, what=f"settings search {term} → {slug}")
    time.sleep(.25)


def pointer_click(d, x, y):
    # Follow a short pointer path. Smithay releases a dismissed xdg_popup
    # grab on the next motion event (a single XTest warp can be swallowed).
    d.move(x - 5, y)
    time.sleep(.04)
    d.move(x, y)
    time.sleep(.08)
    d.click(x, y)


def check_plugins(d):
    def status():
        return d.status()["plugins"]

    def items():
        raw = json.loads(d.profile.with_name("extensions.json").read_bytes())
        return {item["id"]: item for item in raw["items"]}

    click = partial(pointer_click, d)
    pid = d.pid()
    until(lambda: status()["cpuReady"] and status()["memoryReady"] and status()["networkReads"] >= 2,
          what="shared sampler on fresh profile")
    assert status()["cat"] in ("sleep", "walk", "run", "jump")
    assert status()["right"] == ["cat"] and status()["nimb"] == ["system", "network"]
    click(1060, 746)
    until(lambda: d.status()["view"] == "plugin:cat", what="cat CPU popup")
    key_view(d, "Escape", "")

    key_view(d, "Alt_L+n", "nimb")
    click(550, 260)
    until(lambda: d.status()["nimbDetail"] == "system", what="system in Nimb")
    key_view(d, "Escape", "nimb")
    assert not d.status()["nimbDetail"]
    click(802, 260)
    until(lambda: d.status()["nimbDetail"] == "network", what="network in Nimb")
    click(823, 58)
    d.expect("settings")
    assert d.status()["page"] == "network"
    settings_page(d, "plugins", "plugins")
    click(468, 474)
    until(lambda: status()["left"] == ["system"], what="move system to panel")
    click(625, 474)
    until(lambda: items()["system"]["options"]["interval"] == 1, what="system cadence")
    click(794, 398)
    until(lambda: status()["loaded"] == ["system", "cat", "network"], what="move system up")
    click(794, 536)
    until(lambda: status()["loaded"] == ["system", "network", "cat"], what="move network up")
    click(873, 474)
    until(lambda: items()["network"]["options"]["units"] == "bits", what="bit rate option")
    click(538, 474)
    until(lambda: status()["right"] == ["network", "cat"], what="move network right")
    assert not status()["nimb"] and status()["cpuReady"] and not status()["errors"] and d.pid() == pid
    key_view(d, "Escape", "")

    click(244, 746)
    until(lambda: d.status()["view"] == "plugin:system", what="CPU popup")
    click(1198, 746)
    until(lambda: d.status()["view"] == "network", what="standard network menu")
    click(917, 746)
    until(lambda: d.status()["view"] == "plugin:network", what="network popup")
    click(801, 687)
    d.expect("settings")
    assert d.status()["page"] == "network"
    settings_page(d, "plugins", "plugins")
    click(923, 260)
    until(lambda: status()["loaded"] == ["network", "cat"], what="system unload")
    assert status()["cpuReady"], "cat must keep the shared CPU source alive"
    click(923, 398)
    until(lambda: status()["loaded"] == ["cat"], what="network unload")
    assert not status()["networkReads"] and status()["sampling"]
    click(923, 536)
    until(lambda: not status()["sampling"], what="last client unload")
    assert not status()["loaded"] and not status()["systemReads"]
    assert not any(item["enabled"] for item in items().values())
    # Leave the stock arrangement for the remaining panel and Nimb tests.
    click(413, 336)
    click(413, 474)
    until(lambda: all(items()[key]["position"] == "nimb" for key in ("system", "network")),
          what="return both monitors to Nimb")
    for y in (260, 398, 536):
        click(923, y)
    until(lambda: status()["right"] == ["cat"] and status()["nimb"] == ["system", "network"],
          what="re-enable modules")
    key_view(d, "Escape", "")
    assert d.pid() == pid and not d.status()["preferenceError"]
    d.checked_log()
    print("PASS  Cat, shared feeds, Nimb details, deep links, position, order, popups, unload and return")


def check_controls(d):
    def sizes():
        return sorted((w["id"], w["layout"]["window_size"]) for w in d.ipc("Windows"))

    click = partial(pointer_click, d)

    def view(name):
        until(lambda: d.status()["view"] == name, what="panel " + name)
        assert sizes() == before, "a menu changed the usable workspace"

    assert d.status()["compact"] and d.ipc("Windows")
    before = sizes()
    key_view(d, "Alt_L+a", "start")
    d.x("type", "--delay", 16, "foot")
    d.key("Down")
    view("search")
    click(90, 322)
    view("")
    key_view(d, "Alt_L+a", "start")
    d.x("key", "--delay", 35, "Home", "Down", "Down", "Down", "Down", "Return")
    view("start")
    d.x("type", "--delay", 16, "foot")
    view("start")
    click(586, 322)
    d.expect("")
    view("")
    # Right-aligned panel. The preview has no host audio, battery, or network.
    for x, name in ((1162, "audio"), (1198, "network"), (1234, "bluetooth"),
                    (1271, "power"), (1322, "calendar")):
        click(x, 746)
        view(name)
    click(1322, 746)
    view("")
    click(1234, 746)
    view("bluetooth")
    click(1040, 688)
    d.expect("settings")
    assert d.status()["page"] == "bluetooth"
    d.key("Escape")
    d.expect("")
    click(1198, 746)
    view("network")
    d.key("Escape")
    view("")
    click(1322, 746)
    view("calendar")
    click(825, 270)
    view("")
    assert [l["keyboard_interactivity"] for l in d.ipc("Layers") if l["namespace"]=="kuon-panel"] == ["None"]
    d.checked_log()
    print("PASS  Quick actions, type to search, compact catalog, popover switch, toggle, Escape, outside, deep link and window geometry")


def check_appearance(d):
    # Drive the real editor in a disposable profile. Neither preview nor a
    # cancelled palette should write anything or launch a new shell.
    path = d.profile.with_name("style.json")
    pid = d.pid()
    assert not path.exists()
    key_view(d, "Alt_L+i", "settings")
    settings_page(d, "palette", "style")

    def look(name, height, saved=False):
        def ready():
            s = d.status()
            if (s["palette"], s["panelHeight"]) != (name, height) or s["saving"]:
                return False
            if not saved:
                return not path.exists()
            return path.exists() and json.loads(path.read_bytes())["current"]["palette"] == name
        until(ready, what=f"{name} {height}px saved={saved}")
        time.sleep(.15)

    pointer_click(d, 593, 270)
    look("silver", 40)
    pointer_click(d, 649, 357)
    look("archive", 44)
    pointer_click(d, 909, 270)
    look("polar", 42)
    d.key("ctrl+Return")
    look("polar", 42, True)
    pointer_click(d, 756, 270)
    until(lambda: d.status()["palette"] == "claret", what="live theme")
    key_view(d, "Escape", "")
    look("polar", 42, True)
    key_view(d, "Alt_L+i", "settings")
    settings_page(d, "palette", "style")
    pointer_click(d, 452, 355)
    until(lambda: d.status()["palette"] == "archive", what="restore default colours")
    pointer_click(d, 860, 358)
    look("archive", 44, True)
    key_view(d, "Escape", "")
    assert d.pid() == pid and not d.status()["preferenceError"]
    d.checked_log()
    print("PASS  Live palettes, cancel, apply, exit without saving and restore defaults")


def check_prefs(d):
    def personal():
        return json.loads(d.profile.with_name("personal.json").read_text())

    original = REPO / "kuon/shell/assets/city.jpg"
    local = d.home / "My image #1.jpg"
    shutil.copyfile(original, local)
    assert d.status()["wallpaper"] == "mist" and d.status()["motion"]
    key_view(d, "Alt_L+i", "settings")
    assert d.status()["page"] == "home"
    d.click(492, 419)
    until(lambda: d.status()["page"] == "panel", what="Home to taskbar")
    time.sleep(.28)
    height = d.profile.with_name("panel.json")

    def set_height(expected):
        until(lambda: height.is_file() and json.loads(height.read_bytes())["height"] == expected
              and d.status()["panelHeight"] == expected, what=f"panel height {expected}")
        time.sleep(.22)  # Settings recenter when the panel reserves its new space.

    d.click(973, 277)
    set_height(60)
    d.key("Home")
    set_height(36)
    d.x("key", "--delay", 25, *(["Right"] * 8))
    set_height(44)
    d.click(950, 559)
    extra = d.profile.with_name("interface.json")
    until(lambda: extra.exists() and json.loads(extra.read_text())["showDate"], what="date on taskbar")
    settings_page(d, "resolution", "display")
    for key, slug in [("ctrl+e", "audio"), ("ctrl+q", "display")]:
        d.key(key)
        until(lambda: d.status()["page"] == slug, what=key)
    settings_page(d, "russian", "language")
    d.click(710, 323)
    until(lambda: d.status()["lang"] == "en", what="English")
    settings_page(d, 'wallpaper', 'wallpaper')
    d.click(905, 295)
    until(lambda: d.status()["wallpaper"] == "ridge", what="mountain photograph")
    d.click(679, 451)  # Add file
    time.sleep(.4)
    d.key("Return")  # select the local JPEG, no disk change yet
    time.sleep(.5)
    assert not personal()["imported"]
    d.click(923, 578)
    until(lambda: d.status()["wallpaper"] == "custom", what="local wallpaper", timeout=8)
    cached = d.profile.parent / "wallpapers" / personal()["imported"]
    local.unlink()
    assert cached.read_bytes() == original.read_bytes()
    d.click(404, 293)  # return from Local to the included collection
    time.sleep(.15)
    d.click(500, 483)
    until(lambda: d.status()["wallpaper"] == "grid", what="original grid")
    settings_page(d, "mouse", "pointer")
    d.click(861, 294)
    d.click(941, 348)
    d.click(925, 565)
    saved = until(lambda: personal()["mouse"], what="mouse configuration")
    assert saved["speed"] > 0 and saved["adaptive"] is False
    settings_page(d, "cursor", "cursors")
    time.sleep(.48)  # real installed theme and its Xcursor image
    d.click(440, 257)  # KUON Archive, still only a preview
    time.sleep(.2)
    d.click(713, 480)
    time.sleep(.35)
    assert not (d.sock.parent / "cursor-data").exists()
    d.click(944, 550)
    cursor = until(lambda: personal()["cursor"], what="cursor configuration")
    assert cursor["theme"] == "KUON-Archive" and cursor["size"] == 36 and personal()["mouse"] == saved
    settings_page(d, "motion", "motion")
    d.click(940, 258)
    until(lambda: not d.status()["motion"], what="reduced motion")
    assert d.status()["windowMotion"], "setting reduced shell motion also disabled Niri"
    d.click(940, 487)
    until(lambda: not d.status()["windowMotion"], what="reduced Niri motion")
    d.key("Escape")
    d.expect("")
    profile = json.loads(d.profile.read_text())
    assert profile["language"] == "en" and profile["wallpaper"] == "grid" and not profile["animations"]
    d.checked_log()
    d.restart()
    until(lambda: d.status()["wallpaper"] == "grid", what="personal settings restored")
    state = d.status()
    assert state["lang"] == "en" and state["wallpaper"] == "grid" and not state["motion"]
    assert not state["profileError"] and not state["light"] and not state["windowMotion"]
    assert json.loads(extra.read_text())["showDate"] and state["panelHeight"] == 44
    probe = Probe(d)
    try:
        time.sleep(.3)
        for enter in (True, False):
            old = probe.strip(610, 34)
            if enter:
                probe.hover(True)
            else:
                probe.chord("Escape")
            # Reduced motion must present the final state on the first change.
            def changed():
                red = probe.strip(610, 34)
                return red if red != old else None
            first = until(changed, interval=.003, what="instant transition")
            assert (max(first[:2]) >= 160 if enter else max(first) < 100), first
            time.sleep(.25)
            assert first == probe.strip(610, 34), "intermediate animation frame in reduced motion"
        probe.hover(False)
    finally:
        probe.close(probe.display)
    key_view(d, "Alt_L+i", "settings")
    settings_page(d, "russian", "language")
    d.click(740, 259)
    until(lambda: d.status()["lang"] == "ru", what="Russian")
    settings_page(d, "mouse", "pointer")
    d.click(446, 565)
    until(lambda: personal()["mouse"] is None, what="restore mouse only")
    assert personal()["cursor"] == cursor
    settings_page(d, "cursor", "cursors")
    d.click(446, 550)
    until(lambda: personal()["cursor"] is None, what="restore cursor only")
    settings_page(d, "wallpaper", "wallpaper")
    d.click(475, 369)
    until(lambda: d.status()["wallpaper"] == "mist", what="new wallpaper")
    settings_page(d, "motion", "motion")
    d.click(940, 487)
    until(lambda: d.status()["windowMotion"] and not d.status()["motion"], what="Niri only")
    d.click(940, 258)
    until(lambda: d.status()["motion"], what="motion restored")
    assert cached.read_bytes() == original.read_bytes()
    d.click(306, 687)
    d.expect("keys")
    d.x("key", "--delay", 28, "Right", "Right", "Right", "Down", "Left", "Escape")
    d.expect("")
    assert not (d.home / ".config/kuon").exists()
    print("PASS  RU/EN, keys, local image, pointer and Xcursor, restore, reduced motion across restart")


def check_super(d):
    # Use the actual selected entry point and Super as the nested modifier.
    # Trace only KUON invocations on this disposable display. The real kuonctl
    # still handles every invocation, including the release-only action.
    mode = d.status()["controls"]
    test_kdl = d.work / "super.kdl"
    config = REPO / "kuon/niri" / (("" if mode == "base" else mode + "-") + "preview.kdl")
    calls = d.work / "calls"
    calls.touch()
    wrapper = d.work / "kuonctl"
    wrapper.write_text("#!/bin/sh\n" + "printf '%s\\n' \"$1\" >> " + shlex.quote(str(calls)) +
                       '\nexec "$KUON_ROOT/bin/kuonctl" "$@"\n')
    wrapper.chmod(0o700)
    path = os.pathsep.join([str(d.work), str(REPO / "kuon/bin"), d.env["PATH"]])
    test_kdl.write_text(f'include {json.dumps(str(config))}\ninput {{ mod-key-nested "Super"; }}\n'
                        f'environment {{ PATH {json.dumps(path)}; }}\n')
    d.run_cmd("niri", "validate", "-c", test_kdl)
    d.action("LoadConfigFile", path=str(test_kdl))
    time.sleep(.55)
    expected = []
    for key in ("Super_L", "Super_R"):
        d.x("keydown", key)
        time.sleep(.2)
        assert not d.status()["view"] and calls.read_text().splitlines() == expected
        d.x("keyup", key)
        if mode == "release":
            expected.append("win")
            d.expect("start")
            time.sleep(.26)
            assert d.status()["view"] == "start"
            d.key(key)
            expected.append("win")
            d.expect("")
        else:
            time.sleep(.25)
            assert not d.status()["view"]
        assert calls.read_text().splitlines() == expected, calls.read_text()
    for key, view in [("space", "search"), ("s", "settings"), ("i", "settings"), ("a", "start"), ("n", "nimb"),
                      ("F1", "keys")]:
        key_view(d, "Super_L+" + key, view)
        expected.append(view)
        assert d.status()["view"] == view and calls.read_text().splitlines() == expected
        d.key("Escape")
        d.expect("")
    # Register a real GIO default in the temporary XDG roots. No browser
    # traffic or changes to the testing user's preferred applications.
    marker = d.work / "opened"
    apps = d.sock.parent / "data/applications"
    apps.mkdir(exist_ok=True)
    (apps / "local-browser.desktop").write_text(
        "[Desktop Entry]\nName=Browser\nType=Application\nMimeType=x-scheme-handler/https;\n"
        f'Exec=/usr/bin/touch "{marker}" %u\n')
    (d.sock.parent / "config/mimeapps.list").write_text(
        "[Default Applications]\nx-scheme-handler/https=local-browser.desktop;\n")
    d.key("Super_L+b")
    expected.append("browser")
    until(marker.is_file, what="Win+B invoked the default HTTPS application")
    assert not d.status()["view"] and calls.read_text().splitlines() == expected
    d.key("Super_L+Tab")
    until(lambda: d.ipc("OverviewState")["is_open"], what="Win+Tab overview")
    d.key("Escape")
    until(lambda: not d.ipc("OverviewState")["is_open"], what="leave overview")
    time.sleep(.3)
    for index in range(1, 10):
        d.key(f"Super_L+{index}")
        until(lambda: any(s["idx"] == index and s["is_active"] for s in d.ipc("Workspaces")),
              what=f"Super+{index}")
    before = len(d.ipc("Windows"))
    for count, key in enumerate(("t", "Return"), start=1):
        d.key("Super_L+" + key)
        until(lambda: len(d.ipc("Windows")) == before + count, what="Super+" + key)
    time.sleep(.35)
    assert not d.status()["view"] and calls.read_text().splitlines() == expected
    if mode == "release":
        d.key("Super_L+f")
        until(lambda: d.ipc("FocusedWindow")["layout"]["tile_size"][1] >= 767,
              what="fullscreen terminal")
        d.key("Super_L")
        expected.append("win")
        until(lambda: calls.read_text().splitlines() == expected, what="fullscreen release")
        time.sleep(.25)
        assert not d.status()["view"]
        d.key("Super_L+f")
        until(lambda: d.ipc("FocusedWindow")["layout"]["tile_size"][1] < 767,
              what="leave fullscreen")
    d.key("Super_L+3")
    d.action("LoadConfigFile", path=str(config))
    time.sleep(.5)
    print(f"PASS  Win release ({mode}), one action per chord, overview, workspaces 1–9 and terminal")


def check_switcher(d):
    layout = lambda: d.ipc("KeyboardLayouts")["current_idx"]
    focus = lambda: (d.ipc("FocusedWindow") or {}).get("id")
    assert layout() == 0
    mode = d.status()["controls"]
    for order in ("Alt_L+Shift_L", "Shift_L+Alt_L", "Alt_R+Shift_R", "Shift_R+Alt_R"):
        previous = layout()
        d.key(order)
        if mode != "base":
            until(lambda: layout() != previous, what=f"{order} layout")
        else:
            assert layout() == previous
    assert layout() == 0
    # Establish a known MRU order. Niri's default debounce is 750 ms.
    first, second = [w["id"] for w in d.ipc("Windows")]
    for win in (first, second):
        d.action("FocusWindow", id=win)
        until(lambda: focus() == win, what="prepare focus order")
        time.sleep(.85)
    d.key("Alt_L+Return")
    until(lambda: len(d.ipc("Windows")) == 3 and focus() not in (None, first, second),
          what="third terminal")
    third = focus()
    time.sleep(.85)
    for key, target in (("Alt_L+Tab", second), ("Alt_L+Tab", third),
                        ("Alt_L+Shift_L+Tab", first), ("Shift_L+Alt_L+Tab", second)):
        d.key(key)
        until(lambda: focus() == target, what=f"{key} selected {target}")
        time.sleep(.85)
        assert layout() == 0 and not d.status()["view"]
    d.key("Alt_L+Control_L+space")
    until(lambda: layout() == 1, what="layout fallback")
    d.key("Alt_L+Shift_L+Tab")
    until(lambda: focus() != second and focus(), what="reverse in Russian")
    time.sleep(.25)
    assert layout() == 1
    d.key("Alt_L+Control_L+space")
    until(lambda: layout() == 0, what="restore English")
    d.key("Alt_L+q")
    until(lambda: len(d.ipc("Windows")) == 2, what="close focused window")
    print("PASS  Native forward/reverse MRU on 3 Foot windows and layout isolation in both languages")


def check_region(d, width, scale):
    cx = width // 2
    # Moving a floating window back to a column retains a fixed pixel
    # width. Restore proportional tiling using the real 50% shortcut.
    d.key("Alt_L+Left")
    d.key("Alt_L+backslash")
    time.sleep(.38)
    d.key("Alt_L+Right")
    d.key("Alt_L+backslash")
    time.sleep(.38)

    def active():
        return (d.ipc("FocusedWindow") or {}).get("id")

    def sizes():
        return sorted((w["id"], w["layout"]["window_size"]) for w in d.ipc("Windows"))

    def halves():
        windows = [w for w in d.ipc("Windows") if w["workspace_id"] == workspace]
        return len(windows) == 2 and all(abs(w["layout"]["window_size"][0] -
                                             (width / scale - 36) / 2) <= 2 for w in windows)

    workspace = next(s["id"] for s in d.ipc("Workspaces") if s["is_active"])
    until(halves, what="two 50% columns")
    before = sizes()
    right = until(active, what="right column")
    d.click(cx - round(75 * scale), round(94 * scale))
    until(lambda: active() and active() != right, what="left window below collapsed Nimb")
    d.click(cx + round(75 * scale), round(94 * scale))
    until(lambda: active() == right, what="right window below collapsed Nimb")
    d.move(cx - round(145 * scale), round(10 * scale))
    time.sleep(.12)
    assert not d.status()["view"], "transparent shoulder captured input"
    d.move(cx, round(10 * scale))
    d.expect("nimb")
    time.sleep(.34)
    probe = Probe(d)
    try:
        for sign in (-1, 1):
            # Check actual pixel bounds at both ends of the 480 logical-pixel rule.
            x = cx + sign * round(232 * scale)
            y = round(34 * scale)
            assert max(probe.strip(x, y - 2)[:6]) >= 140, (x, y, scale)
    finally:
        probe.close(probe.display)
    d.move(cx, round(34 * scale))
    d.move(cx + round(180 * scale), round(125 * scale))
    time.sleep(.32)
    assert d.status()["view"] == "nimb"
    assert before == sizes(), "window resized while opening Nimb"
    d.move(cx + round(252 * scale), round(123 * scale))
    d.expect("")
    time.sleep(.25)
    assert before == sizes(), "window resized while closing Nimb"


def check_sizes(d):
    d.key("Alt_L+1")
    until(lambda: any(s["idx"] == 1 and s["is_active"] for s in d.ipc("Workspaces")), what="workspace 1")
    time.sleep(.32)
    for width, height, scale in [(w, h, s) for w, h in [(1366, 768), (1920, 1080)] for s in (1, 1.25, 1.5)]:
        d.size(width, height, scale)
        check_region(d, width, scale)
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
    assert sorted(s["namespace"] for s in d.ipc("Layers")) == ["kuon-nimb", "kuon-panel", "kuon-paper"]
    d.checked_log()
    print("PASS  Rapid switches, single shell and no stuck overlay")


def check_text_input(d):
    # Test what an actual Wayland client receives, including shifted keys.
    output = d.work / "typed"
    d.action("Spawn", command=["kuon-terminal", "-e", "sh", "-c",
                               'read -r line; printf %s "$line" > "$1"', "client", str(output)])
    until(lambda: (d.ipc("FocusedWindow") or {}).get("app_id") == "foot", what="terminal input")
    time.sleep(.42)
    forward, reverse = ("Alt_L+Shift_L", "Shift_L+Alt_L") if d.status()["controls"] != "base" else (
        "Alt_L+Control_L+space", "Alt_L+Control_L+space")
    for key in ("a", "Shift_L+a", forward, "a", "Shift_L+a", reverse, "a", "Return"):
        d.key(key)
    until(lambda: output.exists() and output.stat().st_size, what="terminal received test line")
    assert output.read_text() == "aAфФa", output.read_text()
    until(lambda: not d.ipc("Windows"), what="test terminal closed")
    print("PASS  English, Russian, Shift and back to English as read by Foot")


def main():
    assert os.geteuid() != 0, "Run as an ordinary user"
    from display_trial import check as check_display
    with Nested() as desktop:
        check_display(desktop)
        check_text_input(desktop)
        check_appearance(desktop)
        check_plugins(desktop)
        check_windows(desktop)
        check_controls(desktop)
        check_nimb(desktop)
        check_prefs(desktop)
        check_super(desktop)
        check_sizes(desktop)
        check_cycles(desktop)
        key_view(desktop, "Alt_L+a", "start")
        desktop.x("key", "--delay", 55, "End", "Return", "Return")
        assert desktop.group.poll() is None
        desktop.x("key", "--delay", 60, "Down", "Return")
        assert desktop.group.wait(7) == 0
        assert not desktop.sock.parent.exists()
        print("PASS  Confirmed nested logout, temporary profile removed")


if __name__ == "__main__":
    main()
