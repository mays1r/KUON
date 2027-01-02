"""Enter a login session or a private, disposable nested compositor."""

import ctypes
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile
import time

import cursors
import desktop
import devices
import manifest
import personal
import styles
from runtime import ROOT, checked, dependencies, profile_path, read_profile


def prepare_profile(path):
    data = read_profile(path)
    if not path.exists():
        path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
        # Link only after the complete file is visible, never replace a concurrent edit.
        with tempfile.NamedTemporaryFile("w", dir=path.parent, delete=False) as f:
            try:
                json.dump(data, f, ensure_ascii=False)
                f.write("\n")
                f.flush()
                os.link(f.name, path)
            finally:
                os.unlink(f.name)
    return data


def session_copy(root, work):
    """Keep the running QML, KDL and helpers intact across an in-place upgrade."""
    marker = root / manifest.MARKER
    if marker.is_symlink() or not marker.is_file() or marker.stat().st_size > 1024 * 1024:
        raise ValueError("Invalid installed manifest")
    record = manifest.validate(json.loads(marker.read_bytes()), installed=True)
    for name in manifest.directories(record["files"]):
        if (root / name).is_symlink():
            raise ValueError("Unsafe installed directory")
    frozen = work / "current"
    frozen.mkdir(mode=0o700)
    for name, checksum in record["files"].items():
        src, dest = root / name, frozen / name
        dest.parent.mkdir(parents=True, mode=0o700, exist_ok=True)
        if src.is_symlink() or not src.is_file():
            raise ValueError(f"Invalid installed file: {name}")
        shutil.copyfile(src, dest)
        if manifest.digest(dest) != checksum:
            raise ValueError(f"Installation changed during login: {name}")
        dest.chmod(0o700 if name.startswith("bin/") else 0o600)
    return frozen


def run_nested(command, env):
    # Niri detaches the programs it spawns. Adopt those grandchildren inside
    # the disposable preview so they are reaped even without a real init.
    # PR_SET_CHILD_SUBREAPER applies only to this supervisor, never the host.
    if ctypes.CDLL(None).prctl(36, 1, 0, 0, 0) != 0:
        return subprocess.call(command, env=env)

    def stop(_signum, _frame):
        raise KeyboardInterrupt

    previous = signal.signal(signal.SIGTERM, stop)
    child = subprocess.Popen(command, env=env, start_new_session=True)
    try:
        while True:
            pid, status = os.waitpid(-1, 0)
            if pid == child.pid:
                child.returncode = os.waitstatus_to_exitcode(status)
                return child.returncode
    except KeyboardInterrupt:
        # This is a new process group containing only the preview session.
        try:
            os.killpg(child.pid, signal.SIGTERM)
        except ProcessLookupError:
            pass
        child.wait(timeout=5)
        return 130
    finally:
        signal.signal(signal.SIGTERM, previous)
        # Give layer clients time to see the display disconnect. Never wait
        # indefinitely for an application that wants to outlive its display.
        deadline = time.monotonic() + 1
        while time.monotonic() < deadline:
            try:
                if not os.waitpid(-1, os.WNOHANG)[0]:
                    time.sleep(.02)
            except ChildProcessError:
                break


def initialize(path):
    # Never migrate a directory containing existing settings or local consent.
    if path.parent.is_symlink():
        raise ValueError("Refusing a symlinked profile directory")
    fresh = not path.parent.exists() or not any(path.parent.iterdir())
    profile = prepare_profile(path)
    if fresh:
        personal.atomic(path.with_name("personal.json"), dict(personal.EMPTY, wallpaper="mist"))
        personal.atomic(path.with_name("interface.json"), dict(desktop.INTERFACE, occupiedOnly=True))
    return profile, fresh


