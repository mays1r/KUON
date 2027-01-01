"""Exercise the actual user installer and the SDDM helper in private roots."""

from pathlib import Path
import json
import os
import shutil
import stat
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

REPO = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(REPO / "installer"), str(REPO / "kuon/lib")]
import inventory
import runtime
import system_session as system
import transaction


def snapshot(root, timestamps=False):
    state = {}
    for path in sorted(root.rglob("*")):
        key = path.relative_to(root).as_posix()
        if path.is_symlink():
            state[key] = ("link", os.readlink(path))
        elif path.is_dir():
            state[key] = ("dir",)
        else:
            meta = path.stat()
            state[key] = (inventory.digest(path), stat.S_IMODE(meta.st_mode),
                          meta.st_mtime_ns if timestamps else None)
    return state


class PrivateHome(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="kuon-test-")
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)
        self.base = self.home / ".local/share/kuon"
        self.source = inventory.SOURCE
        self.bundle = inventory.verified_source()
        self.allowed = self.bundle["files"]

    def put(self, path, data):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(data)
        return path

    def plan(self, desired):
        return transaction.plan(self.home, desired, self.allowed)

    def install(self):
        transaction.apply(self.plan(self.bundle), self.source)

    def cli(self, command, *args, success=True, answer=""):
        result = subprocess.run([REPO / command, *args], capture_output=True, text=True,
                                input=answer, env=dict(os.environ, HOME=str(self.home)),
                                timeout=30, cwd=self.home)
        self.assertEqual(success, result.returncode == 0, result.stdout + result.stderr)
        return result.stdout + result.stderr


