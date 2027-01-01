"""Short idle comparison. Keep stock extensions, exclude the nested compositor."""

import os
from pathlib import Path
import statistics
import time

from extension_cost import personal, sample, ticks
from nested import Nested, until


def workers(pid):
    result = []
    # Some test kernels omit /proc/<pid>/task/<tid>/children.
    for path in Path("/proc").glob("[0-9]*/stat"):
        try:
            parent = path.read_text().rsplit(")", 1)[1].split()[1]
            if int(parent) == pid:
                result.append(int(path.parent.name))
        except (FileNotFoundError, ProcessLookupError, PermissionError):
            pass
    return sorted(result)


def observe(d, enabled, seconds=9):
    # Restart both shells with the same profile and pointer location. Never
    # open the sheet or issue IPC during the timed interval.
    personal.save(d.profile, "clipboard", "on" if enabled else "off")
    d.restart()
    d.move(200, 300)
    until(lambda: d.status()["clipboard"]["ready"] == enabled, what="clipboard readiness")
    time.sleep(2.5)
    pid = d.pid()
    children = workers(pid)
    assert len(children) == int(enabled), children
    if children:
        assert b"/lib/clipboard.py" in Path(f"/proc/{children[0]}/cmdline").read_bytes()
    pids = [pid, *children]
    begin = [ticks(p) for p in pids]
    start = time.monotonic()
    values = []
    for i in range(7):
        time.sleep(max(0, start + seconds * i / 6 - time.monotonic()))
        assert workers(pid) == children
        values.append([sample(p)[0] for p in pids])
    elapsed = time.monotonic() - start
    delta = [ticks(p) - b for p, b in zip(pids, begin)]
    step = 100 / elapsed / os.sysconf("SC_CLK_TCK")
    assert d.pid() == pid and not d.status()["clipboard"]["count"]
    d.checked_log()
    print(f"clipboard={'on' if enabled else 'off'} {elapsed:.2f}s   "
          f"CPU {sum(delta)*step:.3f}% (step {step:.3f}%, ticks {delta})   "
          f"PSS {statistics.median(map(sum, values)):.2f} MiB   "
          f"per pid {[round(statistics.median(v), 2) for v in zip(*values)]}", flush=True)


if __name__ == "__main__":
    with Nested() as desktop:
        for enabled in (False, True):
            observe(desktop, enabled)
