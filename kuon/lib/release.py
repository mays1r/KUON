"""Read a stable KUON release. No URL from the JSON response is ever followed."""

import gzip
import json
from pathlib import PurePosixPath
import re
import shutil
import tarfile
import time
import urllib.request

from manifest import build, validate

REPO = "mays1r/KUON"
API = f"https://api.github.com/repos/{REPO}"
MIB = 1024 * 1024
SHA = re.compile(r"[0-9a-f]{40}")
TAG = re.compile(r"v(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})\.(0|[1-9][0-9]{0,5})")


def version(tag):
    match = TAG.fullmatch(tag)
    if not match:
        raise ValueError("Expected a stable vX.Y.Z tag")
    return tuple(map(int, match.groups()))


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def transfer(reader, writer, limit):
    deadline = time.monotonic() + 90
    while True:
        data = reader.read(min(128 * 1024, limit + 1))
        if not data:
            return
        if time.monotonic() > deadline:
            raise TimeoutError("Download timed out")
        limit -= len(data)
        if limit < 0:
            raise ValueError("Release exceeds the size limit")
        writer.write(data)


def request(url, output=None):
    opener = urllib.request.build_opener(NoRedirect)
    req = urllib.request.Request(url, headers={"User-Agent": "KUON-release-checker",
                                             "Cache-Control": "no-cache"})
    with opener.open(req, timeout=15) as response:
        if response.status != 200:
            raise ValueError("Unexpected response")
        if output is not None:
            transfer(response, output, 48 * MIB)
        else:
            raw = response.read(MIB + 1)
            if len(raw) > MIB:
                raise ValueError("Release metadata is too large")
            return raw


def api(path):
    obj = json.loads(request(API + path))
    if not isinstance(obj, dict):
        raise ValueError("Invalid GitHub metadata")
    return obj


def latest():
    release = api("/releases/latest")
    tag = release["tag_name"]
    version(tag)
    if release["draft"] is not False or release["prerelease"] is not False:
        raise ValueError("Release is not stable")
    ref = api("/git/ref/tags/" + tag)
    if ref["ref"] != "refs/tags/" + tag:
        raise ValueError("Wrong release ref")
    obj = ref["object"]
    if obj["type"] == "tag" and SHA.fullmatch(obj["sha"]):
        annotated = api("/git/tags/" + obj["sha"])
        if annotated["tag"] != tag or annotated["sha"] != obj["sha"]:
            raise ValueError("Wrong annotated tag")
        obj = annotated["object"]
    sha = obj["sha"]
    if obj["type"] != "commit" or not SHA.fullmatch(sha):
        raise ValueError("Expected a commit")
    target = release["target_commitish"]
    if target != sha and target != "main":
        raise ValueError("Tag and release disagree")
    # A release created with target_commitish=main is still pinned to the tag's
    # exact commit. Require the successful main workflow for that commit.
    runs = api("/actions/runs?head_sha=" + sha + "&event=push")["workflow_runs"]
    if not any(run.get("head_sha") == sha and run.get("head_branch") == "main"
               and run.get("event") == "push" and run.get("status") == "completed"
               and run.get("path") == ".github/workflows/check.yml"
               and run.get("conclusion") == "success" for run in runs):
        raise ValueError("No successful Arch Linux checks for this commit")
    body = (release.get("body") or "")[:8192]
    # Display release notes only as plain text. Drop long link targets.
    summary = re.sub(r"\[([^\]\n]+)\]\([^\n)]*\)", r"\1", body)
    summary = re.sub(r"[\x00-\x09\x0b-\x1f\x7f\u202a-\u202e\u2066-\u2069]", "", summary)
    return {"tag": tag, "sha": sha, "notes": summary.replace("**", "").replace("`", "")[:1600]}


def unpack(work, archive, sha, inventory, tag):
    """Validate the entire Git archive and copy only the listed payload bytes."""
    version(tag)
    if not SHA.fullmatch(sha):
        raise ValueError("Invalid SHA")
    expected = validate(json.loads(inventory))
    if expected["release"] != tag[1:]:
        raise ValueError("Manifest version does not match the release")
    plain = work / "checked.tar"
    with gzip.open(archive, "rb") as data, plain.open("xb") as out:
        transfer(data, out, 96 * MIB)
    root = "KUON-" + sha
    source = work / "kuon"
    source.mkdir(mode=0o700)
    seen = set()
    with tarfile.open(plain, mode="r:") as tar:
        if tar.pax_headers.get("comment") != sha:
            raise ValueError("Archive commit mismatch")
        for member in tar:
            name = member.name
            path = PurePosixPath(name)
            if (not path.parts or path.parts[0] != root or str(path) != name
                    or ".." in path.parts or "\\" in name or len(name) > 350
                    or name in seen or len(seen) >= 2048 or member.size > 24 * MIB
                    or member.size < 0 or member.issparse() or member.linkname
                    or member.type not in (tarfile.REGTYPE, tarfile.AREGTYPE, tarfile.DIRTYPE)):
                raise ValueError("Invalid archive entry")
            seen.add(name)
            if member.isdir():
                continue
            relative = path.relative_to(root).as_posix()
            if relative == "installer/payload.json":
                if tar.extractfile(member).read() != inventory:
                    raise ValueError("Manifest not from the verified commit")
            elif relative.startswith("kuon/"):
                item = relative.removeprefix("kuon/")
                if item not in expected["files"]:
                    raise ValueError("Unexpected payload file")
                dest = source / item
                dest.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
                with tar.extractfile(member) as data, dest.open("xb") as out:
                    shutil.copyfileobj(data, out)
    required = {root + "/kuon/" + name for name in expected["files"]}
    required.add(root + "/installer/payload.json")
    if not required.issubset(seen) or build(source) != expected:
        raise ValueError("Missing file or checksum mismatch")
    return source, expected


def download(work, tag, sha):
    version(tag)
    if not SHA.fullmatch(sha):
        raise ValueError("Invalid commit")
    # Fetch the manifest independently, using the immutable commit on both hosts.
    inventory = request(f"https://raw.githubusercontent.com/{REPO}/{sha}/installer/payload.json")
    archive = work / "download.tar.gz"
    with archive.open("xb") as out:
        request(f"https://codeload.github.com/{REPO}/tar.gz/{sha}", out)
    return unpack(work, archive, sha, inventory, tag)
