"""Apply only advertised Niri modes. A trial owns its own deadline and undo path."""

import fcntl
import hashlib
import json
import os
from pathlib import Path
import select
import signal
import socket
import sys
import time

sys.path.insert(0, str(Path(__file__).resolve().parent))
import personal
import runtime
from transaction import safe_directory

TIMEOUT = 15
ROTATIONS = ("Normal", "90", "180", "270")
SCALES = (1, 1.25, 1.5, 1.75, 2, 2.5, 3)


def ipc(request):
    with socket.socket(socket.AF_UNIX) as sock:
        sock.settimeout(1.5)
        sock.connect(os.environ["NIRI_SOCKET"])
        sock.sendall(json.dumps(request).encode() + b"\n")
        with sock.makefile("rb") as stream:
            return json.loads(stream.readline(2**20))["Ok"]


def outputs():
    return ipc("Outputs")["Outputs"]


def identity(output):
    key = [output.get(k) for k in ("name", "make", "model", "serial")]
    return hashlib.sha256(json.dumps(key).encode()).hexdigest()


def mode(item):
    return [item[k] for k in ("width", "height", "refresh_rate")]


def actual(output):
    logical = output["logical"]
    if not logical or output["current_mode"] is None:
        raise ValueError("Output inactive")
    return dict(mode=mode(output["modes"][output["current_mode"]]),
                scale=logical["scale"], rotation=logical["transform"])


def validate(output, data):
    previous = actual(output)
    if (not isinstance(data, dict) or data.keys() != previous.keys()
            or not isinstance(data["mode"], list) or len(data["mode"]) != 3
            or any(type(n) is not int or n <= 0 for n in data["mode"])
            or data["mode"] not in [mode(m) for m in output["modes"]]
            or type(data["scale"]) not in (int, float)
            or data["scale"] not in (*SCALES, previous["scale"])
            or data["rotation"] not in ROTATIONS + ("Flipped", "Flipped90", "Flipped180", "Flipped270")
            or output.get("is_custom_mode") and (data["mode"] != previous["mode"]
                                                 or data["rotation"] != previous["rotation"])):
        raise ValueError("Unsupported output setting")
    w, h, _ = data["mode"]
    if data["rotation"] in ("90", "270", "Flipped90", "Flipped270"):
        w, h = h, w
    if w / data["scale"] < 600 or h / data["scale"] < 400:
        raise ValueError("Not enough logical space for the controls")


def wait_applied(name, key, expected):
    deadline = time.monotonic() + 2
    while True:
        output = outputs()[name]
        if identity(output) != key:
            raise ValueError("Output replaced")
        if actual(output) == expected:
            return
        if time.monotonic() >= deadline:
            raise ValueError("Mode rejected")
        time.sleep(.075)


def apply(name, key, state, changed):
    w, h, refresh = state["mode"]
    actions = {
        "mode": {"Mode": {"mode": {"Specific": dict(width=w, height=h, refresh=refresh/1000)}}},
        "rotation": {"Transform": {"transform": state["rotation"]}},
        "scale": {"Scale": {"scale": {"Specific": state["scale"]}}}
    }
    for field, action in actions.items():
        if field in changed:
            if identity(outputs()[name]) != key:
                raise ValueError("Output replaced")
            reply = ipc({"Output": {"output": name, "action": action}})
            if reply["OutputConfigChanged"] != "Applied":
                raise ValueError("Monitor unplugged")
    wait_applied(name, key, state)


def confirm():
    print(json.dumps(dict(status="confirm", seconds=TIMEOUT)), flush=True)
    deadline = time.monotonic() + TIMEOUT
    ready = select.select([sys.stdin], [], [], TIMEOUT)[0]
    return bool(ready and os.read(0, 32).strip() == b"keep" and time.monotonic() < deadline)


def change(output, wanted, commit):
    name, key = output["name"], identity(output)
    validate(output, wanted)
    original = actual(output)
    changed = [k for k in original if original[k] != wanted[k]]
    if not changed:
        return "same"
    keep = False
    try:
        apply(name, key, wanted, changed)
        if commit is not None:
            if not confirm():
                return "reverted"
            wait_applied(name, key, wanted)
            commit(key, wanted)
        keep = True
        return "saved"
    finally:
        if not keep:
            # Ignoring another termination during the short undo prevents a
            # closing shell from interrupting restoration midway.
            if __name__ == "__main__":
                signal.signal(signal.SIGTERM, signal.SIG_IGN)
            try:
                apply(name, key, original, changed)
            except (OSError, KeyError, TypeError, ValueError) as exc:
                raise RuntimeError("Restore failed") from exc


def read(path):
    if path.is_symlink():
        raise ValueError("Invalid file")
    if not path.exists():
        return {}
    if not path.is_file() or path.stat().st_size > 65536:
        raise ValueError("Invalid file")
    data = json.loads(path.read_bytes())
    if not isinstance(data, dict) or data.keys() != {"version", "outputs"} or data["version"] != 1:
        raise ValueError("Invalid format")
    if not isinstance(data["outputs"], dict):
        raise ValueError("Invalid outputs")
    return data["outputs"]


def run(args):
    if os.environ.get("KUON_PREVIEW") != "0" or os.geteuid() == 0:
        raise ValueError("Display changes disabled")
    profile = runtime.profile_path()
    if Path(os.environ["KUON_PROFILE"]) != profile:
        raise ValueError("Invalid profile")
    safe_directory(profile.parent)
    path = profile.with_name("outputs.json")
    fd = os.open(profile.parent, os.O_RDONLY | os.O_DIRECTORY)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        saved = read(path)
        if args == ["restore"]:
            # Recheck EDID, connector and the currently advertised modes at login.
            for output in outputs().values():
                key = identity(output)
                if key in saved:
                    try:
                        change(output, saved[key], None)
                    except (KeyError, TypeError, ValueError, OSError, RuntimeError):
                        print("KUON: saved monitor setting unavailable", file=sys.stderr)
            return "restored"
        if len(args) != 3 or args[0] != "try":
            raise ValueError("Unknown display action")

        def save(key, data):
            saved[key] = data
            if len(saved) > 64:
                raise ValueError("Too many outputs")
            personal.atomic(path, dict(version=1, outputs=saved))

        return change(outputs()[args[1]], json.loads(args[2]), save)
    finally:
        os.close(fd)


def stop(*_):
    raise InterruptedError()


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGHUP, stop)
    try:
        result = run(sys.argv[1:])
    except RuntimeError:
        result = "restoreFailed"
    except (KeyError, TypeError, ValueError, OSError, IndexError):
        result = "error"
    print(json.dumps(dict(status=result)), flush=True)