def launch(preview, temp=None):
    tools, versions = dependencies()
    env = os.environ.copy()
    env.pop("NIRI_SOCKET", None)
    env.pop("QS_CONFIG_NAME", None)
    env.pop("QS_CONFIG_PATH", None)
    env.pop("QS_MANIFEST", None)
    env.update({"KUON_" + k: v for k, v in tools.items()})
    root = ROOT
    work = temp if preview else Path(env.get("XDG_RUNTIME_DIR", str(Path.home())))
    if not preview and ROOT == Path.home() / ".local/share/kuon":
        work = Path(tempfile.mkdtemp(prefix="kuon-", dir=env["XDG_RUNTIME_DIR"]))
        root = session_copy(ROOT, work)
    env.update(KUON_ROOT=str(root), KUON_WORK=str(work), KUON_PREVIEW="1" if preview else "0",
               KUON_VERSIONS=json.dumps(versions), XDG_CURRENT_DESKTOP="niri:KUON",
               XDG_SESSION_DESKTOP="kuon", XDG_SESSION_TYPE="wayland",
               PATH=str(root / "bin") + os.pathsep + env.get("PATH", os.defpath))
    if preview:
        # winit must still be able to reach the parent compositor. Children get
        # a different runtime directory, Wayland socket and D-Bus session.
        if env.get("WAYLAND_DISPLAY"):
            env["WAYLAND_DISPLAY"] = str(Path(env["XDG_RUNTIME_DIR"]) / env["WAYLAND_DISPLAY"])
        for key in ("DBUS_SESSION_BUS_ADDRESS", "WAYLAND_SOCKET", "PIPEWIRE_REMOTE",
                    "PIPEWIRE_RUNTIME_DIR", "PIPEWIRE_CORE", "PULSE_RUNTIME_PATH", "PULSE_SERVER",
                    "NOTIFY_SOCKET", "LISTEN_FDS", "LISTEN_PID"):
            env.pop(key, None)
        env["XDG_DATA_DIRS"] = (env.get("XDG_DATA_HOME", str(Path.home() / ".local/share"))
                                + ":" + env.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share"))
        env["XDG_RUNTIME_DIR"] = str(temp)
        for key in ("CONFIG", "CACHE", "DATA", "STATE"):
            folder = temp / key.lower()
            folder.mkdir(mode=0o700)
            env["XDG_" + key + "_HOME"] = str(folder)
        path = temp / "config/kuon/settings.json"
    else:
        path = profile_path()
    profile, fresh = initialize(path)
    env["KUON_OFFER_WIN"] = "1" if fresh and not preview and tools["CONTROLS"] != "release" else "0"
    state = personal.read(path.with_name("personal.json"))
    options = desktop.read(path, profile["animations"])
    effective = state
    try:
        cursors.environment(env, work)
        cursors.ensure(work, state["cursor"])
    except (ValueError, OSError):
        # A missing optional SVG renderer must not prevent a desktop login.
        if state["cursor"] and state["cursor"]["theme"] in cursors.VARIANTS:
            effective = dict(state, cursor=None)
            print("KUON: cursor unavailable, using the compositor default for this login.", file=sys.stderr)
    config = devices.configuration(root, work, tools["CONTROLS"], preview, profile["animations"],
                                   effective, options, styles.ring(styles.loaded(path)))
    if config.parent != root / "niri":
        checked([tools["NIRI"], "validate", "--config", config])
    env.update(KUON_DESKTOP=json.dumps(desktop.presentation(path, options), ensure_ascii=False),
               KUON_PERSONAL=json.dumps(personal.view(state, path.parent)),
               KUON_WALLS=(path.parent / "wallpapers").as_uri(),
               KUON_HOME=Path.home().as_uri())
    if tools["CONTROLS"] == "xkb":
        # Scoped to this compositor. xkb.kdl drops the path for its children.
        env["XKB_CONFIG_EXTRA_PATH"] = str(root / "niri/xkb")
    env.update(KUON_PROFILE=str(path), NIRI_CONFIG=str(config))
    args = [tools["NIRI"], "--config", str(config)]
    if preview:
        print(f"KUON preview · Alt+A / Alt+Space / Alt+S / Alt+I · {temp}", flush=True)
        return run_nested([tools["DBUS"], "--", *args], env)
    os.execve(args[0], [*args, "--session"], env)


def main():
    if os.geteuid() == 0:
        raise ValueError("Run KUON as the desktop user.")
    if sys.argv[1:] == ["--preview"]:
        if not (os.getenv("WAYLAND_DISPLAY") or os.getenv("DISPLAY")):
            raise ValueError("Preview needs an existing Wayland or X11 display.")
        runtime = os.environ.get("XDG_RUNTIME_DIR")
        if not runtime or not Path(runtime).is_dir():
            raise ValueError("No XDG_RUNTIME_DIR for the parent desktop.")
        with tempfile.TemporaryDirectory(dir=runtime, prefix="kuon-") as tmp:
            return launch(True, Path(tmp))
    if sys.argv[1:] != ["--login"] or os.getenv("WAYLAND_DISPLAY") or os.getenv("DISPLAY"):
        raise ValueError("Use ./preview inside a running desktop. Login is for SDDM only.")
    return launch(False)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        sys.exit(f"KUON: {exc}")
