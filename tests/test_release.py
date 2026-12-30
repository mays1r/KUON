"""Release metadata, archive allowlist and update refusal paths, entirely offline."""

import io
import json
from pathlib import Path
import os
import tarfile
import tempfile
import unittest
from unittest.mock import patch
import urllib.error

from test_install import inventory
import manifest
import release
import updates

SHA = "1" * 40
OBJECT = "2" * 40
TAG = "v0.2.0"
ROOT = "KUON-" + SHA


def archive(items, sha=SHA):
    """Generate the same prefix and global commit comment as git archive."""
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w:gz", format=tarfile.PAX_FORMAT,
                      pax_headers={"comment": sha}, compresslevel=1) as tar:
        for name, data in items:
            entry = tarfile.TarInfo(name)
            if data is None:
                entry.type, entry.linkname = tarfile.SYMTYPE, "../../outside"
                tar.addfile(entry)
            else:
                entry.size = len(data)
                tar.addfile(entry, io.BytesIO(data))
    return buf.getvalue()


class StableRelease(unittest.TestCase):
    def setUp(self):
        self.info = dict(tag_name=TAG, draft=False, prerelease=False, target_commitish=SHA,
                         body="**New** [controls](https://example.invalid/)\nNo scripts\u202e",
                         tarball_url="https://example.invalid/not-kuon")
        self.commit = dict(type="commit", sha=SHA)
        self.job = dict(head_sha=SHA, head_branch="main", event="push", status="completed",
                        path=".github/workflows/check.yml", conclusion="success")
        self.ref = dict(ref="refs/tags/" + TAG, object=dict(type="tag", sha=OBJECT))
        self.tag = dict(tag=TAG, sha=OBJECT, object=self.commit)
        self.responses = {
            "/releases/latest": self.info,
            "/git/ref/tags/" + TAG: self.ref,
            "/git/tags/" + OBJECT: self.tag,
            "/actions/runs?head_sha=" + SHA + "&event=push": {"workflow_runs": [self.job]},
        }
        api = patch.object(release, "api", side_effect=self.responses.__getitem__)
        api.start()
        self.addCleanup(api.stop)

    def test_annotated_or_direct_tag_and_successful_main_run(self):
        for ref in (self.ref["object"], self.commit):
            self.ref["object"] = ref
            self.assertEqual(release.latest(), dict(tag=TAG, sha=SHA, notes="New controls\nNo scripts"))

    def test_only_stable_tags(self):
        for tag in ("v1.0.0-rc1", "v1.2", "main", "v0.2.0\n", "v0.2.0/../", "v00.2.0", "0.2.0"):
            with self.assertRaises(ValueError):
                release.version(tag)
        self.assertGreater(release.version("v0.1.10"), release.version("v0.1.9"))

    def test_metadata_mismatches_are_not_updates(self):
        for target, key, bad in (
                (self.info, "draft", True), (self.info, "prerelease", True),
                (self.info, "target_commitish", OBJECT), (self.tag, "tag", "v1.0.0"),
                (self.tag, "sha", SHA), (self.ref, "ref", "refs/heads/main"),
                (self.commit, "sha", "a" * 39), (self.commit, "type", "tree"),
                (self.job, "head_sha", OBJECT), (self.job, "event", "pull_request"),
                (self.job, "head_branch", "other"), (self.job, "conclusion", "failure"),
                (self.job, "status", "queued"), (self.job, "path", "other.yml")):
            with self.subTest(field=key), patch.dict(target, {key: bad}):
                self.assertEqual(updates.result(["check"])["error"], "integrity")

    def test_preview_refuses_mutations_even_before_fetch(self):
        with patch.dict(os.environ, KUON_PREVIEW="1"), patch.object(release, "latest") as latest:
            self.assertEqual(updates.result(["status"]), {"ok": True})
            for args in (["install", TAG, SHA], ["rollback", "0.1.2-12345678"]):
                self.assertEqual(updates.result(args), {"ok": False, "error": "preview", "detail": ""})
            latest.assert_not_called()

    def test_network_failure_has_no_fallback_branch(self):
        with patch.object(release, "api", side_effect=urllib.error.URLError("offline")) as api:
            self.assertEqual(updates.result(["check"]), {"ok": False, "error": "network"})
            api.assert_called_once_with("/releases/latest")


class Archive(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.temp = Path(tmp.name)
        source = self.temp / "fixture"
        self.items = []
        for name in sorted(manifest.REQUIRED):
            file = source / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_bytes(b"0.2.0\n" if name == "VERSION" else b"fixture")
            self.items.append((ROOT + "/kuon/" + name, file.read_bytes()))
        self.inventory = inventory.contents(inventory.build(source))
        self.items.append((ROOT + "/installer/payload.json", self.inventory))
        self.items.append((ROOT + "/installer/main.py", b"raise RuntimeError('never imported')"))

    def unpack(self, items, tag=TAG, comment=SHA):
        work = Path(tempfile.mkdtemp(dir=self.temp))
        packed = work / "download.tar.gz"
        packed.write_bytes(archive(items, comment))
        return release.unpack(work, packed, SHA, self.inventory, tag)

    def test_only_pinned_payload_is_extracted(self):
        new, desired = self.unpack(self.items)
        self.assertEqual(desired, json.loads(self.inventory))
        self.assertEqual(inventory.build(new), desired)
        self.assertFalse((new.parent / "installer").exists())

    def test_bad_archive_paths_duplicates_and_links(self):
        for name, content in (
                ("../outside", b""), ("/absolute", b""), ("other/file", b""),
                (ROOT + "/kuon/../../outside", b""), (ROOT + "/link", None),
                (ROOT + "/a//b", b""), (ROOT + "/a\\b", b""), (ROOT + "/kuon/lib/hidden.py", b""),
                self.items[0]):
            with self.subTest(path=name), self.assertRaises(ValueError):
                self.unpack([*self.items, (name, content)])
        self.assertFalse((self.temp / "outside").exists())

    def test_commit_version_manifest_and_all_hashes_must_match(self):
        with self.assertRaises(ValueError):
            self.unpack(self.items, tag="v0.1.3")
        with self.assertRaises(ValueError):
            self.unpack(self.items, comment=OBJECT)
        for i in (0, 2, -2):
            missing = self.items.copy()
            missing.pop(i)
            with self.assertRaises(ValueError):
                self.unpack(missing)
        for i in (0, 2, -2):
            damaged = self.items.copy()
            damaged[i] = (damaged[i][0], damaged[i][1] + b"x")
            with self.assertRaises(ValueError):
                self.unpack(damaged)

    def test_stream_bounds_and_no_redirect(self):
        out = io.BytesIO()
        with self.assertRaises(ValueError):
            release.transfer(io.BytesIO(b"oversized"), out, 4)
        self.assertLessEqual(len(out.getvalue()), 4)
        self.assertIsNone(release.NoRedirect().redirect_request(None, None, 302, "", {},
                                                               "https://example.invalid"))
