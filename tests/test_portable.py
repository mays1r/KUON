"""Portable ZIP and private profile contract. No real network, user data or credentials."""

import base64
import copy
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "kuon/lib"))
import backups
import desktop
import github_profile as github
import personal
import portable
import runtime
import session

REPO = "sample-user/kuon-save"


class Contents:
    """A single private repo with GitHub Contents compare-and-swap semantics."""

    def __init__(self):
        self.user = dict(id=15, login="sample-user", type="User")
        self.repo = dict(id=78, owner=self.user.copy(), full_name=REPO, private=True, visibility="private",
                         archived=False, fork=False, default_branch="main", permissions={"push": True})
        self.archive = None
        self.sent = []
        self.calls = []
        self.large = False

    def api(self, endpoint, *, raw=False, body=None, optional=False):
        self.calls.append(endpoint)
        if endpoint == "user":
            return self.user
        if endpoint == "repos/" + REPO:
            return self.repo
        sha = github.blob_id(self.archive) if self.archive else None
        if raw:
            assert endpoint == f"repos/{REPO}/git/blobs/{sha}"
            return self.archive
        assert endpoint == f"repos/{REPO}/contents/kuon-profile.zip"
        if body is None:
            assert optional
            if not self.archive:
                return None
            return dict(type="file", path="kuon-profile.zip", size=len(self.archive), sha=sha,
                        encoding="none" if self.large else "base64",
                        content="" if self.large else base64.encodebytes(self.archive).decode(),
                        download_url="https://example.invalid/untrusted")
        assert set(body) == ({"message", "branch", "content", "sha"} if sha else {"message", "branch", "content"})
        assert body.get("sha") == sha and body["branch"] == "main"
        self.sent.append(sha)
        self.archive = base64.b64decode(body["content"], validate=True)
        return {"content": {"sha": github.blob_id(self.archive)}}


