"""Idle A/B measurements on identical disposable Niri + Quickshell desktops."""

import argparse
import os
from pathlib import Path
import statistics
import sys
import time
from unittest.mock import patch

import nested

sys.path.insert(0, str(nested.REPO / "kuon/lib"))
import personal

CURRENT = nested.REPO


def ticks(pid):
    stat = (Path("/proc") / str(pid) / "stat").read_text().rsplit(")", 1)[1].split()
    return int(stat[11]) + int(stat[12])


def sample(pid):
    proc = Path("/proc") / str(pid)
    rows = (proc / "smaps_rollup").read_text().splitlines()
    mib = {k: int(v.split()[0]) / 1024 for k, v in (s.split(":", 1) for s in rows)
           if k in ("Pss", "Rss")}
    children = set()
    for path in (proc / "task").glob("*/children"):
        try:
            children.update(path.read_text().split())
        except FileNotFoundError:
            pass
    return mib["Pss"], mib["Rss"], len(children)


def window(d, pid, compositor, version, phase, seconds):
    # No QS or Niri IPC during the timed interval.
    start = time.monotonic()
    begin = ticks(pid), ticks(compositor)
    values = [sample(pid)]
    for step in range(1, 6):
        time.sleep(max(0, start + seconds * step / 5 - time.monotonic()))
        values.append(sample(pid))
    end = ticks(pid), ticks(compositor)
    elapsed = time.monotonic() - start
    assert pid == d.pid()
    d.checked_log()
    resolution = 100 / os.sysconf("SC_CLK_TCK") / elapsed
    shell, niri = ((b - a) * resolution for a, b in zip(begin, end))
    pss, rss, children = zip(*values)
    print(f"{version} {phase} {elapsed:.2f}s  "
          f"QS {shell:.3f}%  Niri {niri:.3f}%  CPU step {resolution:.3f}%  "
          f"PSS {statistics.median(pss):.1f} MiB  RSS {statistics.median(rss):.1f} MiB  "
          f"children {min(children)}–{max(children)}", flush=True)


def compare(repo, enabled, seconds):
    with patch.multiple(nested, REPO=repo, SHELL=repo / "kuon/shell"), nested.Nested() as d:
        if repo == CURRENT and not enabled:
            for key in ("cat", "system", "network"):
                personal.save(d.profile, "plugin", [key, "enabled", False])
        d.restart()
        if enabled:
            nested.until(lambda: d.status()["plugins"]["sampling"], what="shared sampler started")
        time.sleep(3)
        pid = d.pid()
        compositor = int(d.sock.stem.rsplit(".", 1)[1])
        info = d.status().get("plugins", {})
        assert bool(info.get("sampling")) == enabled
        if enabled:
            assert info["cpuReady"] and info["memoryReady"] and info["networkReads"] >= 2
        version = (repo / "kuon/VERSION").read_text().strip()
        if not enabled:
            window(d, pid, compositor, version, "off", seconds)
            return
        # Exercise the actual Wayland idle timer. Keep the sampler enabled.
        d.move(120, 300)
        start = time.monotonic()
        window(d, pid, compositor, version, "stock", seconds)
        time.sleep(max(0, start + 32 - time.monotonic()))
        window(d, pid, compositor, version, "stock-idle", seconds)
        assert d.status()["plugins"]["systemReads"] > info["systemReads"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("previous", type=Path, help="Trusted checkout of KUON v0.3.0")
    parser.add_argument("--seconds", type=int, default=15)
    args = parser.parse_args()
    assert os.geteuid() != 0 and args.seconds >= 5
    assert (args.previous / "kuon/VERSION").read_text().strip() == "0.3.0"
    compare(args.previous.resolve(), False, args.seconds)
    compare(nested.REPO, False, args.seconds)
    compare(nested.REPO, True, args.seconds)
