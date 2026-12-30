"""The diver's drysuit, hood, dry gloves and boots, fitted to the body in swimming trim."""
import json

import numpy as np
from scipy import sparse

import body as human
from geometry import *

# Joints the game turns. Everything of MakeHuman's between two of them goes along with the upper one.
JOINTS = {
    "hips": (None, "root"), "waist": ("hips", "spine04"), "chest": ("waist", "spine02"), "neck": ("chest", "neck01"), "head": ("neck", "head"),
}
for side, mark in (("l", ".L"), ("r", ".R")):
    JOINTS |= {
        f"shoulder_{side}": ("chest", "clavicle" + mark), f"arm_{side}": (f"shoulder_{side}", "upperarm01" + mark),
        f"forearm_{side}": (f"arm_{side}", "lowerarm01" + mark), f"hand_{side}": (f"forearm_{side}", "wrist" + mark),
        f"thigh_{side}": ("hips", "upperleg01" + mark), f"shin_{side}": (f"thigh_{side}", "lowerleg01" + mark), f"foot_{side}": (f"shin_{side}", "foot" + mark),
    }

# Swimming trim: thighs in line with the back, knees at about 90 degrees, fins flat and level above them.
TRIM = {"head": (-52, 0, 0), "curl_l": 0.62, "curl_r": 0.38, "turn_l": 0, "turn_r": 0}
for side, s in (("l", 1), ("r", -1)):
    TRIM |= {f"leg_{side}": ((.13 * s, -1, .08), (.02 * s, -.18, -1)), f"foot_{side}": (.10 * s, -1, -.06),
             f"arm_{side}": ((.42 * s, .45, .8), (-.3 * s, 1, .12)), f"hand_{side}": (-.18 * s, 1, .04)}


def _owner(bone, bones):
    """The joint of the game that a bone of MakeHuman goes with."""
    ours = {source: name for name, (_, source) in JOINTS.items()}
    while bone not in ours:
        bone = bones[bone]["parent"]
        if bone is None:
            return "hips"
    return ours[bone]


class Figure:
    def __init__(self):
        self.body = human.Body(muscle=0.45, weight=0.12, height=1.8)
        self.standing = self.body.rest.copy()
        self.points = self.body.pose(TRIM)
        self.at = {name: self.body.at[source].copy() for name, (_, source) in JOINTS.items()}
        self.names = list(JOINTS)
        w = np.zeros((len(self.points), len(self.names)))
        self.part = np.full(len(self.points), "", object)
        top = np.zeros(len(self.points))
        for bone, rows in human._WEIGHTS.items():
            k = self.names.index(_owner(bone, self.body.bones))
            for i, v in rows:
                w[int(i), k] += v
        self.weights = w / np.maximum(w.sum(1, keepdims=True), 1e-9)
        self.quads = np.array([q for q in human.GROUPS["body"] if len(q) == 4])
        self.eyes = [self.points[np.unique(np.ravel(human.GROUPS[f"helper-{s}-eye"]))] for s in "lr"]

    def region(self, *names, grow=0):
        """The faces that mostly follow some joints, and `grow` rows around them."""
        w = self.weights[:, [self.names.index(n) for n in names]].sum(1)
        inside = w[self.quads].mean(1) > 0.5
        for _ in range(grow):
            near = np.zeros(len(self.points), bool)
            near[self.quads[inside]] = True
            inside = near[self.quads].any(1)
        for _ in range(-grow):
            near = np.zeros(len(self.points), bool)
            near[self.quads[~inside]] = True
            inside = ~near[self.quads].any(1)
        return self.quads[inside]

    def piece(self, quads, rounds):
        """Part of the body made finer: points in trim, points standing, weights and faces."""
        faces, used = compact(quads)
        trim, standing, weights = self.points[used], self.standing[used], self.weights[used]
        for _ in range(rounds):
            rounded, plain, faces = subdivision(len(trim), faces)
            trim, standing, weights = rounded @ trim, rounded @ standing, plain @ weights
        return trim, standing, weights, faces


def near(points, at, wide):
    return np.exp(-(np.linalg.norm(points - at, axis=1) / wide) ** 2)


