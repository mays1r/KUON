"""Short, isolated Wayland checks for the daily workflow. No host input or clipboard."""

import json
import struct
import subprocess as sp
import time

from nested import Nested, REPO, until


def pointer(d, x, y, button=1):
    # The first motion after an xdg_popup grab releases the compositor's grab.
    d.move(x - 4, y)
    time.sleep(.04)
    d.move(x, y)
    time.sleep(.06)
    d.x("click", button)


def drag(d, x, y, end_x, end_y):
    d.move(x, y)
    time.sleep(.06)
    d.x("mousedown", 1)
    d.move((x + end_x) // 2, (y + end_y) // 2)
    time.sleep(.07)
    d.move(end_x, end_y)
    time.sleep(.06)
    d.x("mouseup", 1)


def super_key(d):
    # Exercise the production modifier without modifying the installed config.
    mode = d.status()["controls"]
    config = REPO / "kuon/niri" / (("" if mode == "base" else mode + "-") + "preview.kdl")
    override = d.work / "daily.kdl"
    override.write_text(f'include {json.dumps(str(config))}\ninput {{ mod-key-nested "Super"; }}\n')
    d.run_cmd("niri", "validate", "-c", override)
    d.action("LoadConfigFile", path=str(override))
    time.sleep(.45)
    if mode == "release":
        d.key("Super_L")
        d.expect("start")
        d.key("Super_L")
        d.expect("")
        time.sleep(.27)


def files(d):
    (d.profile.parent.parent / "mimeapps.list").write_text("[Default Applications]\ninode/directory=pcmanfm.desktop;\n")
    for start in (True, False):
        if start:
            d.key("Super_L+a")
            d.expect("start")
            d.x("key", "--delay", 36, "Home", "Down", "Down", "Return")
        else:
            d.key("Super_L+e")
        until(lambda: "pcmanfm" in ((d.ipc("FocusedWindow") or {}).get("app_id") or "").lower(),
              timeout=7, what="PCManFM window")
        d.expect("")
        time.sleep(.32)
        if start:
            # Keep the popup check in the first window. After a folder popup,
            # PCManFM 1.4 can swallow the next Ctrl+V even with plain wl-copy.
            pointer(d, 742, 308, 3)
            assert not d.status()["view"], "an application click opened a KUON menu"
            d.key("Escape")
            d.key("Super_L+q")
            until(lambda: not d.ipc("Windows"), what="close Files")
    print("PASS  Start and Win+E open PCManFM, application right-click stays local")


def menus(d):
    def view(name):
        until(lambda: d.status()["view"] == name, what=name or "closed menu")

    old_size = d.ipc("Windows")[0]["layout"]["window_size"]
    for y, menu, pages in ((746, "panel-menu", ("panel", "plugins", "home")),
                           (710, "desktop-menu", ("display", "wallpaper", "style"))):
        pointer(d, 1210, y, 3)
        view(menu)
        d.key("Escape")
        view("")
        pointer(d, 1150, y, 3)
        view(menu)
        pointer(d, 89, 314)
        view("")
        for row, route in enumerate(pages):
            pointer(d, 1360, y, 3)
            view(menu)
            pointer(d, 1210, 621 + row * 36)
            d.expect("settings")
            assert d.status()["page"] == route
            d.key("Escape")
            d.expect("")
            time.sleep(.12)
    pointer(d, 410, 745, 3)
    view("panel-menu")
    pointer(d, 646, 745)
    view("")
    pointer(d, 1062, 745)
    view("plugin:cat")
    d.key("Escape")
    view("")
    pointer(d, 682, 14, 3)
    view("nimb")
    d.key("Escape")
    d.move(34, 89)
    d.expect("")
    assert d.ipc("Windows")[0]["layout"]["window_size"] == old_size
    print("PASS  Six context routes at the edge, Escape, outside, taskbar, cat, Nimb, application size")


def history(d):
    """A real data-control offer, a KUON selection and a normal paste into PCManFM."""
    d.size(1366, 768)
    destination = d.home / "clipboard-handoff"
    destination.mkdir()
    consent = d.profile.with_name("clipboard.json")

    def state():
        return d.status()["clipboard"]

    def offer(value, *flags):
        sp.run(["wl-copy", *flags], input=value.encode(), env=d.env, stdout=sp.DEVNULL,
               stderr=sp.DEVNULL, check=True, timeout=4)

    def show():
        d.key("Super_L+v")
        d.expect("clipboard")
        time.sleep(.27)

    def count(n):
        until(lambda: state()["count"] == n, what=f"{n} clipboard entries")

    info = state()
    assert not (consent.exists() or info["enabled"] or info["ready"])
    offer("before opt-in")
    show()
    d.key("Escape")
    d.expect("")
    assert not consent.exists()
    show()
    d.key("Return")
    until(lambda: state()["ready"], what="clipboard listener")
    assert not state()["count"]
    offer("private-marker", "--sensitive")
    offer("primary-marker", "--primary")
    offer("ignored", "--type", "image/png")
    offer(str(destination))
    count(1)
    offer("first line\nsecond line\n")
    count(2)
    d.key("Down")
    d.key("ctrl+p")
    until(lambda: state()["pins"] == 1, what="clipboard pin")
    d.key("Down")
    d.key("Return")
    d.expect("")
    assert clipboard(d, "text/plain") == b"first line\nsecond line\n"
    show()
    d.x("type", "HANDOFF")
    d.key("Return")
    d.expect("")
    assert clipboard(d, "text/plain").decode() == str(destination)
    assert not d.ipc("FocusedWindow")["is_floating"]
    d.key("ctrl+l")
    time.sleep(.18)
    d.key("ctrl+v")
    d.key("Return")
    until(lambda: destination.name in (d.ipc("FocusedWindow") or {}).get("title", ""),
          what="Ctrl+V opened the selected path in Files")
    show()
    pointer(d, 805, 158)
    until(lambda: state()["paused"], what="paused")
    offer("paused-marker")
    pointer(d, 790, 158)
    until(lambda: state()["ready"], what="resumed")
    offer("after pause")
    count(3)
    d.key("Down")
    d.key("Delete")
    count(2)
    pointer(d, 874, 568)
    pointer(d, 773, 568)
    count(0)
    until(lambda: state()["ready"], what="ready after clear")
    assert not state()["pins"] and clipboard(d, "text/plain") == b"after pause"
    offer("in-memory-only")
    count(1)
    pointer(d, 875, 158)
    until(lambda: d.status()["page"] == "clipboard", what="clipboard settings")
    time.sleep(.27)
    pointer(d, 932, 266)
    until(lambda: not state()["enabled"], what="disabled")
    assert state()["count"] == 0 and not state()["ready"]
    assert json.loads(consent.read_bytes()) == {"mode": "off"}
    logs = d.run_cmd("qs", "-p", REPO / "kuon/shell", "log")
    for marker in ("in-memory-only", "paused-marker", "private-marker", destination.name):
        assert marker not in logs and marker not in json.dumps(d.status())
        assert all(marker.encode() not in p.read_bytes() for p in d.profile.parent.rglob("*") if p.is_file())
    d.key("Escape")
    d.expect("")
    d.checked_log()
    print("PASS  Win+V consent, Wayland text, private/primary/image skipped, pin, search, Enter, "
          "Ctrl+V into Files, pause, resume, delete, clear, disable and content-free diagnostics")


def dimensions(data):
    assert data.startswith(b"\x89PNG\r\n\x1a\n") and data.endswith(b"IEND\xaeB\x60\x82")
    return struct.unpack(">II", data[16:24])


def clipboard(d, mime):
    return sp.check_output(["wl-paste", "--no-newline", "--type", mime], env=d.env, timeout=4)


def capture(d):
    folder = d.home / "Pictures/Screenshots"

    def phase(value):
        until(lambda: d.status()["capture"] == value, timeout=7, what=f"capture {value!r}")
        if value:
            until(lambda: any(l["namespace"] == "kuon-capture" for l in d.ipc("Layers")), what="capture layer")
            time.sleep(.18)
        else:
            until(lambda: not any(l["namespace"] == "kuon-capture" for l in d.ipc("Layers")), what="layer cleanup")
            assert not list(d.sock.parent.glob("kuon-capture-*"))
            assert not d.status()["view"]

    phase("")
    sp.run(["wl-copy", "--type", "text/plain"], env=d.env, input=b"before capture", check=True, timeout=4)
    d.key("Print")
    phase("select")
    pointer(d, 815, 724)
    phase("window")
    d.key("Escape")
    phase("")
    assert clipboard(d, "text/plain") == b"before capture" and not folder.exists()
    d.key("Super_L+Shift_L+s")
    phase("select")
    drag(d, 889, 483, 432, 185)
    phase("preview")
    pointer(d, 942, 724)
    phase("")
    assert dimensions(clipboard(d, "image/png")) == (457, 298) and not folder.exists()

    d.key("Print")
    phase("select")
    pointer(d, 815, 724)
    phase("window")
    d.key("ctrl+s")
    phase("")
    window, = folder.glob("*.png")
    assert dimensions(window.read_bytes()) == tuple(d.ipc("Windows")[0]["layout"]["window_size"])
    assert clipboard(d, "image/png") == window.read_bytes()

    d.key("Print")
    phase("select")
    pointer(d, 722, 724)
    phase("preview")
    pointer(d, 1080, 724)
    phase("")
    full, = set(folder.glob("*.png")) - {window}
    assert dimensions(full.read_bytes()) == (1366, 768)
    assert not (full.stat().st_mode & 0o077)
    assert clipboard(d, "image/png") == window.read_bytes()

    d.key("ctrl+Print")
    until(lambda: dimensions(clipboard(d, "image/png")) == (1366, 768), what="quick full-screen PNG")
    phase("")
    d.size(1366, 768, 1.5)
    d.key("Print")
    phase("select")
    drag(d, 108, 42, 1198, 622)
    phase("preview")
    drag(d, 442, 303, 846, 341)
    d.key("ctrl+c")
    phase("")
    width, height = dimensions(clipboard(d, "image/png"))
    assert abs(width - 1090) <= 1 and abs(height - 580) <= 1
    d.checked_log()
    print("PASS  Print, Win+Shift+S, native Ctrl+Print, region, window, screen, copy, save, cancel, 150% markup and cleanup")


if __name__ == "__main__":
    with Nested() as desktop:
        profile = desktop.profile.parent
        before = {f: f.read_bytes() for f in profile.rglob("*") if f.is_file()}
        super_key(desktop)
        files(desktop)
        menus(desktop)
        capture(desktop)
        assert before == {f: f.read_bytes() for f in profile.rglob("*") if f.is_file()}
        history(desktop)
