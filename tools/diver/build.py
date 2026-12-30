"""Builds diver/diver.glb: the rebreather diver with skeleton, in swimming trim.

    python tools/diver/build.py [--look DIR] [--suit]     --look also saves pictures, --suit makes the suit's folds anew

Needs numpy, scipy, scikit-image, numba, pillow and fast-simplification. Takes a few minutes of heavy processor work, so on a laptop that
runs hot, start it through whatever limits such jobs there.

The model faces -Z with its belly down, and its eyes are at EYES, where the first-person camera is. Every joint's rest
is unturned, so a pose is a turn about the diver's own axes, away from trim. Vertex data the shader reads:
UV and UV2.x hold the rest position / 4 + 0.5, UV2.y the wear, COLOR the tint with the shade in its alpha.
"""
import json
import pickle
import struct
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from gear import *

ROOT = Path(__file__).resolve().parents[2]
CACHE = Path.home() / ".cache/cave-dive-tools"
EYES = np.array([0, .05, -.50])
PARENTS = {name: parent for name, (parent, _) in JOINTS.items()}
for s in "lr":
    PARENTS |= {f"fin_{s}": f"foot_{s}", f"tip_{s}": f"fin_{s}"}


def game(v):
    return np.stack([-v[..., 0], -v[..., 2], -v[..., 1]], -1)


def quaternion(m):
    from scipy.spatial.transform import Rotation
    return Rotation.from_matrix(m).as_quat()


class Glb:
    def __init__(self):
        self.data, self.views, self.accessors = bytearray(), [], []

    def put(self, array, kind, normalized=False, target=None, bounds=False):
        while len(self.data) % 4:
            self.data.append(0)
        self.views.append({"buffer": 0, "byteOffset": len(self.data), "byteLength": array.nbytes} | ({"target": target} if target else {}))
        self.data += array.tobytes()
        code = {"float32": 5126, "uint32": 5125, "uint16": 5123, "uint8": 5121}[array.dtype.name]
        a = {"bufferView": len(self.views) - 1, "componentType": code, "count": len(array), "type": kind}
        if normalized:
            a["normalized"] = True
        if bounds:
            a |= {"min": array.min(0).tolist(), "max": array.max(0).tolist()}
        self.accessors.append(a)
        return len(self.accessors) - 1


