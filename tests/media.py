#!/usr/bin/python3 -B
"""End-to-end Nimb test using a private audio server and silence in a real player."""

from contextlib import contextmanager, ExitStack
import json
import os
from pathlib import Path
import re
import socket
import subprocess as sp
import time
import wave

from nested import Nested, REPO, until


@contextmanager
def service(d, *cmd):
    with sp.Popen(cmd, cwd=d.home, env=d.env, stdout=d.log, stderr=d.log) as process:
        try:
            yield process
        finally:
            if process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=3)
                except sp.TimeoutExpired:
                    process.kill()


def private_env(d):
    # The compositor is inside dbus-run-session. Join only that bus.
    address = d.work / "address"
    d.action("Spawn", command=["sh", "-c", 'printf %s "$DBUS_SESSION_BUS_ADDRESS" > "$1"',
                               "address", str(address)])
    until(lambda: address.exists() and address.stat().st_size > 0, what="private session bus")
    bus = address.read_text()
    assert bus.startswith("unix:") and bus != os.environ.get("DBUS_SESSION_BUS_ADDRESS")
    for name in list(d.env):
        if name.startswith(("PIPEWIRE_", "WIREPLUMBER_", "PULSE_", "SPA_", "MPV_")):
            d.env.pop(name)
    runtime = d.sock.parent
    assert runtime.is_relative_to(d.work) and runtime.stat().st_uid == os.getuid()
    d.env.update(DBUS_SESSION_BUS_ADDRESS=bus, PIPEWIRE_RUNTIME_DIR=str(runtime),
                 PIPEWIRE_REMOTE="pipewire-0")
    for directory in ("config", "state", "cache", "data"):
        d.env["XDG_" + directory.upper() + "_HOME"] = str(runtime / directory)
    assert not (runtime / "pipewire-0").exists()


def mpv_paused(path):
    with socket.socket(socket.AF_UNIX) as conn:
        conn.settimeout(3)
        conn.connect(str(path))
        conn.sendall(b'{"command":["get_property","pause"]}\n')
        with conn.makefile("r") as stream:
            for line in stream:
                item = json.loads(line)
                if "data" in item:
                    return item["data"]
    raise AssertionError("mpv did not return its playback state")


def sink_id(d):
    for node in json.loads(d.run_cmd("pw-dump")):
        if node["type"] == "PipeWire:Interface:Node" and node["info"]["props"].get("node.name") == "kuon-fixture":
            return node["id"]
    return None


def check_late_audio(d):
    """The preview shell is already running when its private server starts."""
    pid = d.pid()
    d.key("Alt_L+s")
    d.expect("settings")
    time.sleep(.3)  # allow the new layer to take keyboard focus
    d.x("type", "--delay", 24, "audio")
    d.key("Return")
    until(lambda: d.status()["page"] == "audio" and d.status()["audio"], what="late PipeWire")
    result = json.loads(d.run_cmd("env", "KUON_PREVIEW=1", "python3", "-IB",
                                  REPO / "kuon/lib/audio_check.py"))
    assert result["services"] == {} and result["online"] and result["policy"], result
    assert result["sinks"] == 1 and result["sinkControl"], result
    assert result["sources"] == 0 and result["sourceControl"] is False, result
    assert d.pid() == pid
    d.key("Escape")
    d.expect("")
    d.checked_log()
    print("PASS  Late PipeWire, WirePlumber and default output without a shell restart")


def check(d, stack):
    private_env(d)
    assert not d.status()["player"] and not d.status()["audio"]
    stack.enter_context(service(d, "pipewire"))
    until(lambda: (d.sock.parent / "pipewire-0").is_socket(), what="private PipeWire")
    # The policy profile has no hardware monitors.
    stack.enter_context(service(d, "wireplumber", "-p", "policy"))
    d.run_cmd("pw-cli", "create-node", "adapter", "{ factory.name = support.null-audio-sink "
              "node.name = kuon-fixture media.class = Audio/Sink object.linger = true "
              "audio.position = [ FL FR ] }")
    sink = until(lambda: sink_id(d), what="null sink")
    check_late_audio(d)
    silent = d.work / "silence.wav"
    with wave.open(str(silent), "wb") as f:
        f.setparams((1, 2, 8000, 0, "NONE", "not compressed"))
        f.writeframes(bytes(8000 * 2 * 60))
    control = d.work / "mpv.sock"
    plugin = Path("/usr/lib/mpv-mpris/mpris.so")
    assert plugin.is_file(), "This test requires Arch's mpv-mpris package"
    stack.enter_context(service(d, "mpv", "--no-config", "--no-terminal", "--ao=pipewire",
                                "--audio-device=pipewire/kuon-fixture",
                                "--no-video", "--pause", "--loop-file=inf", "--script=" + str(plugin),
                                "--input-ipc-server=" + str(control), silent))
    d.restart()
    until(lambda: d.status()["audio"] and d.status()["player"], timeout=10, what="PipeWire and MPRIS")
    assert mpv_paused(control)
    d.move(683, 12)
    d.expect("nimb")
    time.sleep(.25)
    d.key("space")
    until(lambda: mpv_paused(control) is False and d.status()["playing"], what="play via MPRIS")
    d.key("space")
    until(lambda: mpv_paused(control) and not d.status()["playing"], what="pause via MPRIS")
    print("PASS  Nimb controls verified through mpv's own IPC")
    d.key("space")
    until(lambda: mpv_paused(control) is False, what="resume the silent audio stream")
    d.run_cmd("wpctl", "set-volume", sink, "46%")
    until(lambda: d.status()["volume"] == 46, what="external sink change in Nimb")
    d.move(667, 179)
    d.x("mousedown", 1)
    try:
        d.move(610, 430)
        time.sleep(.55)
        assert d.status()["view"] == "nimb", "Nimb closed during a pointer grab"
        d.move(725, 179)
    finally:
        d.x("mouseup", 1)
    until(lambda: d.status()["volume"] == 63, what="slider volume")
    volume = d.run_cmd("wpctl", "get-volume", sink)
    assert re.search(r"\b0\.63\b", volume), volume
    d.click(475, 179)
    until(lambda: "MUTED" in d.run_cmd("wpctl", "get-volume", sink), what="sink mute")
    d.click(475, 179)
    until(lambda: "MUTED" not in d.run_cmd("wpctl", "get-volume", sink), what="sink unmute")
    d.move(50, 70)
    d.expect("")
    print("PASS  External 46%, drag outside, 63% volume, mute and unmute verified with wpctl")
    d.checked_log()


if __name__ == "__main__":
    assert os.geteuid() != 0, "Run as an ordinary user"
    with Nested() as desktop, ExitStack() as services:
        check(desktop, services)
