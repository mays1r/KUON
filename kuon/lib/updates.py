"""On-demand updates for a KUON login. Use only the running copy's installer."""

import errno
import fcntl
import gzip
import http.client
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tarfile
import tempfile
import urllib.error
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parent))
import devices
import manifest
import personal
import release
import runtime
import transaction


class Refused(Exception):
    def __init__(self, code, detail=""):
        super().__init__(detail)
        self.code = code


def require_space(directory, size):
    if shutil.disk_usage(directory).free < size + 8 * release.MIB:
        raise Refused("space")


def installed(home):
    if not home.is_absolute() or home == Path("/"):
        raise Refused("notInstalled")
    base = home / ".local/share/kuon"
    for path in (home, home / ".local", base.parent, base, base.parent / ".kuon-backups",
                 home / ".config", home / ".config/kuon"):
        transaction.safe_directory(path)
    marker = base / manifest.MARKER
    if marker.is_symlink() or not marker.is_file() or marker.stat().st_size > release.MIB:
        raise Refused("notInstalled")
    return base, manifest.validate(json.loads(marker.read_bytes()), installed=True)


def backups(base, current):
    """Only offer an older snapshot created by the per-file installer."""
    folder = base.parent / ".kuon-backups"
    if not folder.exists():
        return []
    result = []
    for p in folder.iterdir():
        if p.is_symlink() or not p.is_dir() or not re.fullmatch(r"[0-9.]+-[a-z0-9_]{8}", p.name):
            continue
        marker = p / manifest.MARKER
        if marker.is_symlink() or not marker.is_file() or marker.stat().st_size > release.MIB:
            continue
        try:
            record = manifest.validate(json.loads(marker.read_bytes()), installed=True)
            if (p.name.startswith(record["release"] + "-") and
                    release.version("v" + record["release"]) < release.version("v" + current["release"])):
                result.append((marker.stat().st_mtime_ns, p, record))
        except (ValueError, TypeError, OSError):
            continue
    return sorted(result, reverse=True)


def previous(base, current, work, chosen):
    choices = backups(base, current)
    if not choices or choices[0][1].name != chosen:
        raise Refused("changed")
    _, folder, old = choices[0]
    source = work / "kuon"
    source.mkdir(mode=0o700)
    for name, checksum in old["files"].items():
        parent = base if current["files"].get(name) == checksum else folder
        for rel in manifest.directories([name]):
            transaction.safe_directory(parent / rel)
        src = parent / name
        if not transaction.fingerprint(src) or manifest.digest(src) != checksum:
            raise Refused("integrity")
        target = source / name
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, target)
    desired = {key: value for key, value in old.items() if key != "directories"}
    if manifest.build(source) != desired:
        raise Refused("integrity")
    return source, desired


def describe(home):
    base, current = installed(home)
    options = backups(base, current)
    return {"installed": current["release"], "backup": options[0][1].name if options else "",
            "previous": options[0][2]["release"] if options else ""}


def prepare(home, current, desired, action):
    # A newer release may add files unknown to the running session. Keep the
    # exact verified installation record for an immediate offline undo. Never
    # expand the deletion allowlist from the installed marker by itself.
    known = set(desired["files"]) | set(manifest.build(runtime.ROOT)["files"])
    receipt = None
    if runtime.ROOT.name == "current" and str(runtime.ROOT.parent) == os.getenv("KUON_WORK"):
        receipt = runtime.ROOT.parent / "pending.json"
        if action == "rollback" and receipt.is_file() and not receipt.is_symlink():
            if json.loads(receipt.read_bytes()) == current:
                known.update(current["files"])
    task = transaction.plan(home, desired, known)
    if task.old != current:
        raise Refused("changed")
    if action == "install" and receipt:
        personal.atomic(receipt, task.new)
    return task


def change(home, action, args):
    if os.geteuid() == 0 or os.environ.get("KUON_PREVIEW") != "0":
        raise Refused("preview")
    if action == "install":
        tag, sha = args
        pinned = release.latest()
        if (pinned["tag"], pinned["sha"]) != (tag, sha):
            raise Refused("changed")
    elif action != "rollback" or len(args) != 1:
        raise Refused("invalid")
    lock = os.open(home, os.O_RDONLY | os.O_DIRECTORY)
    try:
        # The exact same lock, staging, fingerprint checks and backups as ./install.
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        base, current = installed(home)
        profile = runtime.read_profile(home / ".config/kuon/settings.json")
        state = personal.read(home / ".config/kuon/personal.json")
        require_space(base.parent, 12 * release.MIB)
        with tempfile.TemporaryDirectory(prefix=".kuon-update-", dir=base.parent) as temp:
            work = Path(temp)
            if action == "install":
                if release.version(tag) <= release.version("v" + current["release"]):
                    raise Refused("changed")
                source, desired = release.download(work, tag, sha)
            else:
                source, desired = previous(base, current, work, args[0])
            # Never run the downloaded installer or import Python from its tree.
            try:
                tools, _ = runtime.dependencies(source)
                config = devices.configuration(source, work, tools["CONTROLS"], False,
                                               profile["animations"], state)
                if config.parent == work:
                    runtime.checked([tools["NIRI"], "validate", "--config", config])
            except (OSError, ValueError, subprocess.SubprocessError) as exc:
                raise Refused("dependency", str(exc)) from exc
            task = prepare(home, current, desired, action)
            space = sum((source / name).stat().st_size for name in task.writes)
            space += sum((base / name).stat().st_size for name in task.writes + task.deletes
                         if task.before[name])
            require_space(base.parent, space)
            # A shell restart must not interrupt the short rename/rollback phase.
            oldmask = signal.pthread_sigmask(signal.SIG_BLOCK, {signal.SIGHUP, signal.SIGTERM})
            try:
                transaction.apply(task, source)
            finally:
                signal.pthread_sigmask(signal.SIG_SETMASK, oldmask)
        return describe(home)
    finally:
        os.close(lock)


def main(argv):
    action, *args = argv
    home = Path.home()
    if action == "check" and not args:
        latest = release.latest()
        running = (runtime.ROOT / "VERSION").read_text().strip()
        return dict(latest, newer=release.version(latest["tag"]) > release.version("v" + running))
    if action == "status" and not args:
        return {} if os.environ.get("KUON_PREVIEW") != "0" else describe(home)
    return change(home, action, args)


def result(argv):
    try:
        return dict(main(argv), ok=True)
    except Refused as exc:
        return dict(ok=False, error=exc.code, detail=str(exc)[:180])
    except (urllib.error.URLError, TimeoutError, http.client.HTTPException, ConnectionError):
        return dict(ok=False, error="network")
    except (KeyError, TypeError, ValueError, AttributeError, tarfile.TarError, EOFError,
            gzip.BadGzipFile, zlib.error):
        return dict(ok=False, error="integrity")
    except OSError as exc:
        code = {errno.ENOSPC: "space", errno.EDQUOT: "space", errno.EAGAIN: "busy"}.get(exc.errno)
        return dict(ok=False, error=code or "write", detail=str(exc)[:180])
    except RuntimeError as exc:
        return dict(ok=False, error="recovery", detail=str(exc)[:350])


if __name__ == "__main__":
    print(json.dumps(result(sys.argv[1:])))
