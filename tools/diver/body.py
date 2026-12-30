"""The human body inside the diver's suit, put into a pose. See build.py.

It is the base mesh of MakeHuman with its skeleton and shapes, all CC0, fetched once into a cache.
None of MakeHuman's code is used. The body faces +Z with its left hand at +X, in meters.
A pose gives the direction of each limb: "arm_l": (upper, lower), "leg_l": (thigh, shin), "hand_l", "foot_l",
"turn_l" (degrees of forearm roll), "curl_l" (fingers, 0 open to 1 fist), and "bend" and "head" as
(forward, turn, side) in degrees.
"""
import functools
import json
import re
import urllib.request
from pathlib import Path

import numpy as np

CACHE = Path.home() / ".cache/skyrise-tools/makehuman"
SITE = "https://raw.githubusercontent.com/makehumancommunity/makehuman/master/makehuman/data/"
WHERE = {"base.obj": "3dobjs/base.obj", "default.mhskel": "rigs/default.mhskel", "default_weights.mhw": "rigs/default_weights.mhw",
         }

def _file(name):
    path = CACHE / name
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(urllib.request.urlopen(SITE + WHERE.get(name, ("targets/" if "/" in name else "targets/macrodetails/") + name), timeout=60).read())
    return path.read_text()


def _read_base():
    points, faces, group = [], {}, ""
    for line in _file("base.obj").splitlines():
        if line.startswith("v "):
            points.append([float(c) for c in line.split()[1:4]])
        elif line.startswith("g "):
            group = line[2:].strip()
        elif line.startswith("f "):
            faces.setdefault(group, []).append([int(c.split("/")[0]) - 1 for c in line.split()[1:5]])
    return np.array(points), faces


@functools.cache
def _target(name):
    rows = [line.split() for line in _file(name + ".target").splitlines() if line.strip() and not line.startswith("#")]
    return np.array([int(r[0]) for r in rows], int), np.array([[float(c) for c in r[1:4]] for r in rows], float).reshape(-1, 3)


BASE, GROUPS = _read_base()
_SKELETON = json.loads(_file("default.mhskel"))
_WEIGHTS = json.loads(_file("default_weights.mhw"))["weights"]


def turn(forward=0.0, around=0.0, side=0.0):
    """Leans forward (about X), turns to the figure's left (about Y) and leans to its right (about Z)."""
    a, b, c = np.radians([forward, around, side])
    x = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    y = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
    z = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return y @ x @ z


def _onto(a, b):
    """The shortest turn that takes direction a to b."""
    a, b = a / np.linalg.norm(a), np.asarray(b, float) / np.linalg.norm(b)
    v, c = np.cross(a, b), a @ b
    if c < -0.9999:
        side = np.cross(a, [1, 0, 0] if abs(a[0]) < 0.9 else [0, 1, 0])
        side /= np.linalg.norm(side)
        return 2 * np.outer(side, side) - np.eye(3)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


def _about(line, degrees):
    line = line / np.linalg.norm(line)
    a = np.radians(degrees)
    k = np.array([[0, -line[2], line[1]], [line[2], 0, -line[0]], [-line[1], line[0], 0]])
    return np.eye(3) + np.sin(a) * k + (1 - np.cos(a)) * k @ k


def _toward(along, aim, degrees):
    """Turns a direction part of the way to another."""
    a, b = along / np.linalg.norm(along), aim / np.linalg.norm(aim)
    share = min(1.0, np.radians(degrees) / max(np.arccos(np.clip(a @ b, -1, 1)), 1e-6))
    return _onto(a, a * (1 - share) + b * share)


