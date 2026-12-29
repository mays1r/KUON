"""A per-user transaction on individual files. Never replace the user's tree."""

from dataclasses import dataclass
import json
import os
from pathlib import Path
import shutil
import stat
import tempfile

from inventory import MARKER, contents, digest, directories, validate


def mode(name):
    return 0o755 if name.startswith("bin/") else 0o644


def safe_directory(path):
    if path.is_symlink() or (path.exists() and not path.is_dir()):
        raise ValueError(f"Unsafe directory: {path}")


def fingerprint(path):
    if path.is_symlink() or (path.exists() and not path.is_file()):
        raise ValueError(f"Refusing a symlink or non-file: {path}")
    return (digest(path), stat.S_IMODE(path.stat().st_mode)) if path.exists() else None


@dataclass
class Plan:
    prefix: Path
    old: dict | None
    new: dict | None
    before: dict
    writes: list
    deletes: list
    created_dirs: list

    @property
    def changed(self):
        return bool(self.writes or self.deletes or self.old != self.new)


def plan(home, desired, allowed):
    prefix = home / ".local/share/kuon"
    for path in (home, home / ".local", prefix.parent, prefix):
        safe_directory(path)
    marker = prefix / MARKER
    before = {MARKER: fingerprint(marker)}
    old = None
    if before[MARKER]:
        old = validate(json.loads(marker.read_bytes()), installed=True)
        if not set(old["files"]).issubset(allowed):
            raise ValueError("Unexpected paths in installed manifest. Use the matching release.")
    previous = old["files"] if old else {}
    wanted = desired["files"] if desired else {}
    for name in directories(set(previous) | set(wanted)):
        safe_directory(prefix / name)
    created = [name for name in directories(wanted) if not (prefix / name).exists()]
    writes, deletes = [], []
    for name in sorted(set(previous) | set(wanted)):
        path = prefix / name
        actual = before[name] = fingerprint(path)
        if actual:
            if name not in previous:
                raise ValueError(f"Would overwrite an unmanaged file: {path}")
            if actual != (previous[name], mode(name)):
                raise ValueError(f"Managed file was modified. Preserve/restore it first: {path}")
        if name in wanted and actual != (wanted[name], mode(name)):
            writes.append(name)
        elif name not in wanted and actual:
            deletes.append(name)
    owned = set(old["directories"] if old else []) | set(created)
    new = dict(desired, directories=[d for d in directories(wanted) if d in owned]) if desired else None
    return Plan(prefix, old, new, before, writes, deletes, created)


def empty_only(paths):
    for directory in paths:
        try:
            directory.rmdir()
        except OSError:
            # A nonempty directory belongs to the user as well.
            pass


def apply(task, source):
    if not task.changed:
        return None
    base = task.prefix
    parents = [p for p in (base.parent.parent, base.parent) if not p.exists()]
    created, changed = [], []
    stage = None
    keep_stage = False
    completed = False
    saved = None
    try:
        for path in parents:
            path.mkdir(mode=0o700)
            created.append(path)
        # Keep staging on the target filesystem for atomic renames.
        stage = Path(tempfile.mkdtemp(prefix=".kuon-stage-", dir=base.parent))
        incoming, previous = stage / "new", stage / "previous"
        incoming.mkdir()
        names = task.writes + task.deletes + [MARKER]
        for name in task.writes:
            dest = incoming / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source / name, dest)
            dest.chmod(mode(name))
            if digest(dest) != task.new["files"][name]:
                raise ValueError(f"Source changed during staging: {name}")
        if task.new:
            (incoming / MARKER).write_bytes(contents(task.new))
            (incoming / MARKER).chmod(0o600)
        for name in names:
            if task.before[name]:
                dest = previous / name
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(base / name, dest)
                if fingerprint(dest) != task.before[name]:
                    raise ValueError(f"Target changed during backup: {name}")
        for name in task.created_dirs:
            path = base / name
            path.mkdir(mode=0o700)
            created.append(path)
        for name in names:
            target = base / name
            safe_directory(target.parent)
            if fingerprint(target) != task.before[name]:
                raise ValueError(f"Concurrent change at {target}")
            if name in task.deletes or (name == MARKER and not task.new):
                target.unlink()
            elif not task.before[name]:
                # An atomic create cannot clobber a file racing the check.
                os.link(incoming / name, target)
            else:
                os.replace(incoming / name, target)
            changed.append(name)
        if task.old and task.new:
            backups = base.parent / ".kuon-backups"
            safe_directory(backups)
            if not backups.exists():
                backups.mkdir(mode=0o700)
                created.append(backups)
            candidate = backups / (task.old["release"] + "-" + stage.name.removeprefix(".kuon-stage-"))
            if candidate.exists() or candidate.is_symlink():
                raise ValueError(f"Backup destination exists: {candidate}")
            previous.rename(candidate)
            saved = candidate
        if task.old:
            remaining = set(task.new["directories"]) if task.new else set()
            empty_only(base / d for d in reversed(task.old["directories"]) if d not in remaining)
        completed = True
        return saved
    except BaseException:
        try:
            for name in reversed(changed):
                target = base / name
                if task.before[name]:
                    backup = saved if saved and saved.exists() else stage / "previous"
                    os.replace(backup / name, target)
                else:
                    target.unlink(missing_ok=True)
        except BaseException as rollback:
            keep_stage = True
            raise RuntimeError(f"Rollback failed. Retained staging at {stage}: {rollback}") from rollback
        raise
    finally:
        if stage is not None and not keep_stage:
            shutil.rmtree(stage, ignore_errors=True)
        if not completed:
            empty_only(reversed(created))
