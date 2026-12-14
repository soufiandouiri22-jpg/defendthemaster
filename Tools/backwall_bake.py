"""Bakes the throne rooms' backwall's own stones flat, one picture for each of its flat stone faces:
Art/Models/Colosseum/backwall_faces/<face>.png.

The backwall's Meshy texture (backwall_base_color.png, 2048) gives the big face behind the Master only about 8 pixels
per stud, and Roblox halves it to 1024 at import, so its stones go soft up close (owner, 2026-12-10). ColosseumBuilder
lays a thin part over each of those faces showing its picture from here: the very stones of the mesh, read from the
full 2048 texture through the mesh's own UVs, each face with a 1024 picture of its own, so sharper with nothing else
changed. The faces are ColosseumBuilder's BACKWALL_FACES (in parts of the piece's size from its middle); Roblox has
the mesh turned half round from the GLB (x and z the other way), as measured on its EditableMesh.

Upload them through Studio (the Studio MCP's upload_image, from a local http.server on Art/Models/Colosseum) and put
their ids in src/shared/Assets.luau as BackwallFaces.

    python3 Tools/backwall_bake.py
"""

import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from scipy.ndimage import distance_transform_edt, map_coordinates

ART = Path(__file__).resolve().parent.parent / "Art" / "Models" / "Colosseum"
GLB = ART / "backwall.glb"
TEXTURE = ART / "backwall_base_color.png"
OUT = ART / "backwall_faces"

# The piece's size in Blue's arena (studs); only its proportions matter here.
SIZE = np.array([72.63, 56.5, 12.72])
LONGEST = 1024
# How far before and behind a face the mesh's surface may lie to count as that face (studs).
AHEAD, BEHIND = 1.0, 2.0

INNER_X, PILLAR_X = 0.3607, 0.4819
BOTTOM, TOP, MIDDLE_TOP = -0.4991, 0.4513, 0.3575
MIDDLE_Z, PILLAR_Z, BACK_Z = -0.2224, -0.4008, 0.3851


def faces():
    """ColosseumBuilder's BACKWALL_FACES, named: (name, from, to, facing)."""
    found = [("middle", (-INNER_X, BOTTOM, MIDDLE_Z), (INNER_X, MIDDLE_TOP, MIDDLE_Z), (0, 0, -1))]
    for side, tag in ((-1, "xneg"), (1, "xpos")):
        inner, outer = side * INNER_X, side * PILLAR_X
        found.append(
            (f"pillar_front_{tag}", (min(inner, outer), BOTTOM, PILLAR_Z), (max(inner, outer), TOP, PILLAR_Z), (0, 0, -1))
        )
        found.append((f"pillar_inner_{tag}", (inner, BOTTOM, PILLAR_Z), (inner, TOP, MIDDLE_Z), (-side, 0, 0)))
        found.append((f"pillar_outer_{tag}", (outer, BOTTOM, PILLAR_Z), (outer, TOP, BACK_Z), (side, 0, 0)))
    return found


def load_mesh():
    data = GLB.read_bytes()
    length = struct.unpack("<I", data[12:16])[0]
    gltf = json.loads(data[20 : 20 + length])
    start = 20 + length + 8

    def accessor(i):
        a = gltf["accessors"][i]
        view = gltf["bufferViews"][a["bufferView"]]
        kind = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[a["componentType"]]
        width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        offset = start + view.get("byteOffset", 0) + a.get("byteOffset", 0)
        values = np.frombuffer(data, kind, a["count"] * width, offset)
        return values.reshape(a["count"], width) if width > 1 else values

    primitive = gltf["meshes"][0]["primitives"][0]
    points = accessor(primitive["attributes"]["POSITION"]).astype(np.float64)
    uvs = accessor(primitive["attributes"]["TEXCOORD_0"]).astype(np.float64)
    triangles = accessor(primitive["indices"]).reshape(-1, 3)
    low, high = points.min(0), points.max(0)
    # Roblox's way round, in studs from the piece's middle.
    studs = (points - (low + high) / 2) / (high - low) * np.array([-1, 1, -1]) * SIZE
    return studs, uvs, triangles