class InstallTests(PrivateHome):
    def test_bundle_matches_checkout(self):
        self.assertEqual(len(self.allowed), len(inventory.build()["files"]))
        self.assertEqual(self.bundle["release"], "1.1.0")

    def test_cli_readonly_repeated_install_remove(self):
        self.put(self.home / ".config-angelos/test", "do not edit")
        self.put(self.home / ".config/niri/config.kdl", "outside KUON")
        self.put(self.home / ".local/bin/niri", "an unrelated shim")
        original = self.put(self.home / ".config/kuon/settings.json", json.dumps(
            dict(runtime.DEFAULTS, language="en", wallpaper="grid", animations=False)))
        before = snapshot(self.home, True)
        self.assertIn("No files written", self.cli("install", "--check"))
        self.assertEqual(before, snapshot(self.home, True))
        self.cli("install")
        self.assertTrue(os.access(self.base / "bin/kuon-session", os.X_OK))
        foreign = self.put(self.base / "shell/notes.txt", "user-owned")
        installed = snapshot(self.home, True)
        self.assertIn("Already up to date", self.cli("install"))
        self.cli("uninstall", "--check")
        self.assertEqual(installed, snapshot(self.home, True))
        self.cli("uninstall")
        self.assertIn("Already absent", self.cli("uninstall"))
        self.assertEqual(foreign.read_text(), "user-owned")
        self.assertEqual(json.loads(original.read_text())["language"], "en")
        for name, value in before.items():
            self.assertEqual(snapshot(self.home, True)[name], value)
        self.assertFalse((self.base / inventory.MARKER).exists())
        self.assertFalse((self.base / "bin/kuon-session").exists())

    def test_decline_privileged_changes(self):
        self.install()
        state = snapshot(self.home, True)
        self.assertIn("Cancelled", self.cli("install", "--register-session", success=False, answer="no\n"))
        self.assertIn("Cancelled", self.cli("uninstall", "--unregister-session", success=False, answer="N\n"))
        self.assertEqual(state, snapshot(self.home, True))

    def test_existing_file_and_symlink_refused(self):
        foreign = self.put(self.base / "bin/kuonctl", "mine")
        self.cli("install", success=False)
        self.assertEqual(foreign.read_text(), "mine")
        foreign.unlink()
        outside = self.put(self.home / "AngelOS/keep", "mine")
        foreign.symlink_to(outside)
        prior = snapshot(self.home, True)
        self.cli("install", "--check", success=False)
        self.assertEqual(snapshot(self.home, True), prior)

    def test_symlink_ancestor_refused(self):
        other = self.home / "elsewhere"
        other.mkdir()
        (self.home / ".local").symlink_to(other)
        self.cli("install", success=False)
        self.assertEqual(list(other.iterdir()), [])

    def test_corrupt_or_traversing_manifest_cannot_remove_anything(self):
        self.install()
        target = self.put(self.home / "keep", "unchanged")
        manifest = self.base / inventory.MARKER
        valid = json.loads(manifest.read_text())
        for invalid in ("not json", "{}", json.dumps(dict(valid, format=999)),
                        json.dumps(dict(valid, directories=[".."])),
                        json.dumps(dict(valid, files={**valid["files"], "../../../keep": inventory.digest(target)})),
                        json.dumps(dict(valid, files={**valid["files"], "shell/Other.qml": inventory.digest(target)}))):
            with self.subTest(invalid=invalid[:30]):
                manifest.write_text(invalid)
                before = snapshot(self.home, True)
                self.cli("uninstall", success=False)
                self.assertEqual(before, snapshot(self.home, True))

    def test_bad_profile_does_not_get_overwritten(self):
        path = self.home / ".config/kuon/settings.json"
        for key, value in (("language", "xx"), ("animations", 1), ("wallpaper", "../../oops"),
                           ("version", True), ("favorites", ["../app.desktop"])):
            with self.subTest(key=key):
                self.put(path, json.dumps({**runtime.DEFAULTS, key: value}))
                before = snapshot(self.home, True)
                self.cli("install", success=False)
                self.assertEqual(before, snapshot(self.home, True))

    def test_modified_code_is_preserved(self):
        self.install()
        path = self.put(self.base / "shell/shell.qml", "personal edit")
        self.cli("uninstall", success=False)
        self.cli("install", success=False)
        self.assertEqual(path.read_text(), "personal edit")

    def upgrade(self):
        old = self.home / "previous"
        shutil.copytree(self.source, old)
        self.put(old / "VERSION", "1.0.1\n")
        self.put(old / "shell/assets/mark.svg", "<svg/>")
        transaction.apply(self.plan(inventory.build(old)), old)
        # The corruption tests mutate the candidate. Keep both trees private.
        new = self.home / "candidate"
        shutil.copytree(self.source, new)
        return new, self.plan(self.bundle)

    def test_upgrade_backs_up_only_changed_files(self):
        new, task = self.upgrade()
        self.assertEqual(len(task.writes), 2)
        before = (self.base / "bin/kuonctl").stat().st_ino
        saved = transaction.apply(task, new)
        self.assertEqual({p.relative_to(saved).as_posix() for p in saved.rglob("*") if p.is_file()},
                         {"VERSION", "shell/assets/mark.svg", inventory.MARKER})
        self.assertEqual((saved / "VERSION").read_text().strip(), "1.0.1")
        self.assertEqual((self.base / "VERSION").read_text().strip(), "1.1.0")
        self.assertEqual((self.base / "bin/kuonctl").stat().st_ino, before)

    def test_rollback_after_partial_upgrade(self):
        new, task = self.upgrade()
        before = snapshot(self.home, True)
        replace = os.replace

        def fail_once(src, dst):
            if Path(dst).name == "mark.svg" and "new" in Path(src).parts:
                raise OSError("injected write failure")
            replace(src, dst)
        with patch.object(transaction.os, "replace", side_effect=fail_once):
            with self.assertRaisesRegex(OSError, "injected"):
                transaction.apply(task, new)
        self.assertEqual(before, snapshot(self.home, True))

    def test_rollback_after_partial_first_install(self):
        before = snapshot(self.home)
        link = os.link
        calls = 0

        def fail_once(src, dst):
            nonlocal calls
            calls += 1
            if calls == 4:
                raise OSError("injected")
            link(src, dst)
        with patch.object(transaction.os, "link", side_effect=fail_once):
            with self.assertRaisesRegex(OSError, "injected"):
                self.install()
        self.assertEqual(before, snapshot(self.home))

    def test_failed_backup_commit_restores_tree_and_new_directories(self):
        new, _ = self.upgrade()
        self.put(new / "shell/extra/Another.qml", "import QtQuick\nItem {}\n")
        task = self.plan(inventory.build(new))
        before = snapshot(self.home, True)
        with patch.object(Path, "rename", side_effect=OSError("injected backup error")):
            with self.assertRaisesRegex(OSError, "backup error"):
                transaction.apply(task, new)
        self.assertEqual(before, snapshot(self.home, True))

    def test_staging_detects_tampered_source(self):
        new, task = self.upgrade()
        (new / "VERSION").write_text("replaced during install")
        before = snapshot(self.home, True)
        with self.assertRaisesRegex(ValueError, "during staging"):
            transaction.apply(task, new)
        self.assertEqual(before, snapshot(self.home, True))

    def test_no_root_session_in_preview(self):
        env = dict(os.environ, HOME=str(self.home), DISPLAY=":unused")
        proc = subprocess.run([self.source / "bin/kuon-session"], capture_output=True,
                              text=True, env=env, timeout=5)
        self.assertNotEqual(proc.returncode, 0)
        self.assertIn("SDDM", proc.stderr)
        self.assertEqual(snapshot(self.home), {})


