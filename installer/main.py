"""Explicit actions for the user tree, Arch packages and the SDDM entry."""

import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys

from inventory import INVENTORY, SOURCE, validate, verified_source
from transaction import apply, plan, safe_directory

sys.path.insert(0, str(SOURCE / "lib"))
from runtime import BASE_PACKAGES, OPTIONAL, dependencies, graphics_report, profile_path, read_profile
import personal


def confirm(message):
    print(message)
    if input("Type YES to proceed: ").strip() != "YES":
        sys.exit("Cancelled. No changes.")


def privileged(args):
    if not Path("/usr/bin/sudo").is_file():
        raise ValueError("sudo is required for this separate system action")
    subprocess.run(["/usr/bin/sudo", "--", *args], check=True)


def registration(register):
    action = "register" if register else "unregister"
    confirm(f"{action.capitalize()} KUON for SDDM on this machine?\n"
            "  /usr/local/libexec/kuon-session\n"
            "  /usr/share/wayland-sessions/kuon.desktop\n"
            "This affects every user. The SDDM theme and default session stay unchanged.")
    helper = Path(__file__).with_name("system_session.py").resolve()
    privileged(["/usr/bin/python3", "-IB", str(helper), action])


def parse():
    uninstall = sys.argv[1] == "uninstall"
    parser = argparse.ArgumentParser(prog="./" + sys.argv[1])
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--check", action="store_true", help="read-only checks and plan")
    if uninstall:
        modes.add_argument("--unregister-session", action="store_true",
                           help="remove only the shared KUON login entry, with confirmation")
    else:
        modes.add_argument("--deps", action="store_true", help="install required Arch packages only")
        modes.add_argument("--register-session", action="store_true",
                           help="register only the shared KUON login entry, with confirmation")
    return uninstall, parser.parse_args(sys.argv[2:])


def main():
    remove, args = parse()
    if os.geteuid() == 0:
        raise ValueError("Run as the desktop user, without sudo.")
    home = Path.home()
    if not home.is_absolute() or not home.is_dir() or home == Path("/"):
        raise ValueError("Invalid home directory")
    if remove and args.unregister_session:
        registration(False)
        return
    if not remove:
        print("Required Arch packages:", " ".join(BASE_PACKAGES))
        print("Optional integrations:", " ".join(OPTIONAL))
        if not Path("/usr/bin/grim").is_file() or not Path("/usr/bin/wl-copy").is_file():
            print("For KUON Capture, install grim and wl-clipboard. Ctrl+Print still works through Niri.")
        if args.deps:
            if not Path("/usr/bin/pacman").is_file():
                raise ValueError("This command requires an Arch-based system with pacman.")
            cmd = ["/usr/bin/pacman", "-S", "--needed", *BASE_PACKAGES]
            confirm("Install KUON dependencies only?\n  " + " ".join(cmd))
            privileged(cmd)
            return
    # A directory lock serializes simultaneous installers without creating a lock file.
    fd = os.open(home, os.O_RDONLY | os.O_DIRECTORY)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        desired = None if remove else verified_source()
        allowed = validate(json.loads(INVENTORY.read_bytes()))["files"]
        task = plan(home, desired, allowed)
        print("Managed path:", task.prefix)
        print("User profile (preserved):", profile_path())
        print(f"Plan: {len(task.writes)} writes, {len(task.deletes)} removals, "
              f"manifest {'update' if task.changed else 'unchanged'}.")
        if not remove:
            for folder in (home / ".config", profile_path().parent, task.prefix.parent / ".kuon-backups"):
                safe_directory(folder)
            read_profile(profile_path())
            personal.read(profile_path().with_name("personal.json"))
            tools, versions = dependencies()
            print("Checked:", " · ".join(f"{k} {v}" for k, v in versions.items()))
            mode = tools["CONTROLS"]
            print("Niri executable:", tools["NIRI"])
            if args.check:
                with open(tools["NIRI"], "rb") as binary:
                    print("Niri SHA-256:", hashlib.file_digest(binary, "sha256").hexdigest())
                print("Graphics (diagnostic only):", graphics_report())
            print("Win tap:", "native release available" if mode == "release" else
                  "optional in Settings with read access to evdev, fallback Win+A / KUON")
            print("Alt+Shift:", {"release": "native release", "xkb": "XKB lock on release",
                                 "base": "unavailable, use Win+Ctrl+Space"}[mode])
            print("KDL (session, preview, normal and reduced motion), Foot and Python GIO: OK")
            if versions["NIRI"] not in ("26.04", "26.12") or versions["QS"] != "0.3.2":
                print("Different runtime from the tested builds. Test ./preview first.")
            if args.register_session:
                if task.changed:
                    raise ValueError("Install the matching user copy with ./install first.")
                registration(True)
                return
        if args.check:
            print("Check complete. No files written.")
            return
        if not task.changed:
            print("Already absent." if remove else "Already up to date.")
            return
        backup = apply(task, SOURCE)
        if backup:
            print("Previous managed files:", backup)
        if remove:
            print("Removed the managed KUON files. Kept profile, backups and any shared session entry.")
        else:
            print("Installed KUON", desired["release"])
            print("Optional SDDM entry: ./install --register-session")
    finally:
        os.close(fd)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, RuntimeError, EOFError, subprocess.SubprocessError) as exc:
        sys.exit(f"KUON: {exc}")
    except KeyboardInterrupt:
        sys.exit("KUON: interrupted.")
