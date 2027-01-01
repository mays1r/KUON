"""First run, private portable profiles and the explicit restore boundary."""

import errno
import json
import os
from pathlib import Path
import stat
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "kuon/lib"))
import backups
import desktop
import personal
import runtime
import session


class Profiles(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.enterContext(patch.dict(os.environ, HOME=str(self.home), KUON_PREVIEW="0",
                                     KUON_CONTROLS="base", XDG_RUNTIME_DIR=str(self.home)))
        os.environ.pop("NIRI_SOCKET", None)
        os.environ.pop("KUON_WORK", None)
        self.profile = runtime.profile_path()
        self.folder = self.profile.parent
        os.environ["KUON_PROFILE"] = str(self.profile)

    def files(self):
        return {p.relative_to(self.folder): p.read_bytes() for p in self.folder.rglob("*") if p.is_file()}

    def login(self, mode):
        tools = dict(CONTROLS=mode, NIRI="/usr/bin/niri")
        with patch.object(session, "dependencies", return_value=(tools, {})), patch.object(os, "execve") as call:
            session.launch(False)
        return call.call_args.args[2]

    def test_first_run_only_and_native_first(self):
        for mode in ("release", "base", "xkb"):
            with self.subTest(mode=mode), patch.dict(os.environ, HOME=str(self.home / mode)):
                profile = runtime.profile_path()
                env = self.login(mode)
                options = json.loads(env["KUON_DESKTOP"])
                self.assertEqual(env["KUON_OFFER_WIN"], "0" if mode == "release" else "1")
                self.assertEqual(options["winMode"], "native")
                self.assertFalse(profile.with_name("win.json").exists())
                self.assertEqual(options["start"], "compact")
                self.assertFalse(options["listStart"])
                self.assertTrue(options["occupiedOnly"])
                self.assertNotIn("workspaceStyle", options)
                self.assertFalse(profile.with_name("workspaces.json").exists())
                self.assertEqual(self.login(mode)["KUON_OFFER_WIN"], "0")
                personal.save(profile, "winMode", "off")
                personal.atomic(profile.with_name("workspaces.json"), {"style": "numbers"})
                personal.save(profile, "occupiedOnly", False)
                again = json.loads(self.login(mode)["KUON_DESKTOP"])
                self.assertEqual(again["winMode"], "off")
                self.assertNotIn("workspaceStyle", again)
                self.assertEqual(json.loads(profile.with_name("workspaces.json").read_text()), {"style": "numbers"})
                self.assertFalse(again["occupiedOnly"])

    def test_existing_profile_keeps_exact_fields_and_consent(self):
        session.prepare_profile(self.profile)
        personal.atomic(self.folder / "desktop.json", dict(desktop.DEFAULTS, browserKey="S", start="expanded"))
        personal.save(self.profile, "winMode", "gestures")
        before = self.files()
        env = self.login("base")
        self.assertEqual(env["KUON_OFFER_WIN"], "0")
        prefs = json.loads(env["KUON_DESKTOP"])
        self.assertNotIn("workspaceStyle", prefs)
        self.assertFalse(prefs["occupiedOnly"])
        self.assertEqual((prefs["start"], prefs["browserKey"], prefs["winMode"]), ("expanded", "S", "gestures"))
        self.assertEqual(before, self.files())
        self.profile.unlink()  # a partial profile still isn't a new one
        self.assertFalse(session.initialize(self.profile)[1])
        self.assertEqual(desktop.win_mode(self.profile), "gestures")
        self.assertFalse((self.folder / "workspaces.json").exists())

    def test_portable_profile_copy_only_restore_and_undo(self):
        session.initialize(self.profile)
        personal.atomic(self.profile, dict(runtime.DEFAULTS, language="en", favorites=["foot.desktop"]))
        personal.atomic(self.folder / "desktop.json", dict(desktop.DEFAULTS, browserKey="S", startup=["foot.desktop"]))
        personal.atomic(self.folder / "outputs.json", dict(version=1, outputs={
            "9" * 64: dict(mode=[1366, 768, 60000], rotation="Normal", scale=1.0)}))
        personal.save(self.profile, "winMode", "gestures")
        personal.atomic(self.folder / "workspaces.json", {"style": "icons"})
        original = runtime.ROOT / "shell/assets/city.jpg"
        name = personal.save(self.profile, "import", str(original))["state"]["imported"]
        expected = self.files()
        for item in ("credentials.json", "tokens", "id_ed25519", ".history", "wallpapers/private.jpg"):
            (self.folder / item).write_text("unrelated")
        source = backups.run(["create", "full"])["saved"]
        folder = self.home / "Моя копия #1"
        folder.mkdir()
        portable = backups.run(["export", source, str(folder)])["exported"]
        self.assertEqual(stat.S_IMODE(Path(portable).stat().st_mode), 0o600)
        with zipfile.ZipFile(portable) as archive:
            self.assertEqual(set(archive.namelist()), {str(p) for p in expected} | {"profile.json"})
            self.assertEqual(archive.read("wallpapers/" + name), original.read_bytes())

        # A different profile must not inherit keyboard access from the archive.
        os.environ["HOME"] = str(self.home / "second")
        self.profile = runtime.profile_path()
        self.folder = self.profile.parent
        os.environ["KUON_PROFILE"] = str(self.profile)
        session.initialize(self.profile)
        personal.save(self.profile, "winMode", "off")
        personal.atomic(self.folder / "workspaces.json", {"style": "numbers"})
        (self.folder / "private.key").write_text("keep")
        old = self.files()
        info = backups.run(["inspect", portable])["review"]
        self.assertTrue(info["skipWin"])
        self.assertEqual(info["startup"], ["foot.desktop"])
        self.assertEqual(info["images"], 1)
        imported = backups.run(["import", portable, "--confirm", info["token"]])["saved"]
        self.assertEqual(self.files(), old)
        self.assertEqual(len(backups.run(["list"])["items"]), 1)
        review = backups.run(["inspect", imported])["review"]
        result = backups.run(["restore", imported, "--confirm", review["token"]])
        self.assertIn("-before-", result["saved"])
        self.assertNotIn("workspaceStyle", result["desktop"])
        self.assertEqual(result["desktop"]["browserKey"], "S")
        self.assertEqual(result["desktop"]["winMode"], "off")
        self.assertEqual(result["settings"]["language"], "en")
        for p, raw in expected.items():
            if p.name != "win.json":
                self.assertEqual((self.folder / p).read_bytes(), raw)
        undo = result["saved"]
        token = backups.run(["inspect", undo])["review"]["token"]
        backups.run(["restore", undo, "--confirm", token])
        self.assertEqual(self.files(), old | {Path("wallpapers") / name: original.read_bytes()})

    def test_confirmation_covers_both_profiles(self):
        session.initialize(self.profile)
        path = backups.run(["create", "full"])["saved"]
        token = backups.run(["inspect", path])["review"]["token"]
        personal.save(self.profile, "winMode", "off")
        before = self.files()
        self.assertFalse(backups.result(["restore", path])["ok"])
        self.assertEqual(backups.result(["restore", path, "--confirm", token])["error"], "changed")
        token = backups.run(["inspect", path])["review"]["token"]
        Path(path).write_bytes(Path(backups.run(["create", "full"])["saved"]).read_bytes())
        for action in ("restore", "import"):
            self.assertEqual(backups.result([action, path, "--confirm", token])["error"], "changed")
        self.assertEqual(self.files(), before)
        self.assertEqual(len(backups.run(["list"])["items"]), 2)

    def test_invalid_archives_and_linked_files(self):
        session.initialize(self.profile)
        before = self.files()
        path = self.home / "outside.zip"
        path.write_bytes(b"not a ZIP")
        self.assertEqual(backups.result(["inspect", str(path)])["error"], "invalid")
        for bad, raw in [("../escape", b"bad"), ("wallpapers/../../escape", b"bad"),
                         ("/absolute", b"bad"), ("id_rsa", b"bad"), ("link", b"bad"),
                         ("duplicate", b"bad"), ("checksum", b"bad"), ("compression", b"bad"),
                         ("interface.json", b'{"token": "bad"}'), ("workspaces.json", b'{"style":"bad"}'),
                         ("win.json", b'{"mode":"off","mode":"gestures"}'),
                         ("desktop.json", json.dumps(dict(desktop.DEFAULTS, terminalKey="I")).encode()),
                         ("desktop.json", json.dumps(dict(desktop.DEFAULTS, startup=["../x.desktop"])).encode()),
                         ("outputs.json", b'{"version":1,"outputs":{"bad": {}}}'),
                         ("personal.json", json.dumps(dict(personal.EMPTY, imported="a"*64+".png")).encode()),
                         ("wallpapers/" + "a"*64 + ".jpg", b"\xff\xd8\xffbad"),
                         ("settings.json", b" " * 65537)]:
            with self.subTest(entry=bad):
                data = {"settings.json": self.profile.read_bytes()}
                if bad not in ("link", "duplicate", "checksum", "compression"):
                    data[bad] = raw
                files = {k: backups.digest(v) for k, v in data.items()}
                if bad == "checksum":
                    files["settings.json"] = "0" * 64
                with zipfile.ZipFile(path, "w") as archive:
                    archive.writestr("profile.json", json.dumps(dict(backups.HEADER, files=files)))
                    for key, value in data.items():
                        info = zipfile.ZipInfo(key)
                        if bad == "link":
                            info.external_attr = stat.S_IFLNK << 16
                        if bad == "compression":
                            info.compress_type = zipfile.ZIP_DEFLATED
                        archive.writestr(info, value)
                        if bad == "duplicate":
                            with self.assertWarns(UserWarning):
                                archive.writestr(info, value)
                self.assertFalse(backups.result(["inspect", str(path)])["ok"])
        self.assertEqual(self.files(), before)
        self.assertFalse((self.home / "escape").exists())
        self.assertFalse(backups.run(["list"])["items"])
        (self.folder / "desktop.json").symlink_to(self.profile)
        self.assertFalse(backups.result(["create"])["ok"])

    def test_write_or_reload_failure_reverts_profile(self):
        session.initialize(self.profile)
        personal.atomic(self.profile, dict(runtime.DEFAULTS, language="en"))
        personal.atomic(self.folder / "desktop.json", dict(desktop.DEFAULTS, gaps=19))
        path = backups.run(["create"])["saved"]
        personal.atomic(self.profile, runtime.DEFAULTS)
        personal.save(self.profile, "showDate", True)
        (self.folder / "desktop.json").unlink()
        before = self.files()
        args = ["restore", path, "--confirm", backups.run(["inspect", path])["review"]["token"]]
        replace = os.replace

        def fail(source, dest):
            if dest.name == "interface.json":
                raise OSError(errno.ENOSPC, "full")
            replace(source, dest)

        with patch.object(os, "replace", side_effect=fail):
            self.assertEqual(backups.result(args)["error"], "space")
        self.assertEqual(self.files(), before)
        with (patch.dict(os.environ, KUON_WORK=str(self.home), NIRI_SOCKET="test"),
              patch.object(backups.devices, "reload_config", side_effect=[ValueError(), None]) as reload):
            self.assertEqual(backups.result(args)["error"], "config")
            self.assertEqual(reload.call_count, 2)
        self.assertEqual(self.files(), before)
        self.assertEqual(sum(i["kind"] == "before" for i in backups.run(["list"])["items"]), 2)

    def test_preview_cannot_write_to_real_profile_or_export_outside(self):
        session.initialize(self.profile)
        old = self.files()
        work = self.home / "preview"
        preview = work / "config/kuon/settings.json"
        os.environ.update(KUON_PREVIEW="1", XDG_RUNTIME_DIR=str(work))
        self.assertFalse(backups.result(["create"])["ok"])
        os.environ["KUON_PROFILE"] = str(preview)
        session.initialize(preview)
        source = backups.run(["create"])["saved"]
        self.assertTrue(Path(source).is_relative_to(work))
        self.assertEqual(backups.result(["export", source, str(self.home)])["error"], "preview")
        self.assertTrue(Path(backups.run(["export", source, str(work)])["exported"]).is_relative_to(work))
        self.assertEqual(self.files(), old)
