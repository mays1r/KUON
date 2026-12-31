"""A disposable display for real Niri / Quickshell input and timing checks."""

import json
import os
from pathlib import Path
import re
import signal
import socket
import subprocess as sp
import tempfile
import time

REPO = Path(__file__).resolve().parents[1]
SHELL = REPO / "kuon/shell"


def until(test, timeout=4, interval=.035, what="condition"):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        result = test()
        if result:
            return result
        time.sleep(interval)
    raise AssertionError(f"Timed out waiting for {what}")


class Nested:
    """Never send keys to a user's display or power commands to a real session."""

    def __enter__(self):
        self.temp = tempfile.TemporaryDirectory(prefix="kn-")
        self.work = Path(self.temp.name)
        self.home = self.work / "home"
        self.run = self.work / "run"
        self.home.mkdir()
        self.run.mkdir(mode=0o700)
        self.env = {k: v for k, v in os.environ.items()
                    if not k.startswith(("XDG_", "NIRI_", "QS_", "KUON_", "WAYLAND_", "DBUS_"))
                    or k == "XDG_DATA_DIRS"}
        self.env.update(XDG_RUNTIME_DIR=str(self.run), HOME=str(self.home), SHELL="/bin/bash",
                        LC_ALL="C.UTF-8", LIBGL_ALWAYS_SOFTWARE="1", RUST_LOG="warn")
        self.env.pop("XAUTHORITY", None)
        self.log = (self.work / "session.log").open("wb")
        self.group = self.xserver = None
        try:
            # Recent Xvfb defaults to a 1280×1024 CRTC even with a larger framebuffer.
            help_text = sp.run(["Xvfb", "-help"], capture_output=True, text=True, timeout=4)
            crtcs = ["-crtcs", "1@2048x1200"] if "-crtcs" in help_text.stderr + help_text.stdout else []
            self.xserver = sp.Popen(["Xvfb", "-displayfd", "1", "-screen", "0", "2048x1200x24",
                                     "-nolisten", "tcp", "-noreset", *crtcs],
                                    stdout=sp.PIPE, stderr=self.log, env=self.env)
            display = self.xserver.stdout.readline().decode().strip()
            assert display.isdigit(), "Xvfb failed to allocate a display"
            self.env["DISPLAY"] = ":" + display
            self.group = sp.Popen([REPO / "preview"], cwd=self.home, stdout=self.log,
                                  stderr=self.log, start_new_session=True, env=self.env)
            self.sock = until(lambda: next(self.run.glob("kuon-*/niri.*.sock"), None),
                              timeout=18, what="private Niri socket")
            self.env.update(XDG_RUNTIME_DIR=str(self.sock.parent), WAYLAND_DISPLAY=self.sock.name.split(".")[1],
                            NIRI_SOCKET=str(self.sock))
            self.profile = self.sock.parent / "config/kuon/settings.json"
            self.window = self.x("search", "--name", "^niri$").splitlines()[0]
            self.x("windowfocus", self.window, "mousemove", 50, 50)
            self.size(1366, 768)
            until(self.ready, timeout=16, what="loaded shell and application catalog")
            return self
        except BaseException as e:
            self.__exit__(type(e), e, e.__traceback__)
            raise

    def run_cmd(self, *args):
        return sp.run(list(map(str, args)), env=self.env, stdout=sp.PIPE, stderr=sp.PIPE,
                      check=True, timeout=10, text=True).stdout.strip()

    def x(self, *args):
        return self.run_cmd("xdotool", *args)

    def ipc(self, request):
        with socket.socket(socket.AF_UNIX) as conn:
            conn.settimeout(3)
            conn.connect(str(self.sock))
            conn.sendall((json.dumps(request) + "\n").encode())
            with conn.makefile("r") as f:
                reply = json.loads(f.readline())
        assert "Ok" in reply, reply
        result = reply["Ok"]
        return result[request] if isinstance(request, str) else result

    def action(self, name, **args):
        return self.ipc({"Action": {name: args}})

    def status(self):
        return json.loads(self.run_cmd("qs", "ipc", "-p", SHELL, "call", "kuon", "status"))

    def ready(self):
        try:
            state = self.status()
            return state["applications"] > 0 and state["niri"] and state["bindings"] > 0
        except (sp.CalledProcessError, ValueError):
            return False

    def pid(self):
        pids = re.findall(r"Process ID: (\d+)", self.run_cmd("qs", "-p", SHELL, "list"))
        assert len(pids) == 1, f"Expected one shell, saw {pids}"
        return int(pids[0])

    def overlay(self):
        # Nimb stays mapped. Its keyboard mode distinguishes the active card
        # from the small status handle that passes all surrounding input through.
        return [layer for layer in self.ipc("Layers") if layer["namespace"] == "kuon-sheets" or
                (layer["namespace"] == "kuon-nimb" and layer["keyboard_interactivity"] != "None")]

    def expect(self, view):
        until(lambda: self.status()["view"] == view, what=f"view {view!r}")
        ns = "kuon-nimb" if view == "nimb" else "kuon-sheets"
        if view:
            until(lambda: any(layer["namespace"] == ns for layer in self.overlay()),
                  what=f"Wayland layer {ns}")
        else:
            until(lambda: not self.overlay(), what="unmapped overlays")

    def key(self, chord):
        self.x("key", "--delay", 22, chord)

    def move(self, x, y):
        self.x("mousemove", x, y)

    def click(self, x, y):
        self.x("mousemove", x, y, "click", 1)

    def size(self, width, height, scale=1):
        self.x("windowsize", self.window, width, height)
        self.run_cmd("niri", "msg", "output", "winit", "scale", scale)

        def configured():
            info = self.ipc("Outputs")["winit"]["logical"]
            return (abs(info["width"] - width / scale) < 2
                    and abs(info["height"] - height / scale) < 2 and info["scale"] == scale)
        until(configured, what="output size")
        time.sleep(.25)

    def restart(self, command=None):
        current = self.pid()
        self.run_cmd("qs", "-p", SHELL, "kill")
        until(lambda: not self.ready(), what="shell shutdown")
        self.action("Spawn", command=command or ["kuon-shell"])
        until(self.ready, timeout=12, what="restarted shell")
        assert self.pid() != current

    def checked_log(self):
        logs = self.run_cmd("qs", "-p", SHELL, "log")
        problems = [s for s in logs.splitlines() if re.search(
            r"Binding loop|ReferenceError|TypeError|SyntaxError|Cannot assign|Cannot read|"
            r"Failed to load configuration|Model size of -|QML .*Error|/undefined\.qml|"
            r"Type \w+ unavailable|ID illegally masks|Cannot load component|Cannot override", s)]
        assert not problems, "\n".join(problems[-10:])

    def __exit__(self, kind, value, tb):
        if kind is not None:
            print((self.work / "session.log").read_text(errors="replace")[-2500:])
            if hasattr(self, "sock"):
                try:
                    print(self.run_cmd("qs", "-p", SHELL, "log", "-t", 15))
                except (OSError, sp.SubprocessError):
                    pass
        if self.group:
            if self.group.poll() is None:
                try:
                    self.action("Quit", skip_confirmation=True)
                except (AttributeError, ValueError, OSError):
                    pass  # Niri may exit before replying.
                try:
                    self.group.wait(5)
                except sp.TimeoutExpired:
                    os.killpg(self.group.pid, signal.SIGTERM)
                    self.group.wait(5)
        if self.xserver:
            self.xserver.terminate()
            self.xserver.wait(5)
            self.xserver.stdout.close()
        self.log.close()
        self.temp.cleanup()
