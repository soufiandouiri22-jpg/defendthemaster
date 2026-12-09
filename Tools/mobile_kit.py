#!/usr/bin/env python3
"""Makes the arena's pieces lighter for phones (client MobileGraphics): each Meshy piece in Art/Models/Colosseum is
simplified with gltfpack (meshoptimizer, run through npx) to a share of its triangles into
Art/Models/Colosseum/Mobile, uploaded to Roblox as a Model, and its asset id kept in
Art/Models/Colosseum/Mobile/assets.json. Insert those in Studio into ReplicatedStorage.MobileKit as MeshParts named after
the piece, each with the attribute "Heavy" set to the MeshId of ServerStorage.ColosseumKit's piece.

    python3 Tools/mobile_kit.py                   every piece at its share (SHARES, else HALF)
    python3 Tools/mobile_kit.py shrub cypress     only these

Meshy cuts its textures into many small islands, so gltfpack only simplifies across their seams in its permissive mode
(-sp), which keeps a seam where the texture differs on either side; the aggressive one (-sa) smears the texture over
them. The texture stays as it is. The upload uses the Open Cloud API key in the macOS Keychain as Tools/hero_sounds.py does.
"""

import json
import re
import subprocess
import sys
from pathlib import Path

from upload_model import upload

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "Art/Models/Colosseum"
OUT = SOURCE / "Mobile"
ASSETS = OUT / "assets.json"
HALF = 0.5
# Pieces only ever seen far off, on the stands' top, go lighter still (owner, 2026-12-08).
SHARES = {"arcade_upper": 0.25, "canopy": 0.25, "column_brazier": 0.25}
# The Masters' warden statue is no ColosseumKit piece.
SKIP = {"statue_two_eyes"}


def simplify(name):
    share = SHARES.get(name, HALF)
    result = subprocess.run(
        ["npx", "-y", "gltfpack", "-i", str(SOURCE / f"{name}.glb"), "-o", str(OUT / f"{name}.glb"),
         "-si", str(share), "-sp", "-noq", "-kn", "-km", "-v"],
        capture_output=True, text=True, check=True,
    )
    counts = re.findall(r"^(?:input|output): 1 mesh primitives \((\d+) triangles", result.stdout, re.M)
    return share, counts


def main():
    OUT.mkdir(exist_ok=True)
    assets = json.loads(ASSETS.read_text()) if ASSETS.exists() else {}
    names = sys.argv[1:] or sorted(p.stem for p in SOURCE.glob("*.glb") if p.stem not in SKIP)
    for name in names:
        share, counts = simplify(name)
        asset = upload(OUT / f"{name}.glb", f"{name} mobile")
        assets[name] = {"asset": asset, "share": share, "triangles": [int(c) for c in counts]}
        ASSETS.write_text(json.dumps(assets, indent=2, sort_keys=True) + "\n")
        print(f"{name}: {' -> '.join(counts)} triangles at {share}, asset {asset}", flush=True)


if __name__ == "__main__":
    main()