class Body:
    """One adult. `muscle` and `weight` run from 0 to 1."""

    def __init__(self, sex="male", muscle=0.5, weight=0.0, height=1.8):
        points = BASE.copy()

        def add(name, amount):
            if amount > 0.01:
                which, move = _target(name)
                points[which] += move * amount

        add(f"caucasian-{sex}-young", 1.0)
        for muscles, m in (("average", 1 - muscle), ("max", muscle)):
            for name, w in (("average", 1 - weight), ("max", weight)):
                add(f"universal-{sex}-young-{muscles}muscle-{name}weight", m * w)
        skin = np.unique(np.concatenate([np.ravel(f) for f in GROUPS["body"]]))
        low, high = points[skin, 1].min(), points[skin, 1].max()
        self.rest = (points - [0, low, 0]) * (height / (high - low))
        self.height = height
        self.joints = {name: self.rest[ids].mean(0) for name, ids in _SKELETON["joints"].items()}
        self.bones = _SKELETON["bones"]
        self.order = []
        left = dict(self.bones)
        while left:
            for name in [n for n, b in left.items() if b["parent"] not in left]:
                self.order.append(name)
                del left[name]

    def head(self, bone):
        return self.joints[self.bones[bone]["head"]]

    def tail(self, bone):
        return self.joints[self.bones[bone]["tail"]]

    def pose(self, how):
        """The posed points of the whole base mesh, and where each joint went."""
        aims, extra = {}, {}
        for side, mark in (("l", ".L"), ("r", ".R")):
            if f"arm_{side}" in how:
                upper, lower = how[f"arm_{side}"]
                aims["upperarm01" + mark] = ("upperarm01" + mark, "lowerarm01" + mark, upper)
                aims["lowerarm01" + mark] = ("lowerarm01" + mark, "wrist" + mark, lower)
                # The shoulder goes along with a raised arm.
                up = max(0.0, np.asarray(upper, float)[1] / np.linalg.norm(upper) + 0.2)
                extra["clavicle" + mark] = turn(0, 0, (24 if side == "l" else -24) * up)
            if f"leg_{side}" in how:
                upper, lower = how[f"leg_{side}"]
                aims["upperleg01" + mark] = ("upperleg01" + mark, "lowerleg01" + mark, upper)
                aims["lowerleg01" + mark] = ("lowerleg01" + mark, "foot" + mark, lower)
            if f"hand_{side}" in how:
                aims["wrist" + mark] = ("wrist" + mark, "finger3-1" + mark, how[f"hand_{side}"])
            if f"foot_{side}" in how:
                aims["foot" + mark] = ("foot" + mark, "toe2-1" + mark, how[f"foot_{side}"])
        back = np.array(how.get("bend", (0, 0, 0)), float)
        for bone in ("spine05", "spine04", "spine03", "spine02", "spine01"):
            extra[bone] = turn(*back / 5)
        neck = np.array(how.get("head", (0, 0, 0)), float)
        for bone, share in (("neck01", 0.2), ("neck02", 0.2), ("neck03", 0.2), ("head", 0.4)):
            extra[bone] = turn(*neck * share)
        if "mouth" in how:
            extra["jaw"] = turn(how["mouth"] * 26) @ extra.get("jaw", np.eye(3))
        turns, places = {}, {}
        for bone in self.order:
            parent = self.bones[bone]["parent"]
            if parent is None:
                turns[bone], places[bone] = turn(*how.get("tilt", (0, 0, 0))), self.head(bone).copy()
                continue
            r = turns[parent]
            places[bone] = places[parent] + r @ (self.head(bone) - self.head(parent))
            if bone in extra:
                r = r @ extra[bone]
            if bone in aims:
                a, b, way = aims[bone]
                r = _onto(r @ (self.head(b) - self.head(a)), way) @ r
            if bone[:-2] in ("lowerarm02", "wrist") and how.get(f"turn_{bone[-1].lower()}"):
                end = self.head(f"finger3-1{bone[-2:]}" if bone.startswith("wrist") else f"wrist{bone[-2:]}")
                r = _about(r @ (end - self.head(bone)), how[f"turn_{bone[-1].lower()}"] / 2) @ r
            if bone.startswith("finger"):
                side = "l" if bone.endswith(".L") else "r"
                curl = how.get(f"curl_{side}", 0.25)
                digit, part = int(bone[6]), int(bone[8])
                if curl < 0.8: # No hand holds its fingers all alike.
                    curl *= 0.7 + 0.12 * digit
                if digit > 1:
                    # About the line across the knuckles.
                    line = r @ (self.head(f"finger5-1{bone[-2:]}") - self.head(f"finger2-1{bone[-2:]}"))
                    r = _about(line, curl * (70 if part == 1 else 85) * (1 if side == "l" else -1)) @ r
                else:
                    across = r @ (self.head(f"finger2-1{bone[-2:]}") - self.head(bone))
                    if part > 1:
                        r = _toward(r @ (self.tail(bone) - self.head(bone)), across, curl * 45) @ r
            turns[bone] = r
        total, moved = np.zeros(len(self.rest)), np.zeros_like(self.rest)
        for bone, rows in _WEIGHTS.items():
            ids = np.array([int(r[0]) for r in rows])
            if len(ids) == 0:
                continue
            w = np.array([r[1] for r in rows], float)
            moved[ids] += w[:, None] * ((self.rest[ids] - self.head(bone)) @ turns[bone].T + places[bone])
            total[ids] += w
        ok = total > 1e-6
        moved[ok] /= total[ok, None]
        moved[~ok] = self.rest[~ok]
        self.at, self.turned = places, turns
        return moved


def triangles(*groups):
    quads = np.array([q for g in groups for q in GROUPS[g] if len(q) == 4])
    return np.concatenate([quads[:, [0, 1, 2]], quads[:, [0, 2, 3]]])
