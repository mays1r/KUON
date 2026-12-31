#!/usr/bin/python3 -B
"""Relative feedback timings, resource use and Wayland commits inside a private Xvfb."""

import argparse
import ctypes as c
import math
import os
from pathlib import Path
import re
import statistics as stats
import sys
import time

from nested import Nested, REPO, until


def report(label, values, unit="ms"):
    p95 = sorted(values)[math.ceil(.95 * len(values)) - 1]
    print(f"{label} n={len(values)} median {stats.median(values):.1f} {unit} "
          f"p95 {p95:.1f} {unit} range {min(values):.1f}–{max(values):.1f} {unit}", flush=True)


def bind(lib, name, output, *parameters):
    fn = getattr(lib, name)
    fn.restype, fn.argtypes = output, parameters
    return fn


class Probe:
    """Inject into the private X display and read the pixels Niri actually presented."""

    def __init__(self, desktop):
        x = c.CDLL("libX11.so.6")
        test = c.CDLL("libXtst.so.6")
        ptr, integer, uint, word = c.c_void_p, c.c_int, c.c_uint, c.c_ulong
        self.display = bind(x, "XOpenDisplay", ptr, c.c_char_p)(desktop.env["DISPLAY"].encode())
        assert self.display
        self.window = int(desktop.window)
        self.close = bind(x, "XCloseDisplay", integer, ptr)
        self.send = bind(test, "XTestFakeKeyEvent", integer, ptr, uint, integer, word)
        self.motion = bind(test, "XTestFakeMotionEvent", integer, ptr, integer, integer, integer, word)
        self.flush = bind(x, "XFlush", integer, ptr)
        self.read = bind(x, "XGetImage", ptr, ptr, word, integer, integer, uint, uint, word, integer)
        self.pixel = bind(x, "XGetPixel", word, ptr, integer, integer)
        self.free = bind(x, "XDestroyImage", integer, ptr)
        keycode = bind(x, "XKeysymToKeycode", c.c_ubyte, ptr, word)
        symbol = bind(x, "XStringToKeysym", word, c.c_char_p)
        self.keys = {name: keycode(self.display, symbol(name.encode()))
                     for name in ("Alt_L", "a", "space", "i", "Escape")}
        assert all(self.keys.values())
        self.legacy = (REPO / "kuon/VERSION").read_text().strip() == "0.1.0"
        self.trigger_y = 745 if self.legacy else 12
        self.accent_y = 544 if self.legacy else 34

    def hover(self, enter):
        x, y = (683, self.trigger_y) if enter else (200, 300)
        assert self.motion(self.display, -1, x, y, 0)
        self.flush(self.display)

    def chord(self, *keys):
        for name in keys:
            assert self.send(self.display, self.keys[name], True, 0)
        for name in reversed(keys):
            assert self.send(self.display, self.keys[name], False, 0)
        self.flush(self.display)

    def strip(self, x, y, height=20):
        # 24-bit Xvfb in nested.py. Read the red channel on the path of the accent line.
        image = self.read(self.display, self.window, x, y, 1, height, 0xffffff, 2)
        assert image
        try:
            return [self.pixel(image, 0, offset) >> 16 & 255 for offset in range(height)]
        finally:
            self.free(image)

    def sample(self, key):
        x, y = {"a": (63, 277), "space": (465, 143), "i": (188, 40)}[key]
        if self.legacy:
            x, y = {"a": (63, 124), "space": (465, 144), "i": (350, 133)}[key]
        # Search descends from above. Start rises from the bottom edge.
        # Include the whole travel path, but keep the final pixel test exact.
        offset = 26 if key == "space" else 0
        height = 52 if key == "a" else 20 + offset
        base = self.strip(x, y - offset, height)
        assert max(base) < 100, base
        first = None
        start = time.perf_counter()
        self.chord("Alt_L", key)
        while True:
            red = self.strip(x, y - offset, height)
            elapsed = (time.perf_counter() - start) * 1000
            if first is None and any(v - b >= 12 for v, b in zip(red, base)):
                first = elapsed
            # Final accent red = 168. Near-opaque, within one pixel of the resting position.
            if max(red[offset:offset + 2]) >= 160:
                break
            assert elapsed < 3000, (key, base, red)
            time.sleep(.003)
        time.sleep(.125)
        self.chord("Escape")
        until(lambda: self.strip(x, y - offset, height) == base, interval=.01, what="restored background")
        time.sleep(.16)
        return first, elapsed

    def island(self):
        # Same part of the upper accent in both versions. It moves while fading
        # in 0.1.0, hence a strip instead of just the final pixel.
        background = self.strip(610, self.accent_y)
        assert max(background) < 100, background
        for enter in (True, False):
            previous = self.strip(610, self.accent_y)
            if not enter:
                assert previous[0] >= 160, previous
            changes = []
            first = near = None
            start = time.perf_counter()
            self.hover(enter)
            while True:
                red = self.strip(610, self.accent_y)
                elapsed = (time.perf_counter() - start) * 1000
                if red != previous:
                    changes.append(elapsed)
                    previous = red
                delta = max(abs(a - b) for a, b in zip(red, background))
                if first is None and (delta >= 12 if enter else red[0] < 156):
                    first = elapsed
                if near is None and (max(red[:2]) >= 160 if enter else delta < 8):
                    near = elapsed
                if near is not None and elapsed > near + 140:
                    break
                assert elapsed < 2500, (enter, background, red, changes)
                time.sleep(.003)
            assert first is not None and len(changes) > 1, changes
            if not enter:
                assert red == background, (red, background)
            yield first, near, [b - a for a, b in zip(changes, changes[1:])]