def bake(name, start, end, facing, studs, uvs, triangles, texture):
    start, end, facing = np.array(start) * SIZE, np.array(end) * SIZE, np.array(facing, dtype=np.float64)
    middle = (start + end) / 2
    up = np.array([0.0, 1.0, 0.0])
    right = np.cross(up, facing)  # the picture's right, seen from before the face
    span = end - start
    width = abs(span[0]) if facing[2] != 0 else abs(span[2])
    height = abs(span[1])
    scale = LONGEST / max(width, height)
    w, h = max(1, round(width * scale)), max(1, round(height * scale))

    # Each pixel's spot on the texture, from the mesh's surface nearest before the face.
    depth = np.full((h, w), -np.inf)
    spot = np.zeros((h, w, 2))
    corners = studs[triangles] - middle
    across = np.einsum("tcj,j->tc", corners, right)
    along = np.einsum("tcj,j->tc", corners, up)
    ahead = np.einsum("tcj,j->tc", corners, facing)
    normals = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    toward = np.einsum("tj,j->t", normals, facing)
    for t in np.nonzero(toward > 0)[0]:
        if ahead[t].max() < -BEHIND or ahead[t].min() > AHEAD:
            continue
        # Pixel coordinates of its corners (x right, y down).
        px = (across[t] / width + 0.5) * w - 0.5
        py = (0.5 - along[t] / height) * h - 0.5
        x0, x1 = max(0, int(np.floor(px.min()))), min(w - 1, int(np.ceil(px.max())))
        y0, y1 = max(0, int(np.floor(py.min()))), min(h - 1, int(np.ceil(py.max())))
        if x0 > x1 or y0 > y1:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        (ax, bx, cx), (ay, by, cy) = px, py
        area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
        if abs(area) < 1e-12:
            continue
        l1 = ((bx - gx) * (cy - gy) - (cx - gx) * (by - gy)) / area
        l2 = ((cx - gx) * (ay - gy) - (ax - gx) * (cy - gy)) / area
        l3 = 1 - l1 - l2
        inside = (l1 >= -1e-6) & (l2 >= -1e-6) & (l3 >= -1e-6)
        if not inside.any():
            continue
        d = l1 * ahead[t][0] + l2 * ahead[t][1] + l3 * ahead[t][2]
        keep = inside & (d > depth[y0 : y1 + 1, x0 : x1 + 1]) & (d <= AHEAD) & (d >= -BEHIND)
        if not keep.any():
            continue
        uv = uvs[triangles[t]]
        u = l1 * uv[0, 0] + l2 * uv[1, 0] + l3 * uv[2, 0]
        v = l1 * uv[0, 1] + l2 * uv[1, 1] + l3 * uv[2, 1]
        region = depth[y0 : y1 + 1, x0 : x1 + 1]
        region[keep] = d[keep]
        spot[y0 : y1 + 1, x0 : x1 + 1, 0][keep] = u[keep]
        spot[y0 : y1 + 1, x0 : x1 + 1, 1][keep] = v[keep]

    # Pixels no triangle covered (seams) take their nearest neighbour's spot.
    empty = ~np.isfinite(depth)
    if empty.any():
        _, (iy, ix) = distance_transform_edt(empty, return_indices=True)
        spot = spot[iy, ix]

    size = texture.shape[0]
    rows, cols = spot[..., 1] * size - 0.5, spot[..., 0] * size - 0.5
    channels = [map_coordinates(texture[..., c], [rows, cols], order=3, mode="nearest") for c in range(3)]
    picture = Image.fromarray(np.clip(np.stack(channels, -1), 0, 255).astype(np.uint8))
    # Enlarged from the texture's own pixels: a light sharpening keeps the grooves crisp.
    picture = picture.filter(ImageFilter.UnsharpMask(radius=1.6, percent=60, threshold=2))
    OUT.mkdir(exist_ok=True)
    picture.save(OUT / f"{name}.png")
    print(f"{name}: {w}x{h} px, {scale:.1f} px/stud, {empty.mean() * 100:.1f}% filled from neighbours")


def main():
    studs, uvs, triangles = load_mesh()
    texture = np.asarray(Image.open(TEXTURE).convert("RGB"), dtype=np.float64)
    for name, start, end, facing in faces():
        bake(name, start, end, facing, studs, uvs, triangles, texture)


if __name__ == "__main__":
    main()
