"""Explicit private GitHub Contents API operations. Never clone, check out or run repo files."""

import base64
import hashlib
import json
import os
import re
import subprocess

FILE = "kuon-profile.zip"
MAX_ARCHIVE = 32 * 1024**2 + 128 * 1024
REPO = re.compile(r"[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,37}[a-zA-Z0-9])?/[a-zA-Z0-9_.-]{1,100}")
SHA = re.compile(r"[0-9a-f]{40}")


class Error(Exception):
    """Return only stable error codes. Never forward gh output to the UI or logs."""


def name(value):
    if not isinstance(value, str) or not REPO.fullmatch(value) or value.split("/")[1] in (".", ".."):
        raise Error("repo")
    return value


def api(endpoint, *, raw=False, body=None, optional=False):
    # gh owns authentication. Pass data only through stdin and never invoke a shell.
    media = ".raw" if raw else ".object" if optional else ""
    accept = f"application/vnd.github{media}+json"
    cmd = ["/usr/bin/gh", "api", "--hostname", "github.com", "--method", "PUT" if body else "GET",
           "--header", "Accept: " + accept, "--header", "X-GitHub-Api-Version: 2022-11-28", endpoint]
    if body:
        cmd.extend(["--input", "-"])
    env = {k: v for k, v in os.environ.items() if k not in
           ("GH_DEBUG", "DEBUG", "GH_HOST", "GH_FORCE_TTY", "GH_REPO", "CLICOLOR_FORCE")}
    env.update(GH_PROMPT_DISABLED="1", GH_NO_UPDATE_NOTIFIER="1", GH_PAGER="cat", GIT_TERMINAL_PROMPT="0")
    try:
        result = subprocess.run(cmd, cwd="/", env=env, input=json.dumps(body).encode() if body else b"",
                                capture_output=True, timeout=60 if raw or body else 18)
    except FileNotFoundError as exc:
        raise Error("gh") from exc
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise Error("network") from exc
    if result.returncode:
        if result.returncode == 4 or b"HTTP 401" in result.stderr or b"gh auth login" in result.stderr:
            raise Error("auth")
        if b"HTTP 404" in result.stderr and optional:
            return None
        if b"HTTP 403" in result.stderr or b"HTTP 404" in result.stderr:
            raise Error("denied")
        if body and (b"HTTP 409" in result.stderr or b"HTTP 422" in result.stderr):
            raise Error("conflict")
        raise Error("network")
    if raw:
        return result.stdout
    if len(result.stdout) > 2 * 1024**2:
        raise Error("remoteSize")
    value = json.loads(result.stdout)
    if not isinstance(value, dict):
        raise Error("remote")
    return value


def identify(repo, expected=None):
    repo = name(repo)
    account = api("user")
    info = api("repos/" + repo)
    owner = info.get("owner") or {}
    if (type(info.get("id")) is not int or info["id"] <= 0 or info.get("private") is not True
            or info.get("visibility") != "private" or info.get("fork") is not False
            or info.get("archived") is not False or info.get("disabled") is True
            or info.get("full_name", "").lower() != repo.lower()
            or type(account.get("id")) is not int or account["id"] != owner.get("id")
            or owner.get("type") != "User" or owner.get("login") != account.get("login")
            or (info.get("permissions") or {}).get("push") is not True
            or not isinstance(info.get("default_branch"), str) or not info["default_branch"]):
        raise Error("private")
    if expected is not None and info["id"] != expected:
        raise Error("conflict")
    return dict(repo=name(info["full_name"]), id=info["id"]), info["default_branch"]


def blob_id(raw):
    # Standard Git blob identifier, for interoperability with Contents API 'sha'.
    return hashlib.sha1(b"blob %d\0" % len(raw) + raw, usedforsecurity=False).hexdigest()


def fetch(repo):
    path = "repos/" + name(repo)
    meta = api(path + "/contents/" + FILE, optional=True)
    if meta is None:
        return "", None
    sha, size = meta.get("sha"), meta.get("size")
    if (meta.get("type") != "file" or meta.get("path") != FILE or "target" in meta
            or meta.get("submodule_git_url") or not isinstance(sha, str) or not SHA.fullmatch(sha)):
        raise Error("remote")
    if type(size) is not int or not 0 < size <= MAX_ARCHIVE:
        raise Error("remoteSize")
    if meta.get("encoding") == "base64":
        raw = base64.b64decode(meta["content"].replace("\n", ""), validate=True)
    else:
        # Retrieve the pinned blob, never a download URL from untrusted metadata.
        raw = api(path + "/git/blobs/" + sha, raw=True)
    if len(raw) != size or blob_id(raw) != sha:
        raise Error("conflict")
    return sha, raw


def save(link, branch, previous, raw):
    if len(raw) > MAX_ARCHIVE:
        raise Error("remoteSize")
    # Recheck private visibility, ownership and identity immediately before PUT.
    if identify(link["repo"], link["id"]) != (link, branch):
        raise Error("conflict")
    body = dict(message="Save KUON profile", branch=branch, content=base64.b64encode(raw).decode("ascii"))
    if previous:
        body["sha"] = previous  # atomic compare-and-swap; no SHA can only create
    reply = api("repos/" + link["repo"] + "/contents/" + FILE, body=body)
    if (reply.get("content") or {}).get("sha") != blob_id(raw):
        raise Error("conflict")