class Portable(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.enterContext(patch.dict(os.environ, HOME=str(self.home), KUON_PREVIEW="0",
                                     KUON_CONTROLS="base", XDG_RUNTIME_DIR=str(self.home)))
        os.environ.pop("NIRI_SOCKET", None)
        os.environ.pop("KUON_WORK", None)
        self.path = runtime.profile_path()
        self.folder = self.path.parent
        os.environ["KUON_PROFILE"] = str(self.path)
        session.initialize(self.path)
        personal.atomic(self.path, dict(runtime.DEFAULTS, language="en", favorites=["private.desktop"]))
        personal.atomic(self.folder / "desktop.json",
                        dict(desktop.DEFAULTS, terminalKey="E", browserKey="S", accent="iris",
                             startup=["private.desktop"], files="private.desktop"))
        personal.save(self.path, "panelHeight", 53)
        personal.save(self.path, "plugin", ["network", "units", "bits"])
        personal.save(self.path, "winMode", "gestures")
        personal.save(self.path, "clipboard", "on")
        self.image = runtime.ROOT / "shell/assets/city.jpg"
        self.selected = personal.save(self.path, "import", str(self.image))["state"]["imported"]
        personal.import_wall(self.folder / "wallpapers", str(runtime.ROOT / "shell/assets/ridge.jpg"))
        (self.folder / "passwords").write_text("excluded-secret")
        self.api = Contents()
        self.enterContext(patch.object(github, "api", side_effect=self.api.api))

    def connect(self):
        count = len(self.api.sent)
        self.assertEqual(backups.run(["link", REPO])["repo"], REPO)
        self.assertEqual(len(self.api.sent), count)
        self.assertEqual(json.loads((self.folder / "github.json").read_bytes()), {"repo": REPO, "id": 78})

    def review(self, action, scope="settings"):
        args = [action, REPO, scope]
        review = backups.run(args)["review"]
        self.assertEqual((review["repo"], review["remote"]), (REPO, action))
        return args + ["--confirm", review["token"]]

    def change(self):
        personal.atomic(self.path, dict(runtime.DEFAULTS, language="ru", favorites=["foot.desktop"]))
        personal.atomic(self.folder / "desktop.json", dict(desktop.DEFAULTS, startup=["foot.desktop"]))
        personal.save(self.path, "winMode", "off")
        personal.save(self.path, "clipboard", "paused")
        personal.save(self.path, "panelHeight", 41)
        personal.save(self.path, "wallpaper", "mist")
        personal.save(self.path, "plugin", ["network", "units", "bytes"])

    def restored(self, result, image=False):
        self.assertEqual(result["desktop"]["panelHeight"], 53)
        self.assertEqual(result["settings"]["language"], "en")
        self.assertEqual(result["settings"]["favorites"], ["foot.desktop"])
        self.assertEqual(result["desktop"]["startup"], ["foot.desktop"])
        self.assertEqual(result["desktop"]["files"], "")
        self.assertEqual(result["desktop"]["browserKey"], "S")
        self.assertEqual(result["desktop"]["terminalKey"], "E")
        self.assertEqual(result["desktop"]["winMode"], "off")
        self.assertEqual(result["desktop"]["clipboard"], "paused")
        self.assertEqual(result["personal"]["wallpaper"], "custom" if image else "mist")
        items = result["desktop"]["plugins"]["catalog"]
        self.assertEqual(next(p["state"]["options"]["units"] for p in items if p["id"] == "network"), "bits")
        with zipfile.ZipFile(result["saved"]) as undo:
            self.assertEqual(json.loads(undo.read("panel.json")), {"height": 41})
            self.assertNotIn("github.json", undo.namelist())
            self.assertNotIn("clipboard.json", undo.namelist())
            self.assertNotIn("passwords", undo.namelist())

    def assert_safe(self, raw, image=False):
        with zipfile.ZipFile(io.BytesIO(raw)) as archive:
            names = {"profile.json", "preferences.json"}
            if image:
                names.add("wallpapers/" + self.selected)
                self.assertEqual(archive.read("wallpapers/" + self.selected), self.image.read_bytes())
            self.assertEqual(set(archive.namelist()), names)
            self.assertEqual(json.loads(archive.read("profile.json"))["format"], 2)
            data = archive.read("preferences.json")
            for word in (b"clipboard", b"private.desktop", b"excluded-secret", b"gestures", b"startup",
                         b"token", b"favorites", REPO.encode(), str(self.home).encode()):
                self.assertNotIn(word, data)
            self.assertEqual("wallpaper" in json.loads(data), image)

    def test_local_default_import_restore_undo_without_network(self):
        saved = backups.run(["create"])["saved"]
        exported = backups.run(["export", saved, str(self.home)])["exported"]
        self.assert_safe(Path(exported).read_bytes())
        self.assert_safe(Path(backups.run(["create", "wallpaper"])["saved"]).read_bytes(), True)
        self.change()
        info = backups.run(["inspect", exported])["review"]
        self.assertTrue(info["partial"])
        self.assertIn("bindings", info["changes"])
        self.assertNotIn("wallpaper", info["changes"])
        imported = backups.run(["import", exported, "--confirm", info["token"]])["saved"]
        self.assertEqual(desktop.read(self.path)["accent"], "rose")
        preview = backups.run(["inspect", imported])["review"]
        result = backups.run(["restore", imported, "--confirm", preview["token"]])
        self.restored(result)
        before = result["saved"]
        token = backups.run(["inspect", before])["review"]["token"]
        undo = backups.run(["restore", before, "--confirm", token])
        self.assertEqual(undo["desktop"]["panelHeight"], 41)
        self.assertEqual(undo["desktop"]["clipboard"], "paused")
        self.assertEqual(self.api.calls, [])

    def test_reconnect_private_manual_save_and_verified_restore(self):
        self.assertFalse(backups.result(["push", REPO, "settings"])["ok"])
        self.assertEqual(self.api.calls, [])
        self.connect()
        self.assertEqual(backups.result(["pull", REPO, "settings"])["error"], "missing")
        request = self.review("push")
        self.assertFalse(self.api.sent)
        self.assertFalse(backups.result(request[:-1] + ["0" * 64])["ok"])
        self.assertFalse(self.api.sent)
        backups.run(request)
        self.assert_safe(self.api.archive)
        backups.run(self.review("push", "wallpaper"))
        self.assert_safe(self.api.archive, True)
        calls = self.api.calls.copy()
        self.assertEqual(backups.run(["unlink"])["repo"], "")
        self.assertFalse((self.folder / "github.json").exists())
        self.assertEqual(self.api.calls, calls)
        self.change()
        self.connect()
        self.api.large = True
        settings_only = backups.run(self.review("pull"))
        self.restored(settings_only)
        self.change()
        image = self.folder / "wallpapers" / self.selected
        personal.atomic(self.folder / "personal.json", dict(personal.EMPTY, wallpaper="mist"))
        image.unlink()
        both = backups.run(self.review("pull", "wallpaper"))
        self.restored(both, image=True)
        self.assertEqual(image.read_bytes(), self.image.read_bytes())
        self.assertEqual(len(self.api.sent), 2)

    def test_no_overwrite_on_change_or_reload_failure(self):
        self.connect()
        first = self.review("push")
        second = self.review("push", "wallpaper")
        backups.run(first)
        self.assertEqual(backups.result(second)["error"], "conflict")
        self.assertEqual(len(self.api.sent), 1)
        stale = self.review("pull")
        self.change()
        self.assertEqual(backups.result(stale)["error"], "conflict")
        args = self.review("pull")
        old = {p: p.read_bytes() for p in self.folder.rglob("*") if p.is_file()}
        with (patch.dict(os.environ, KUON_WORK=str(self.home), NIRI_SOCKET="stub"),
              patch.object(backups.devices, "reload_config", side_effect=[ValueError(), None])):
            self.assertEqual(backups.result(args)["error"], "config")
        self.assertEqual(old, {p: p.read_bytes() for p in self.folder.rglob("*") if p.is_file()})
        self.assertEqual(backups.run(["list"])["items"][0]["kind"], "before")
        self.api.repo["id"] += 1
        self.assertEqual(backups.result(args)["error"], "conflict")

    def test_invalid_repo_public_owner_and_permission_changes_refused(self):
        for bad in ("--help", "sample-user/../repo", "https://github.com/a/b", "a/.", "-u/test", "a/b;echo", "a/b\\n"):
            self.assertFalse(backups.result(["link", bad])["ok"])
        self.assertFalse(self.api.calls)
        for delta in ({"private": False}, {"visibility": "public"}, {"fork": True}, {"archived": True},
                      {"permissions": {"push": False}}, {"owner": {"id": 71}}, {"full_name": "other/repo"}):
            with patch.dict(self.api.repo, delta):
                self.assertEqual(backups.result(["link", REPO])["error"], "private")
        self.connect()
        args = self.review("push")
        self.api.repo["private"] = False
        self.assertEqual(backups.result(args)["error"], "private")
        self.assertFalse(self.api.sent)

    def test_reject_legacy_remote_opaque_fields_and_unsupported_schema(self):
        self.connect()
        self.api.archive = Path(backups.run(["create", "full"])["saved"]).read_bytes()
        self.assertFalse(backups.result(["pull", REPO, "settings"])["ok"])
        value = portable.collect(backups.snapshot(self.folder)[1])
        for key, unsafe in (("version", 2), ("version", True), ("module", "arbitrary"),
                            ("wallpaper", "../../file"), ("language", "other"),
                            ("desktop", value["desktop"] | {"startup": ["foot.desktop"]}),
                            ("desktop", value["desktop"] | {"browserKey": "E"}),
                            ("panel", {"height": 900}), ("interface", {"command": "run"}), ("extensions", {})):
            item = copy.deepcopy(value)
            item[key] = unsafe
            entry = portable.dumps(item)
            hashes = {"preferences.json": backups.digest(entry)}
            output = io.BytesIO()
            with zipfile.ZipFile(output, "w") as archive:
                archive.writestr("profile.json", json.dumps(dict(project="KUON", format=2, files=hashes)))
                archive.writestr("preferences.json", entry)
            self.api.archive = output.getvalue()
            self.assertFalse(backups.result(["pull", REPO, "settings"])["ok"], key)
            self.assertFalse(backups.result(["push", REPO, "settings"])["ok"], key)
        self.assertFalse(self.api.sent)


class Auth(unittest.TestCase):
    def test_gh_no_shell_args_debug_or_error_details(self):
        with patch.dict(os.environ, GH_DEBUG="api", GH_HOST="untrusted.invalid"), patch.object(subprocess, "run") as run:
            run.return_value = subprocess.CompletedProcess([], 0, b"{}", b"")
            github.api("repos/sample-user/kuon-save/contents/kuon-profile.zip", body={"content": "sentinel"})
            cmd, = run.call_args.args
            opts = run.call_args.kwargs
            self.assertEqual(cmd[:4], ["/usr/bin/gh", "api", "--hostname", "github.com"])
            self.assertNotIn("sentinel", str(cmd))
            self.assertNotIn("GH_DEBUG", opts["env"])
            self.assertNotIn("GH_HOST", opts["env"])
            self.assertNotIn("shell", opts)
            self.assertIn(b"sentinel", opts["input"])
            for status, reason in ((401, "auth"), (422, "conflict"), (409, "conflict"), (403, "denied")):
                run.return_value = subprocess.CompletedProcess([], 1, b"", f"private HTTP {status}".encode())
                with self.assertRaisesRegex(github.Error, "^" + reason + "$"):
                    github.api("user", body={"content": "sentinel"})
