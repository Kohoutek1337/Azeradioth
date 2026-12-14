#!/usr/bin/env python3
"""Upload a ZIP to CurseForge (WoW) via the official upload API.

Environment:
  CF_API_TOKEN       CurseForge API token (https://authors.curseforge.com/account/api-tokens)
  CF_PROJECT_ID      numeric project id (shown on the project page)
  CF_GAME_VERSIONS   comma separated game version ids, e.g. "12345"
                     (run with --list-versions to see them)
Usage:
  curseforge_upload.py <zip> <version> <release|beta|alpha> <notes.md>
  curseforge_upload.py --list-versions [filter]
"""
import json
import os
import sys
import urllib.error
import urllib.request
import uuid

API = "https://wow.curseforge.com/api"


def token():
    t = os.environ.get("CF_API_TOKEN")
    if not t:
        sys.exit("CF_API_TOKEN is not set")
    return t


def list_versions(flt):
    req = urllib.request.Request(f"{API}/game/versions", headers={"X-Api-Token": token()})
    with urllib.request.urlopen(req) as r:
        versions = json.load(r)
    for v in versions:
        if not flt or flt.lower() in v["name"].lower():
            print(f'{v["id"]:>8}  {v["name"]}  (type {v["gameVersionTypeID"]})')


def upload(zip_path, version, release_type, notes_path):
    project = os.environ.get("CF_PROJECT_ID")
    game_versions = [int(x) for x in os.environ.get("CF_GAME_VERSIONS", "").replace(" ", "").split(",") if x]
    if not project or not game_versions:
        sys.exit("CF_PROJECT_ID and CF_GAME_VERSIONS must be set (see README, 'CurseForge setup')")
    metadata = {
        "changelog": open(notes_path, encoding="utf-8").read(),
        "changelogType": "markdown",
        "displayName": f"CozyTunes {version}",
        "gameVersions": game_versions,
        "releaseType": release_type,
    }
    boundary = uuid.uuid4().hex
    with open(zip_path, "rb") as f:
        data = f.read()
    body = (
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"metadata\"\r\n\r\n"
        f"{json.dumps(metadata)}\r\n"
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"file\"; filename=\"{os.path.basename(zip_path)}\"\r\n"
        f"Content-Type: application/zip\r\n\r\n"
    ).encode() + data + f"\r\n--{boundary}--\r\n".encode()
    req = urllib.request.Request(
        f"{API}/projects/{project}/upload-file", data=body, method="POST",
        headers={"X-Api-Token": token(), "Content-Type": f"multipart/form-data; boundary={boundary}"})
    try:
        with urllib.request.urlopen(req) as r:
            print("CurseForge upload OK:", r.read().decode())
    except urllib.error.HTTPError as e:
        sys.exit(f"CurseForge upload failed: {e.code} {e.read().decode()}")


if __name__ == "__main__":
    if len(sys.argv) >= 2 and sys.argv[1] == "--list-versions":
        list_versions(sys.argv[2] if len(sys.argv) > 2 else "")
    elif len(sys.argv) == 5:
        upload(*sys.argv[1:])
    else:
        sys.exit(__doc__)
