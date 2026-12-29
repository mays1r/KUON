#!/usr/bin/python3 -B
"""Relative feedback timings, resource use and Wayland commits inside a private Xvfb."""

import argparse
import ctypes as c
import math
import os
from pathlib import Path
import re
import statistics as stats
import time

from nested import Nested, until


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
        self.flush = bind(x, "XFlush", integer, ptr)
        self.read = bind(x, "XGetImage", ptr, ptr, word, integer, integer, uint, uint, word, integer)
        self.pixel = bind(x, "XGetPixel", word, ptr, integer, integer)
        self.free = bind(x, "XDestroyImage", integer, ptr)
        keycode = bind(x, "XKeysymToKeycode", c.c_ubyte, ptr, word)
        symbol = bind(x, "XStringToKeysym", word, c.c_char_p)
        self.keys = {name: keycode(self.display, symbol(name.encode()))
                     for name in ("Alt_L", "a", "i", "Escape")}
        assert all(self.keys.values())

    def chord(self, *keys):
        for name in keys:
            assert self.send(self.display, self.keys[name], True, 0)
        for name in reversed(keys):
            assert self.send(self.display, self.keys[name], False, 0)
        self.flush(self.display)

    def strip(self, x, y):
        # 24-bit Xvfb in nested.py. Read the red channel on the path of the accent line.
        image = self.read(self.display, self.window, x, y, 1, 20, 0xffffff, 2)
        assert image
        try:
            return [self.pixel(image, 0, offset) >> 16 & 255 for offset in range(20)]
        finally:
            self.free(image)

    def sample(self, key):
        x, y = (63, 124) if key == "a" else (350, 133)
        base = self.strip(x, y)
        assert max(base) < 100, base
        first = None
        start = time.perf_counter()
        self.chord("Alt_L", key)
        while True:
            red = self.strip(x, y)
            elapsed = (time.perf_counter() - start) * 1000
            if first is None and any(v - b >= 12 for v, b in zip(red, base)):
                first = elapsed
            # Final accent red = 168. Near-opaque, within one pixel of the resting position.
            if max(red[:2]) >= 160:
                break
            assert elapsed < 3000, (key, base, red)
            time.sleep(.003)
        time.sleep(.125)
        self.chord("Escape")
        until(lambda: self.strip(x, y) == base, interval=.01, what="restored background")
        time.sleep(.16)
        return first, elapsed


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
    data = {"a": [], "i": []}
    try:
        for index in range(rounds + 2):
            for key in data:
                sample = probe.sample(key)
                if index >= 2:
                    data[key].append(sample)
            if index == 1:
                print("After warm-up")
                before = resources(pid)
        d.expect("")
        assert d.pid() == pid
        print(f"After {rounds * 2} open/close cycles")
        after = resources(pid)
        assert after[1] <= before[1] + 8 and after[2] <= before[2] + 1, (before, after)
        for key, samples in data.items():
            for phase, values in zip(("First visible", "Near-opaque"), zip(*samples)):
                name = "Start" if key == "a" else "Settings"
                p95 = sorted(values)[math.ceil(.95 * len(values)) - 1]
                print(f"{name} {phase} n={len(values)} median {stats.median(values):.1f} ms "
                      f"p95 {p95:.1f} ms range {min(values):.1f}–{max(values):.1f} ms")
    finally:
        probe.close(probe.display)


def measure_idle(d, seconds):
    # Keep protocol tracing out of the latency measurements. Restrict it to the
    # shell in this throwaway preview. The log is removed when the test ends.
    trace = d.work / "wayland.log"
    d.restart(["sh", "-c", 'exec env WAYLAND_DEBUG=client kuon-shell 2>"$1"', "trace", str(trace)])
    pid = d.pid()
    time.sleep(3)
    commits = re.compile(rb"wl_surface[@#]\d+\.commit\(")
    start = trace.stat().st_size
    assert commits.search(trace.read_bytes()), "Expected startup surface commits in the Wayland trace"
    print(f"Idle for {seconds} seconds")
    ticks = resources(pid)[0]
    start_time = time.monotonic()
    time.sleep(seconds)
    elapsed = time.monotonic() - start_time
    end_ticks, _, _ = resources(pid)
    with trace.open("rb") as fd:
        fd.seek(start)
        lines = fd.read()
    count = len(commits.findall(lines))
    cpu = (end_ticks - ticks) / os.sysconf("SC_CLK_TCK")
    print(f"Idle {elapsed:.2f} s, shell CPU {cpu:.3f} s ({100 * cpu / elapsed:.3f}% of one core), "
          f"Wayland surface commits {count}", flush=True)
    assert count <= math.ceil(seconds / 60) * 6 + 6, "Unexpected idle redraws"
    assert d.pid() == pid


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rounds", type=int, default=20)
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