def export(kit, marks, path):
    names = list(kit.names)
    at = {n: kit.f.at[n] for n in names}
    move = EYES - game(np.mean([e.mean(0) for e in kit.f.eyes], 0))
    place = lambda v: game(np.asarray(v, float)) + move
    nodes = [{"name": n, "translation": (place(at[n]) - (place(at[PARENTS[n]]) if PARENTS[n] else 0)).tolist(), "children": [names.index(m) for m in names if PARENTS[m] == n]} for n in names]
    # Joints that carry no skin: where the lights shine from and where the eyes look.
    _, head = head_axes(kit.f)
    marks = dict(marks, eyes=(np.mean([e.mean(0) for e in kit.f.eyes], 0), head[2], head[1]))
    for name, parent in (("light", "hand_l"), ("backup_l", "head"), ("backup_r", "head"), ("eyes", "head")):
        where, way, up = marks[name]
        z = -unit(game(np.asarray(way, float)))
        x = unit(np.cross(game(np.asarray(up, float)), z))
        nodes.append({"name": name, "translation": (place(where) - place(at[parent])).tolist(), "rotation": quaternion(np.stack([x, np.cross(z, x), z], 1)).tolist()})
        nodes[names.index(parent)]["children"].append(len(nodes) - 1)
    for n in nodes:
        if not n.get("children"):
            n.pop("children", None)
    joints = list(range(len(nodes)))
    origin = {i: place(at[n]) for i, n in enumerate(names)}
    glb = Glb()
    inverse = np.tile(np.eye(4, dtype=np.float32), (len(nodes), 1, 1))
    for i in range(len(names)):
        inverse[i, 3, :3] = -origin[i]
    for i in range(len(names), len(nodes)):
        from scipy.spatial.transform import Rotation
        parent = next(k for k in range(len(names)) if i in nodes[k].get("children", []))
        m = np.eye(4)
        m[:3, :3] = Rotation.from_quat(nodes[i]["rotation"]).as_matrix()
        m[:3, 3] = origin[parent] + nodes[i]["translation"]
        inverse[i] = np.linalg.inv(m).T
    binds = glb.put(inverse.reshape(-1, 16), "MAT4")
    finishes, meshes = sorted({p["finish"] for p in kit.parts}), []
    for group in ("body", "head"):
        surfaces = []
        for finish in finishes:
            some = [p for p in kit.parts if p["finish"] == finish and p["group"] == group]
            if not some:
                continue
            base = np.cumsum([0] + [len(p["points"]) for p in some])
            join_ = lambda key: np.concatenate([p[key] for p in some])
            points, n = place(join_("points")), game(join_("normals"))
            faces = np.concatenate([p["faces"] + b for p, b in zip(some, base)])
            w = join_("weights")
            top = np.argsort(-w, 1)[:, :4]
            v = np.take_along_axis(w, top, 1)
            v = np.round(v / v.sum(1, keepdims=True) * 255)
            v[:, 0] += 255 - v.sum(1)
            top = np.where(v > 0, top, 0)
            rest = np.round((points / 4 + .5) * 65535).astype(np.uint16)
            wear = np.round(join_("wear") * 65535).astype(np.uint16)
            color = np.column_stack([np.clip(join_("color"), 0, 1) ** (1 / 2.2), join_("shade")])
            attributes = {
                "POSITION": glb.put(points.astype(np.float32), "VEC3", target=34962, bounds=True),
                "NORMAL": glb.put(unit(n).astype(np.float32), "VEC3", target=34962),
                "TEXCOORD_0": glb.put(rest[:, :2].copy(), "VEC2", True, 34962),
                "TEXCOORD_1": glb.put(np.column_stack([rest[:, 2], wear]), "VEC2", True, 34962),
                "COLOR_0": glb.put(np.round(np.clip(color, 0, 1) * 255).astype(np.uint8), "VEC4", True, 34962),
                "JOINTS_0": glb.put(top.astype(np.uint8), "VEC4", target=34962),
                "WEIGHTS_0": glb.put(v.astype(np.uint8), "VEC4", True, 34962)}
            surfaces.append({"attributes": attributes, "indices": glb.put(faces.astype(np.uint32).ravel(), "SCALAR", target=34963), "material": finishes.index(finish)})
        meshes.append({"name": group, "primitives": surfaces})
    # The handset's screen, with ordinary texture coordinates.
    corners, face = marks["screen"]
    k = np.zeros((4, 4), np.uint8)
    k[:, 0] = names.index("forearm_r")
    meshes.append({"name": "screen", "primitives": [{"attributes": {
        "POSITION": glb.put(place(corners).astype(np.float32), "VEC3", target=34962, bounds=True),
        "NORMAL": glb.put(np.tile(game(face), (4, 1)).astype(np.float32), "VEC3", target=34962),
        "TEXCOORD_0": glb.put(np.array([[0, 1], [1, 1], [1, 0], [0, 0]], np.float32), "VEC2", target=34962),
        "JOINTS_0": glb.put(k, "VEC4", target=34962),
        "WEIGHTS_0": glb.put(np.tile(np.array([255, 0, 0, 0], np.uint8), (4, 1)), "VEC4", True, 34962)},
        "indices": glb.put(np.array([0, 1, 2, 0, 2, 3], np.uint32), "SCALAR", target=34963), "material": len(finishes)}]})
    first = len(nodes)
    nodes += [{"name": m["name"] + "_mesh", "mesh": i, "skin": 0} for i, m in enumerate(meshes)]
    text = {"asset": {"version": "2.0", "generator": "tools/diver/build.py"}, "scene": 0, "scenes": [{"nodes": [0] + list(range(first, len(nodes)))}],
            "nodes": nodes, "meshes": meshes, "materials": [{"name": f} for f in finishes + ["screen"]],
            "skins": [{"joints": joints, "inverseBindMatrices": binds, "skeleton": 0}],
            "bufferViews": glb.views, "accessors": glb.accessors, "buffers": [{"byteLength": len(glb.data)}]}
    head_ = json.dumps(text, separators=(",", ":")).encode()
    head_ += b" " * (-len(head_) % 4)
    body = bytes(glb.data) + b"\0" * (-len(glb.data) % 4)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 20 + len(head_) + 8 + len(body)) + struct.pack("<II", len(head_), 0x4E4F534A) + head_ + struct.pack("<II", len(body), 0x004E4942) + body)
    return sum(len(p["faces"]) for p in kit.parts)