def resources(pid):
    proc = Path("/proc") / str(pid)
    fields = (proc / "stat").read_text().rsplit(")", 1)[1].split()
    ticks = int(fields[11]) + int(fields[12])
    raw = (proc / "smaps_rollup").read_text()
    ram = {name: int(re.search("^" + name + r":\s+(\d+)", raw, re.M)[1]) / 1024
           for name in ("Rss", "Pss")}
    children = set()
    for path in (proc / "task").glob("*/children"):
        try:
            children.update(path.read_text().split())
        except FileNotFoundError:
            pass
    fds = len(list((proc / "fd").iterdir()))
    print(f"PID {pid}, RSS {ram['Rss']:.1f} MiB, PSS {ram['Pss']:.1f} MiB, "
          f"FD {fds}, direct children {len(children)}", flush=True)
    return ticks, fds, len(children)


def timings(d, rounds):
    probe = Probe(d)
    pid = d.pid()
    data = {"a": [], "space": [], "i": []}
    phases = {"Nimb open": [], "Nimb leave": []}
    try:
        for index in range(rounds + 2):
            for key in data:
                sample = probe.sample(key)
                if index >= 2:
                    data[key].append(sample)
            for phase, values in zip(phases, probe.island()):
                if index >= 2:
                    phases[phase].append(values)
            if index == 1:
                print("After warm-up")
                before = resources(pid)
        d.expect("")
        assert d.pid() == pid
        print(f"After {rounds * 4} open/close cycles")
        after = resources(pid)
        assert after[1] <= before[1] + 8 and after[2] <= before[2] + 1, (before, after)
        for key, samples in data.items():
            for phase, values in zip(("First visible", "Near-opaque"), zip(*samples)):
                name = {"a": "Start", "space": "Search", "i": "Settings"}[key]
                report(f"{name} {phase}", values)
        for name, samples in phases.items():
            first, near, intervals = zip(*samples)
            report(f"{name} first", first)
            report(f"{name} near", near)
            report(f"{name} visible changes", [len(seq) + 1 for seq in intervals], "frames")
            report(f"{name} between changes", [t for seq in intervals for t in seq])
            report(f"{name} longest gap per cycle", [max(seq) for seq in intervals])
    finally:
        probe.close(probe.display)


def measure_idle(d, seconds):
    # Keep protocol tracing out of the latency measurements. Restrict it to the
    # shell in this throwaway preview. The log is removed when the test ends.
    # Measure deep idle separately from the animated stock panel, which
    # tests/extension_cost.py measures with the same real desktop workload.
    if d.status().get("plugins", {}).get("loaded"):
        sys.path.insert(0, str(REPO / "kuon/lib"))
        import personal
        for name in d.status()["plugins"]["loaded"]:
            personal.save(d.profile, "plugin", [name, "enabled", False])
    trace = d.work / "wayland.log"
    d.restart(["sh", "-c", 'exec env WAYLAND_DEBUG=client kuon-shell 2>"$1"', "trace", str(trace)])
    assert not d.status().get("plugins", {}).get("sampling")
    pid = d.pid()
    niri_pid = int(d.sock.stem.rsplit(".", 1)[1])
    assert (Path("/proc") / str(niri_pid) / "comm").read_text().strip() == "niri"
    time.sleep(3)
    commits = re.compile(rb"wl_surface[@#]\d+\.commit\(")
    start = trace.stat().st_size
    assert commits.search(trace.read_bytes()), "Expected startup surface commits in the Wayland trace"
    print(f"Idle for {seconds} seconds")
    ticks = resources(pid)[0]
    niri_ticks = resources(niri_pid)[0]
    start_time = time.monotonic()
    time.sleep(seconds)
    elapsed = time.monotonic() - start_time
    end_ticks, _, _ = resources(pid)
    niri_end, _, _ = resources(niri_pid)
    with trace.open("rb") as fd:
        fd.seek(start)
        lines = fd.read()
    count = len(commits.findall(lines))
    cpu = (end_ticks - ticks) / os.sysconf("SC_CLK_TCK")
    print(f"Idle {elapsed:.2f} s, shell CPU {cpu:.3f} s ({100 * cpu / elapsed:.3f}% of one core), "
          f"Wayland surface commits {count}", flush=True)
    niri_cpu = (niri_end - niri_ticks) / os.sysconf("SC_CLK_TCK")
    print(f"Niri CPU {niri_cpu:.3f} s ({100 * niri_cpu / elapsed:.3f}% of one core)", flush=True)
    assert count <= math.ceil(seconds / 60) * 6 + 6, "Unexpected idle redraws"
    assert d.pid() == pid

    # Count remaps independently from X11 timing. Ignore transient client object
    # numbers, which Wayland can recycle between consecutive openings.
    start = trace.stat().st_size
    probe = Probe(d)
    try:
        for _ in range(3):
            probe.hover(True)
            d.expect("nimb")
            time.sleep(.35)
            probe.hover(False)
            d.expect("")
            time.sleep(.32)
    finally:
        probe.close(probe.display)
    lines = trace.read_bytes()[start:]
    maps = len(re.findall(rb'get_layer_surface\([^\n]*"kuon-nimb"', lines))
    print(f"3 hover cycles, layer creations {maps}, shell commits {len(commits.findall(lines))}")
    assert maps == (3 if probe.legacy else 0)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rounds", type=int, default=40)
    parser.add_argument("--idle", type=int, default=120)
    args = parser.parse_args()
    assert args.rounds >= 1 and args.idle >= 1 and os.geteuid() != 0
    with Nested() as d:
        print(f"Xvfb, 1366x768 @ 1x, Mesa CPU renderer, {d.status()['applications']} applications")
        time.sleep(.5)
        timings(d, args.rounds)
        d.checked_log()
        measure_idle(d, args.idle)
        d.checked_log()


if __name__ == "__main__":
    main()
