"""Opt-in SDDM registration. Root runs only this stand-alone helper with -I."""

import os
from pathlib import Path
import stat
import sys
import tempfile


# Use fixed paths. SDDM entries are machine-wide, so the launcher chooses the
# *logging-in user's* copy, never a path into the installer's home directory.
LAUNCHER = Path("usr/local/libexec/kuon-session")
SESSION = Path("usr/share/wayland-sessions/kuon.desktop")
FILES = {
    LAUNCHER: (0o755, b"""#!/bin/sh
# KUON managed session launcher v1
set -eu
[ "$(/usr/bin/id -u)" -ne 0 ] || exit 1
exec "$HOME/.local/share/kuon/bin/kuon-session"
"""),
    SESSION: (0o644, b"""[Desktop Entry]
Name=KUON
Comment=Black Archive desktop on Niri
Exec=/usr/local/libexec/kuon-session
TryExec=/usr/local/libexec/kuon-session
Type=Application
X-KUON-Managed=1
"""),
}


def inspect(root, entry):
    target = root / entry
    for part in entry.parents:
        parent = root / part
        if parent.is_symlink() or (parent.exists() and not parent.is_dir()):
            raise ValueError(f"Unsafe session directory: {parent}")
        if parent.exists():
            info = parent.stat()
            if info.st_uid != os.geteuid() or info.st_mode & 0o022:
                raise ValueError(f"Untrusted session directory: {parent}")
    if target.is_symlink():
        raise ValueError(f"Refusing a symlink at {target}")
    if not target.exists():
        return False
    mode, data = FILES[entry]
    info = target.stat()
    if (not stat.S_ISREG(info.st_mode) or info.st_uid != os.geteuid()
            or stat.S_IMODE(info.st_mode) != mode or info.st_nlink != 1
            or info.st_size != len(data) or target.read_bytes() != data):
        raise ValueError(f"Refusing an unmanaged or edited session file: {target}")
    return True


def create(root, entry):
    path = root / entry
    mode, data = FILES[entry]
    path.parent.mkdir(mode=0o755, parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent) as f:
        f.write(data)
        f.flush()
        os.fchmod(f.fileno(), mode)
        os.link(f.name, path)  # Fails if anything already occupies this path.


def change(root, register):
    present = {entry: inspect(root, entry) for entry in FILES}
    done = []
    try:
        for entry in (FILES if register else reversed(FILES)):
            if present[entry] == register:
                continue
            if register:
                create(root, entry)
            elif inspect(root, entry):
                (root / entry).unlink()
            done.append(entry)
    except BaseException:
        for entry in reversed(done):
            if register:
                if inspect(root, entry):
                    (root / entry).unlink()
            else:
                create(root, entry)
        raise
    return done


if __name__ == "__main__":
    if os.geteuid() != 0 or sys.argv[1:] not in (["register"], ["unregister"]):
        sys.exit("Use ./install --register-session or ./uninstall --unregister-session")
    os.umask(0o022)
    try:
        changed = change(Path("/"), sys.argv[1] == "register")
        print("Session files changed:", len(changed))
    except (OSError, ValueError) as exc:
        sys.exit(f"KUON: {exc}")