def detail(path, size=512):
    """Tiling textures that all finishes share: grain, blotches, weave and scratches in red, green, blue and alpha."""
    from PIL import Image, ImageDraw
    dice = np.random.default_rng(1)
    far = np.hypot(*np.meshgrid(np.fft.fftfreq(size) * size, np.fft.fftfreq(size) * size))

    def noise(low, high, slope):
        band = np.where((far >= low) & (far <= high), np.maximum(far, 1) ** -slope, 0)
        v = np.fft.ifft2(np.fft.fft2(dice.normal(size=(size, size))) * band).real
        return np.clip(v / v.std() * .2 + .5, 0, 1)
    t = np.arange(size) / size * 2 * np.pi * 48
    x, y = np.meshgrid(t, t)
    over = (np.floor(x / np.pi) + np.floor(y / np.pi)) % 2 > 0
    weave = np.where(over, np.abs(np.sin(x)) * (.6 + .4 * np.abs(np.sin(y))), np.abs(np.sin(y)) * (.6 + .4 * np.abs(np.sin(x))))
    marks = Image.new("L", (size, size), 0)
    pen = ImageDraw.Draw(marks)
    for _ in range(130):
        a, turn, long = dice.uniform(0, size, 2), dice.uniform(0, np.pi), dice.exponential(60)
        b = a + long * np.array([np.cos(turn), np.sin(turn)])
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                pen.line([a[0] + ox, a[1] + oy, b[0] + ox, b[1] + oy], fill=int(dice.uniform(60, 255)), width=int(dice.integers(1, 3)))
    scratches = np.maximum(np.asarray(marks) / 255 * noise(4, 40, 1) * 1.6, noise(2, 60, 1.3) * .55)
    out = np.stack([noise(24, 160, .6), noise(1, 60, 1.5), weave, np.clip(scratches, 0, 1)], -1)
    Image.fromarray((out * 255).astype(np.uint8), "RGBA").save(path)


def main():
    (ROOT / "diver").mkdir(exist_ok=True)
    detail(ROOT / "diver/detail.png")
    if "--detail" in sys.argv:
        return
    saved = CACHE / "diver_suit.pkl"
    if saved.exists() and "--suit" not in sys.argv:
        figure, suit, field = pickle.loads(saved.read_bytes())
    else:
        figure = Figure()
        suit, field = drysuit(figure)
        CACHE.mkdir(parents=True, exist_ok=True)
        saved.write_bytes(pickle.dumps((figure, suit, field)))
    kit, marks = dress(figure, suit, field)
    tris = np.concatenate([p["points"][p["faces"]] for p in kit.parts if p["finish"] != "glass"])
    for p in kit.parts:
        p["shade"] = shade(p["points"], p["normals"], tris) ** 1.2
    count = export(kit, marks, ROOT / "diver/diver.glb")
    print(f"{count} triangles, {(ROOT / 'diver/diver.glb').stat().st_size / 1e6:.1f} MB")
    if "--look" in sys.argv:
        from preview import draw
        out = Path(sys.argv[sys.argv.index("--look") + 1])
        parts = [(p["points"], p["faces"], p["normals"], np.sqrt(p["color"]) * .6 * p["shade"][:, None]) for p in kit.parts]
        draw(parts, (3, 1.2, -.3), (0, 1.0, -.05), (0, 0, -1), out / "side.png", (1400, 800), 1.25)
        draw(parts, (1.6, 3.4, .9), (0, 1.45, .0), (0, 0, -1), out / "front.png", (1200, 900), .85)


if __name__ == "__main__":
    main()