class RegistrationTests(PrivateHome):
    def setUp(self):
        super().setUp()
        # Match the system helper's umask even when a user has umask 0002.
        self.addCleanup(os.umask, os.umask(0o022))

    def test_group_writable_parent_is_refused(self):
        folder = self.home / "usr"
        folder.mkdir()
        folder.chmod(0o775)
        with self.assertRaisesRegex(ValueError, "Untrusted"):
            system.change(self.home, True)
        self.assertEqual(list(folder.iterdir()), [])

    def test_registration_in_private_root(self):
        other = self.put(self.home / "usr/share/wayland-sessions/angelos.desktop", "mine")
        self.assertEqual(len(system.change(self.home, True)), 2)
        self.assertEqual(system.change(self.home, True), [])
        desktop = self.home / system.SESSION
        self.assertIn("Exec=/" + str(system.LAUNCHER) + "\n", desktop.read_text())
        self.assertTrue(os.access(self.home / system.LAUNCHER, os.X_OK))
        subprocess.run(["sh", "-n", self.home / system.LAUNCHER], check=True)
        if shutil.which("desktop-file-validate"):
            subprocess.run(["desktop-file-validate", desktop], check=True)
        self.assertEqual(len(system.change(self.home, False)), 2)
        self.assertEqual(system.change(self.home, False), [])
        self.assertEqual(other.read_text(), "mine")

    def test_foreign_registration_and_edits_block_both_actions(self):
        path = self.put(self.home / system.SESSION, "not ours")
        for register in (True, False):
            with self.assertRaises(ValueError):
                system.change(self.home, register)
        self.assertFalse((self.home / system.LAUNCHER).exists())
        self.assertEqual(path.read_text(), "not ours")
        path.unlink()
        system.change(self.home, True)
        path.write_text("edited")
        with self.assertRaises(ValueError):
            system.change(self.home, False)
        self.assertTrue((self.home / system.LAUNCHER).exists())

    def test_registration_failure_rolls_back(self):
        create = system.create

        def fail_entry(root, entry):
            if entry == system.SESSION:
                raise OSError("injected")
            create(root, entry)
        with patch.object(system, "create", side_effect=fail_entry):
            with self.assertRaises(OSError):
                system.change(self.home, True)
        self.assertFalse((self.home / system.LAUNCHER).exists())
        self.assertFalse((self.home / system.SESSION).exists())
