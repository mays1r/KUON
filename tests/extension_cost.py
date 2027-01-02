"""Idle A/B measurements on identical disposable Niri + Quickshell desktops."""

import argparse
import os
from pathlib import Path
import statistics
import subprocess
import sys
import time
from unittest.mock import patch

import nested

sys.path.insert(0, str(nested.REPO / "kuon/lib"))
import personal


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
        if not enabled:
            # Edit only the disposable profile with the matching release's schema.
            disable = """
import sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
import personal
for key in sys.argv[3:]:
    personal.save(Path(sys.argv[2]), "plugin", [key, "enabled", False])
"""
            subprocess.run([sys.executable, "-IB", "-c", disable, repo / "kuon/lib",
                            d.profile, *d.status()["plugins"]["loaded"]], check=True)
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
        def observe(phase):
            before = d.status()["plugins"]
            window(d, pid, compositor, version, phase, seconds)
            after = d.status()["plugins"]
            reads = {k: after[k] - before[k] for k in ("systemReads", "networkReads", "temperatureReads") if k in after}
            print(f"  {phase} samples {reads}", flush=True)
            if not enabled:
                assert not any(reads.values()) and not after["sampling"] and not after["loaded"]
        if not enabled:
            observe("off")
            return
        # Exercise the actual Wayland idle timer. Keep the sampler enabled.
        d.move(120, 300)
        start = time.monotonic()
        observe("stock")
        time.sleep(max(0, start + 32 - time.monotonic()))
        observe("stock-idle")
        assert d.status()["plugins"]["systemReads"] > info["systemReads"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("previous", type=Path, help="Trusted checkout of KUON v1.1.0")
    parser.add_argument("--seconds", type=int, default=15)
    args = parser.parse_args()
    assert os.geteuid() != 0 and args.seconds >= 5
    assert (args.previous / "kuon/VERSION").read_text().strip() == "1.1.0"
    compare(args.previous.resolve(), False, args.seconds)
    compare(nested.REPO, False, args.seconds)
    compare(args.previous.resolve(), True, args.seconds)
    compare(nested.REPO, True, args.seconds)
