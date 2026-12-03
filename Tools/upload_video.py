#!/usr/bin/env python3
"""Uploads one video (a hero's attack preview) to Roblox and prints its asset id, for src/shared/Assets.luau.

    python3 Tools/upload_video.py <file.mp4> "<display name>" [<robux>]

Uses the Open Cloud API key in the macOS Keychain as Tools/hero_sounds.py does; the key is never printed or written
anywhere. Roblox takes videos of at most 1920x1080 and 5 minutes, and takes their price (2000 Robux each) from the
creator's balance, but only up to <robux>: without it the upload fails before anything is paid.
"""

import json
import sys
import time
import uuid
from pathlib import Path

from hero_sounds import CREATOR_USER_ID, api_key, request

TYPES = {".mp4": "video/mp4", ".mov": "video/mov"}


def upload(path, name, robux=0):
    key = api_key()
    meta = {
        "assetType": "Video",
        "displayName": name,
        "description": "Defend The Master",
        "creationContext": {"creator": {"userId": CREATOR_USER_ID}, "expectedPrice": robux},
    }
    boundary = uuid.uuid4().hex
    body = (
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"request\"\r\n\r\n{json.dumps(meta)}\r\n"
        f"--{boundary}\r\nContent-Disposition: form-data; name=\"fileContent\"; filename=\"{path.name}\"\r\n"
        f"Content-Type: {TYPES[path.suffix.lower()]}\r\n\r\n"
    ).encode() + path.read_bytes() + f"\r\n--{boundary}--\r\n".encode()
    operation = request(
        "https://apis.roblox.com/assets/v1/assets", key, body, f"multipart/form-data; boundary={boundary}"
    )
    # A video of a few minutes takes Roblox well over six minutes to take in.
    for _ in range(600):
        status = request(f"https://apis.roblox.com/assets/v1/{operation['path']}", key)
        if status.get("done"):
            break
        time.sleep(2)
    else:
        sys.exit(f"The upload did not finish: {operation['path']}")
    if "response" not in status:
        sys.exit(f"The upload failed: {json.dumps(status)[:500]}")
    moderation = status["response"].get("moderationResult", {}).get("moderationState", "?")
    asset = f"rbxassetid://{status['response']['assetId']}"
    print(f"{asset} ({moderation})")
    return asset


if __name__ == "__main__":
    if len(sys.argv) not in (3, 4) or Path(sys.argv[1]).suffix.lower() not in TYPES:
        sys.exit(__doc__)
    upload(Path(sys.argv[1]), sys.argv[2], int(sys.argv[3]) if len(sys.argv) == 4 else 0)
