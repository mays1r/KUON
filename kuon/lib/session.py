"""Enter a login session or a private, disposable nested compositor."""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

from runtime import ROOT, dependencies, profile_path, read_profile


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


def launch(preview, temp=None):
    tools, versions = dependencies()
    env = os.environ.copy()
    env.pop("NIRI_SOCKET", None)
    env.pop("QS_CONFIG_NAME", None)
    env.pop("QS_CONFIG_PATH", None)
    env.pop("QS_MANIFEST", None)
    env.update({"KUON_" + k: v for k, v in tools.items()})
    env.update(KUON_ROOT=str(ROOT), KUON_PREVIEW="1" if preview else "0",
               KUON_VERSIONS=json.dumps(versions), XDG_CURRENT_DESKTOP="niri:KUON",
               XDG_SESSION_DESKTOP="kuon", XDG_SESSION_TYPE="wayland",
               PATH=str(ROOT / "bin") + os.pathsep + env.get("PATH", os.defpath))
    if preview:
        # winit must still be able to reach the parent compositor. Children get
        # a different runtime directory, Wayland socket and D-Bus session.
        if env.get("WAYLAND_DISPLAY"):
            env["WAYLAND_DISPLAY"] = str(Path(env["XDG_RUNTIME_DIR"]) / env["WAYLAND_DISPLAY"])
        for key in ("DBUS_SESSION_BUS_ADDRESS", "WAYLAND_SOCKET", "PIPEWIRE_REMOTE",
                    "PULSE_SERVER", "NOTIFY_SOCKET", "LISTEN_FDS", "LISTEN_PID"):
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
    profile = prepare_profile(path)
    cfg = ("preview" if profile["animations"] else "preview-reduced") if preview else (
        "config" if profile["animations"] else "reduced")
    config = ROOT / "niri" / (cfg + ".kdl")
    env.update(KUON_PROFILE=str(path), NIRI_CONFIG=str(config))
    args = [tools["NIRI"], "--config", str(config)]
    if preview:
        print(f"KUON preview · Alt+A / Alt+Space / Alt+I · {temp}", flush=True)
        return subprocess.call([tools["DBUS"], "--", *args], env=env)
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