def drysuit(figure, step=0.004):
    """The suit with its folds, and the field of its smooth shape, which straps and the unit lie on."""
    from scipy.spatial import cKDTree
    grid, low = solid(figure.points, split_quads(figure.quads), step)
    axes = [low[k] + np.arange(grid.shape[k]) * step for k in range(3)]
    tight = np.zeros(grid.shape, np.float32)
    for joint, wide in [(f"{j}_{s}", w) for s in "lr" for j, w in (("hand", .06), ("foot", .075))] + [("neck", .10)]:
        at = figure.at[joint]
        g = [np.exp(-((a - c) / wide) ** 2) for a, c in zip(axes, at)]
        tight = np.maximum(tight, (g[0][:, None, None] * g[1][None, :, None] * g[2][None, None, :]).astype(np.float32))
    # Undergarments round off the muscles and fill the hollows.
    wide = gaussian_filter(grid, 0.020 / step) - 0.021
    close = gaussian_filter(grid, 0.006 / step) - 0.005
    field = Field(wide * (1 - tight) + close * tight, low, step)
    home, faces, _, _ = marching_cubes(field.grid[::2, ::2, ::2], 0.0, spacing=(2 * step,) * 3)
    home, faces = home + low, faces.astype(np.int64)
    tree = cKDTree(figure.points[np.unique(figure.quads)])
    rows = np.unique(figure.quads)

    def weights_at(p):
        far, which = tree.query(p, k=6)
        share = 1 / (far + 0.004)
        w = (figure.weights[rows[which]] * share[..., None]).sum(1)
        return w / w.sum(1, keepdims=True)

    weights = weights_at(home)
    ends = [i for i, n in enumerate(figure.names) if n.startswith(("hand", "foot", "head"))]
    faces = faces[weights[:, ends].sum(1)[faces].mean(1) < 0.6]
    faces, used = compact(faces)
    home, weights = home[used], weights[used]
    home = smooth(home, faces, 8, 0.5)
    n = normals(home, faces)
    if ((home - home.mean(0)) * n).sum() < 0:
        faces = faces[:, ::-1]
    around = neighbors(len(home), faces)
    for _ in range(20):
        weights = around @ weights
    weights /= weights.sum(1, keepdims=True)
    axis = np.zeros_like(home)
    ends_of = {"hips": "waist", "waist": "chest", "chest": "neck", "neck": "head", "head": "neck"}
    for s in "lr":
        ends_of |= {f"shoulder_{s}": f"arm_{s}", f"arm_{s}": f"forearm_{s}", f"forearm_{s}": f"hand_{s}", f"hand_{s}": f"forearm_{s}", f"thigh_{s}": f"shin_{s}", f"shin_{s}": f"foot_{s}", f"foot_{s}": f"shin_{s}"}
    for k, name in enumerate(figure.names):
        axis += weights[:, k:k + 1] * unit(figure.at[ends_of[name]] - figure.at[name])
    axis = unit(axis)
    held, loose = np.zeros(len(home)), np.zeros(len(home))
    for s in "lr":
        held = np.maximum(held, np.maximum(near(home, figure.at[f"hand_{s}"], .05), near(home, figure.at[f"foot_{s}"], .06)))
        for joint, wide, much in (("shin", .20, 1.0), ("forearm", .16, 1.0), ("arm", .15, 0.85), ("thigh", .20, 0.8), ("foot", .17, 0.9), ("hand", .13, 0.6)):
            loose = np.maximum(loose, much * near(home, figure.at[f"{joint}_{s}"], wide))
    loose = np.maximum(loose, 0.6 * near(home, figure.at["waist"], .22))
    held = np.maximum(held, near(home, figure.at["neck"], .09))
    free = 1 - held
    high = (0.008 + 0.021 * loose) * free
    deep = -(0.003 + 0.010 * loose) * free
    fold = ripples(home, axis, 0.085, 0.26) * 0.8 + ripples(home, axis, 0.05, 0.14, 5) * 0.4
    x = cloth(home, faces, axis, deep, high, (0.09 + 0.22 * loose) * free, (0.008 + 0.03 * loose) * free, start=fold * (0.007 + 0.013 * loose) * free)
    x = smooth(x, faces, 3, 0.4)
    return (x, faces, normals(x, faces), weights), field


def grown_piece(figure, quads, rounds, by, soften=0):
    trim, _, weights, faces = figure.piece(quads, rounds)
    if soften:
        trim = smooth(trim, faces, soften, 0.5)
    out = normals(trim, faces)
    by = by(trim) if callable(by) else np.full(len(trim), by)
    x = trim + out * by[:, None]
    return x, faces, normals(x, faces), weights


def glove(figure, side):
    return grown_piece(figure, figure.region(f"hand_{side}", grow=2), 1, 0.0032, 2)
