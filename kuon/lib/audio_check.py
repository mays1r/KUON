"""Read-only PipeWire diagnostics. No service changes or audio capture."""

import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time


def socket_ready():
    # Let PipeWire interpret explicit remotes and non-standard transports.
    if os.getenv("PIPEWIRE_REMOTE", "pipewire-0") != "pipewire-0":
        return True
    runtime = os.getenv("PIPEWIRE_RUNTIME_DIR") or os.getenv("XDG_RUNTIME_DIR")
    return bool(runtime and (Path(runtime) / "pipewire-0").is_socket())


def wait_socket():
    # The QS client cannot retry a failed first connection. Wait off the UI
    # thread only during login. An isolated preview normally has no server.
    deadline = time.monotonic() + (0 if os.getenv("KUON_PREVIEW") == "1" else 6)
    while not socket_ready():
        if time.monotonic() >= deadline:
            return False
        time.sleep(.2)
    return True


def query(*args):
    try:
        return subprocess.run(args, capture_output=True, timeout=2, text=True,
                              errors="replace", env={**os.environ, "LC_ALL": "C"})
    except (OSError, subprocess.TimeoutExpired):
        return None


def volume_available(target, classes):
    device = query("/usr/bin/wpctl", "inspect", target)
    if device is None:
        return None
    node = re.search(r'(?m)^\s*\*?\s*media\.class\s*=\s*"([^"]+)"', device.stdout)
    if device.returncode or not node or node[1] not in classes:
        return False
    # With no default node, wpctl 0.5.21 can report a translation error to
    # stderr and still exit 0. Require the volume itself as well.
    volume = query("/usr/bin/wpctl", "get-volume", target)
    return bool(volume and not volume.returncode and re.match(r"Volume:\s*[0-9]", volume.stdout))


def inspect():
    result = dict(services={}, online=None, policy=None, sinks=None, sources=None,
                  sinkControl=None, sourceControl=None)
    if os.getenv("KUON_PREVIEW") != "1":
        units = ["pipewire", "wireplumber", "pipewire-pulse"]
        status = query("/usr/bin/systemctl", "--user", "is-active", *(u + ".service" for u in units))
        states = status.stdout.splitlines() if status else []
        if len(states) == len(units):
            result["services"] = dict(zip(units, states))
    if not socket_ready():
        result["online"] = False
        return result
    dump = query("/usr/bin/pw-dump")
    if dump is not None:
        result["online"] = dump.returncode == 0
        if result["online"]:
            try:
                objects = json.loads(dump.stdout)
            except ValueError:
                objects = None
            if isinstance(objects, list):
                # Only counts and policy status leave the helper. Never log
                # stream titles, client properties, or device identifiers.
                def properties(kind):
                    return ((obj.get("info") or {}).get("props") or {} for obj in objects
                            if obj.get("type") == "PipeWire:Interface:" + kind)
                classes = [p.get("media.class") for p in properties("Node")]
                result.update(sinks=classes.count("Audio/Sink"),
                              sources=sum(c in ("Audio/Source", "Audio/Source/Virtual") for c in classes),
                              policy=any(str(p.get("application.name", "")).startswith("WirePlumber")
                                         for p in properties("Client")))
    result["sinkControl"] = volume_available("@DEFAULT_AUDIO_SINK@", ("Audio/Sink",))
    result["sourceControl"] = volume_available("@DEFAULT_AUDIO_SOURCE@", ("Audio/Source", "Audio/Source/Virtual"))
    if result["sinkControl"] or result["sourceControl"]:
        result["online"] = True
    return result


if __name__ == "__main__":
    if sys.argv[1:] == ["--wait"]:
        sys.exit(0 if wait_socket() else 1)
    print(json.dumps(inspect()))
