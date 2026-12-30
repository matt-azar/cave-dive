"""The rebreather and everything else the diver wears.

A back-mounted closed-circuit unit with front counterlungs: gas is breathed out to the diver's right, over the
right shoulder, through the scrubber and back over the left shoulder. Oxygen is on the right, diluent on the left.
"""
import numpy as np

import fast_simplification

from clothes import *


class Kit:
    """Gathers parts. A part is points, faces, normals, weights, a finish, a color, wear and the group it shows with."""

    def __init__(self, figure, suit, field):
        self.f, self.field, self.parts = figure, field, []
        from scipy.spatial import cKDTree
        self.tree, self.suit = cKDTree(suit[0]), suit
        self.names = figure.names + ["fin_l", "tip_l", "fin_r", "tip_r"]

    def rigid(self, name):
        k = self.names.index(name)

        def f(p):
            w = np.zeros((len(p), len(self.names)))
            w[:, k] = 1
            return w
        return f

    def with_suit(self, p):
        """Moves as the suit beneath it does."""
        far, which = self.tree.query(p, k=5)
        share = 1 / (far + 0.01)
        w = np.zeros((len(p), len(self.names)))
        w[:, :len(self.f.names)] = (self.suit[3][which] * share[..., None]).sum(1)
        return w / w.sum(1, keepdims=True)

    def between(self, *stops):
        """Goes from one joint to the next along a line: (0, "chest"), (1, "head")."""
        def f(p, t):
            w = np.zeros((len(p), len(self.names)))
            for (a, one), (b, two) in zip(stops[:-1], stops[1:]):
                here = (t >= a) & (t <= b)
                s = smoothstep(a, b, t[here])
                w[here, self.names.index(one)] += 1 - s
                w[here, self.names.index(two)] += s
            return w
        return f

    def add(self, mesh, weights, finish, color, group="body", wear=0.5, fine=1.0, most=30000):
        """`fine` gives a part more triangles for its size than others get."""
        points, faces, n = mesh[:3]
        w = weights(points, mesh[3]) if len(mesh) > 3 else weights(points)
        area = np.linalg.norm(np.cross(points[faces[:, 1]] - points[faces[:, 0]], points[faces[:, 2]] - points[faces[:, 0]]), axis=1).sum() / 2
        goal = min((350 + 42000 * area) * fine, most)
        if len(mesh) == 3 and len(faces) > goal * 1.15 and finish not in ("glass", "lamp", "wet"):
            # Fewer triangles, with the normals of the finer shape.
            from scipy.spatial import cKDTree
            whole, weld = np.unique(np.round(points, 6), axis=0, return_inverse=True)
            if len(whole) > len(points) * .97: # Turned parts have sharp edges and are light already.
                few, faces = fast_simplification.simplify(points.astype(np.float32), np.asarray(faces, np.int32), 1 - goal / len(faces), agg=3)
                near_ = cKDTree(points).query(few)[1]
                points, faces, n = fixed(few.astype(float), faces.astype(np.int64), n[near_])
                w = w[near_]
                if np.ndim(wear):
                    wear = np.asarray(wear)[near_]
        color = np.asarray(color, float) if not callable(color) else color(points)
        self.parts.append(dict(points=points, faces=np.asarray(faces, np.int64), normals=n, weights=w, finish=finish,
                               color=np.broadcast_to(color, (len(points), 3)), group=group, wear=np.broadcast_to(np.asarray(wear, float), len(points))))


def rgb(hexed):
    c = np.array([int(hexed[i:i + 2], 16) / 255 for i in (1, 3, 5)])
    return np.where(c < .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


BLACK, SOOT, GRAY = rgb("#26282b"), rgb("#1b1c1e"), rgb("#4a4d50")
STEEL, ALLOY = rgb("#b9bcbe"), rgb("#c9cccd")
GREEN, WHITE, YELLOW, ORANGE, BLUE, RED = rgb("#2f8a4a"), rgb("#d8d8d2"), rgb("#d9b32a"), rgb("#d3641c"), rgb("#2b63a8"), rgb("#b0281e")


def corrugated(length, r, pitch=0.0085, deep=0.0021):
    count = int(length / pitch * 4)
    t = np.linspace(0, length, count)
    wave = np.abs(np.sin(np.pi * t / pitch)) ** 0.6
    smooth_end = np.clip(np.minimum(t, length - t) / 0.014, 0, 1)
    return count, r - deep * (1 - wave) * (smooth_end > 0.99) + 0.001 * (smooth_end <= 0.99)


def loop_hose(kit, points, weights, r=0.0185, group="body"):
    line = curve(points, 400)
    long = np.linalg.norm(np.diff(line, axis=0), axis=1).sum()
    count, radius = corrugated(long, r)
    kit.add(tube(curve(points, count), radius, 14), weights, "rubber", SOOT, group)
    for i, way in ((0, 1), (-1, -1)): # Clamps
        d = unit(line[20 * way] - line[i]) if way == 1 else unit(line[-21] - line[-1])
        kit.add(spun([(0, r), (0, r + .0035), (.012, r + .0035), (.012, r)], line[i] + d * 0.004, d, 32), lambda p, i=i: weights(p, np.full(len(p), float(i == -1))), "metal", STEEL, group)


def hose(kit, points, weights, r=0.0052, color=SOOT, finish="rubber", ends=True, group="body"):
    line = curve(points, max(24, 14 * len(points)))
    kit.add(tube(line, r, 10), weights, finish, color, group)
    if ends:
        for i, j in ((0, 2), (-1, -3)):
            d = unit(line[j] - line[i])
            kit.add(spun([(-.002, 0), (-.002, r + .0025), (.014, r + .0025), (.017, r + .0008), (.035, r + .0008), (.036, 0)], line[i], d, 14),
                    lambda p, i=i: weights(p, np.full(len(p), float(i == -1))), "metal", STEEL, group)


def cylinder(kit, base, axis, long, r, weights, color, band=None, finish="paint", valve_side=(1, 0, 0), knob=SOOT):
    """A gas cylinder with its valve. `base` is the middle of the round bottom."""
    axis, base = unit(axis), np.asarray(base, float)
    shoulder = r * 0.95
    body = [(0, 0), (0, r * .62)] + arc(r * .30, r * .70, r * .30, 180, 90, 8) + [(long - shoulder, r)]
    dome = [(long - shoulder + shoulder * np.sin(a), .017 + (r - .017) * np.cos(a)) for a in np.linspace(0, np.pi / 2, 14)]
    kit.add(spun(body + dome[1:] + [(long + .012, .017), (long + .012, 0)], base, axis, 36), weights, finish, color, wear=0.8)
    if band is not None:
        for at, tall, c in band:
            kit.add(spun([(at * long, r), (at * long, r + .0008), (at * long + tall, r + .0008), (at * long + tall, r)], base, axis, 36), weights, "paint", c, wear=0.6)
    top = base + axis * (long + .01)
    side = unit(np.asarray(valve_side, float) - (np.asarray(valve_side, float) @ axis) * axis)
    third = np.cross(axis, side)
    shape = join(rod(top, top + axis * .042, .0145, .003), rod(top + axis * .022 - side * .024, top + axis * .022 + side * .030, .0115, .002), rod(top + axis * .022, top + axis * .022 + third * .026, .0125, .002), soft=.004)
    kit.add(carve(shape, top - .05, top + .07, .0018, .35), weights, "metal", STEEL)
    knob_at = top + axis * .022 + side * .030
    grip = [(0, .006), (.004, .012), (.004, .0165), (.008, .019), (.022, .019), (.026, .0165), (.026, 0)]
    kit.add(spun(grip, knob_at, side, 28), weights, "rubber", knob)
    return top + axis * .022, side, third


def first_stage(kit, at, way, weights, long=.055):
    way = unit(way)
    kit.add(spun([(0, 0), (0, .017), (.010, .017), (.012, .013), (.016, .013), (.018, .021), (long - .012, .021), (long - .008, .018), (long, .018), (long, 0)], at, way, 30), weights, "metal", STEEL)
    return at + unit(way) * long * .6


def unit_on_back(kit):
    w = kit.rigid("chest")
    f = kit.field
    back = -0.104 # How far behind the spine the plate lies.
    # Backplate
    plate = both(box((0, 1.255, back), (.235, .43, .004), .0015), lambda p: np.abs(p[:, 0]) + np.abs(p[:, 1] - 1.255) * .55 - .20)
    slots = [box((x, y, back), (.055, .009, .02), .002) for x in (-.075, .075) for y in (1.445, 1.06)]
    kit.add(carve(cut(plate, *slots), (-.14, 1.02, back - .01), (.14, 1.49, back + .01), .002, .2), w, "metal", STEEL)
    # The wing: a horseshoe of fabric around the plate, half full.
    line = curve([(-.10, 1.02, 0), (-.165, 1.08, 0), (-.185, 1.22, 0), (-.175, 1.36, 0), (-.12, 1.45, 0), (0, 1.475, 0), (.12, 1.45, 0), (.175, 1.36, 0), (.185, 1.22, 0), (.165, 1.08, 0), (.10, 1.02, 0)], 60)
    from scipy.spatial import cKDTree
    tree = cKDTree(line[:, :2])

    def wing(p):
        far, which = tree.query(p[:, :2])
        t = which / 59
        thick = .040 * (1 + .10 * np.sin(t * 61) * np.sin(t * 23 + 1))
        z = p[:, 2] - (back - .040)
        return (np.sqrt((far / .068) ** 2 + (z / thick) ** 2) - 1) * .036
    kit.add(carve(join(wing, lambda p: both(box((0, 1.25, back - .012), (.26, .42, .012), .005), ball((0, 1.25, back), 9))(p), soft=.01), (-.27, .93, back - .10), (.27, 1.56, back + .03), .004, .2, blur=.004), w, "nylon", BLACK)
    seam = np.column_stack([line[:, 0] * 1.36, 1.25 + (line[:, 1] - 1.25) * 1.27, np.full(60, back - .040)])
    kit.add(tube(seam, .0035, 8), lambda p, t: w(p), "nylon", SOOT)
    # Scrubber canister, with its lid and the head that holds the cells.
    cz = back - .040 - .118
    can = [(0, 0), (0, .066)] + arc(.012, .070, .012, 180, 90, 6) + [(.026, .082), (.028, .0865), (.044, .0865), (.046, .082), (.325, .082), (.327, .0875), (.343, .0875), (.345, .082), (.355, .082)]
    kit.add(spun(can + [(.355, 0)], (0, 1.02, cz), (0, 1, 0), 44), w, "plastic", GRAY)
    ribs = [part for y in np.arange(1.10, 1.32, .034) for part in ((y - 1.02 - .002, .082), (y - 1.02, .0845), (y - 1.02 + .006, .0845), (y - 1.02 + .008, .082))]
    kit.add(spun(ribs, (0, 1.02, cz), (0, 1, 0), 44), w, "plastic", GRAY)
    top = 1.375
    head = [(0, .080), (.002, .0885), (.030, .0885), (.034, .085), (.058, .083)] + arc(.058, .069, .014, 90, 10, 6) + [(.075, 0)]
    kit.add(spun(head, (0, top, cz), (0, 1, 0), 44), w, "plastic", BLACK)
    for a in np.radians([20, 90, 160, 200, 270, 340]): # Latches
        out = np.array([np.sin(a), 0, -np.cos(a)])
        axes = np.stack([np.cross(out, (0, 1, 0)), (0, 1, 0), out])
        kit.add(carve(join(box((0, top - .012, cz) + out * .090, (.018, .050, .006), .002, axes), box((0, top + .012, cz) + out * .093, (.022, .012, .010), .003, axes), soft=.003), (0, top - .05, cz) + out * .09 - (.03, 0, .03), (0, top + .035, cz) + out * .09 + (.03, 0, .03), .002, .3), w, "metal", STEEL)
    for x in (-.030, 0, .030): # Oxygen cells under their caps
        kit.add(spun([(0, .013), (.010, .013), (.013, .010), (.013, 0)], (x, top + .073, cz - .012), (0, 1, 0), 24), w, "plastic", SOOT)
    ports = {}
    for s in (1, -1): # Elbows for the loop
        a = np.array([s * .048, top + .035, cz + .030])
        b, c = a + (0, .062, .012), a + (s * .012, .085, .055)
        kit.add(carve(join(capsule(a, b, .0205), capsule(b, c, .0205), soft=.01), np.minimum(a, c) - .03, np.maximum(a, c) + .03, .0025, .3), w, "plastic", SOOT)
        ports[s] = c
    # Oxygen on the right, diluent on the left, valves down where the hands can reach them.
    gas = {}
    for s, color, stripe in ((-1, WHITE, GREEN), (1, SOOT, GRAY)):
        x = s * .148
        at, side, third = cylinder(kit, (x, 1.475, cz + .010), (0, -1, 0), .40, .0505, w, color, [(.16, .05, stripe)], valve_side=(s, 0, 0), knob=GREEN if s < 0 else SOOT)
        reg = first_stage(kit, at - np.array([s * .024, 0, 0]), (-s, -.15, 0), w)
        gas[s] = reg
        for y in (1.14, 1.33): # Bands that hold the cylinder to the frame
            kit.add(spun([(0, .0505), (0, .0532), (.026, .0532), (.026, .0505)], (x, y, cz + .010), (0, 1, 0), 32), w, "nylon", SOOT)
            kit.add(carve(box((x + s * .035, y + .013, cz - .036), (.030, .034, .008), .003, frame((s * .7, 0, -.7), (0, 1, 0))), (x + s * .035 - .03, y - .01, cz - .07), (x + s * .035 + .03, y + .04, cz), .002, .3), w, "metal", STEEL)
    # Frame
    for s in (1, -1):
        rail = curve([(s * .055, .985, back - .03), (s * .095, .965, cz - .02), (s * .098, 1.0, cz - .075), (s * .098, 1.30, cz - .082), (s * .092, 1.46, cz - .070), (s * .080, 1.497, cz - .02), (s * .062, 1.49, back - .03)], 90)
        kit.add(tube(rail, .0065, 14), lambda p, t: w(p), "metal", STEEL)
    for y in (1.03, 1.26, 1.44):
        z = cz - (.080 if y < 1.4 else .072)
        kit.add(tube(np.linspace((-.098, y, z), (.098, y, z), 4), .0055, 14), lambda p, t: w(p), "metal", STEEL)
    # Electronics can, on the bottom crossbar
    kit.add(spun([(0, 0), (0, .017), (.003, .019), (.022, .019), (.024, .017), (.112, .017), (.114, .019), (.130, .019), (.133, .016), (.133, 0)], (-.066, .985, cz + .01), (1, 0, 0), 30), w, "metal", GRAY)
    return ports, gas, cz


def harness(kit):
    f, nylon = kit.field, "nylon"
    for s in (1, -1):
        path = np.array([(s * .075, 1.44, -.12), (s * .082, 1.505, -.07), (s * .088, 1.525, 0), (s * .092, 1.49, .10), (s * .105, 1.40, .16), (s * .128, 1.28, .17), (s * .152, 1.16, .14), (s * .165, 1.06, .09)])
        line = curve(f.onto(curve(path, 90), .004), 90)
        line = f.onto(line, .004)
        kit.add(ribbon(line, f.out(line), .050, .003), lambda p, t: kit.with_suit(p), nylon, SOOT)
        for i in (38, 66): # D-rings
            at, out = line[i], f.out(line[i:i + 1])[0]
            along = unit(line[i + 1] - line[i - 1])
            side = np.cross(out, along)
            kit.add(carve(join(cut(ring(at + out * .010 + side * 0, unit(out + along * .35), .020, .0028), lambda p: (p - at) @ along - .004 * 0 - .3), rod(at + out * .007 - side * .025, at + out * .007 + side * .025, .0035, .001)), at - .045, at + .045, .0016, .35), kit.with_suit, "metal", STEEL)
    turn = np.linspace(0, 2 * np.pi, 130)
    waist = np.column_stack([.22 * np.cos(turn), np.full(130, 1.045), .19 * np.sin(turn) + .02])
    waist = f.onto(waist, .004, 10)
    waist[:, 1] = 1.045 - .025 * np.sin(turn)
    waist = f.onto(waist, .004, 4)
    kit.add(ribbon(waist, f.out(waist), .050, .003), lambda p, t: kit.with_suit(p), nylon, SOOT)
    at = waist[33]
    kit.add(carve(cut(box(at + (0, 0, .006), (.062, .066, .008), .003), box(at + (0, 0, .006), (.034, .046, .03), .002)), at - .05, at + .05, .002, .35), kit.with_suit, "metal", STEEL)
    kit.add(carve(box(at + (.004, 0, .010), (.070, .012, .006), .002), at - .05, at + .05, .002, .35), kit.with_suit, "metal", STEEL)
    crotch = curve([(0, 1.03, .17), (0, .95, .16), (0, .885, .09), (0, .868, .0), (0, .885, -.08), (0, .96, -.13), (0, 1.05, -.12)], 90)
    crotch = f.onto(crotch, .004, 8)
    kit.add(ribbon(crotch, f.out(crotch), .045, .003), lambda p, t: kit.with_suit(p), nylon, SOOT)


def counterlungs(kit, ports, gas, mouth_ports):
    """Soft bags on the chest that swell and shrink with the breath."""
    f = kit.field
    tees = {}
    for s in (1, -1):
        def bag(p, s=s):
            u, v = (p[:, 0] - s * (.098 + .10 * (1.42 - p[:, 1]).clip(-.05, .3))) / .070, (p[:, 1] - 1.335) / .150
            r = (np.abs(u) ** 2.6 + np.abs(v) ** 3.2) ** (1 / 2.8)
            h = f(p) - .008
            thick = .052 * np.sqrt(np.clip(1 - r ** 2, 0, 1)) + .002
            crease = .0022 * np.sin(p[:, 1] * 95 + 3 * np.sin(p[:, 0] * 60)) * np.exp(-((r - .8) / .18) ** 2)
            return np.maximum(np.maximum(np.abs(h) - thick + crease, (r - 1) * .05), .02 - p[:, 2]) * .8
        points, faces, n = carve(bag, (min(s * .02, s * .24), 1.16, .03), (max(s * .02, s * .24), 1.52, .27), .0035, .2, blur=.0035)
        kit.add((points, faces, n), kit.with_suit, "lung", BLACK)
        rim_t = np.linspace(0, 2 * np.pi, 90)
        rim = np.column_stack([np.abs(np.cos(rim_t)) ** .75 * np.sign(np.cos(rim_t)) * .071, 1.335 + np.abs(np.sin(rim_t)) ** .7 * np.sign(np.sin(rim_t)) * .152])
        rim = np.column_stack([rim[:, 0] + s * (.098 + .10 * (1.42 - rim[:, 1])), rim[:, 1], np.full(90, .16)])
        rim = f.onto(rim, .010, 10)
        kit.add(tube(rim, .0036, 8, caps=False), lambda p, t: kit.with_suit(p), "nylon", SOOT)
        # T-piece at the top of the bag
        at = f.onto(np.array([[s * .098, 1.462, .15]]), .058)[0]
        out = f.out(at[None])[0]
        up = unit(np.array([0, 1, 0]) - out[1] * out)
        a, b = at - up * .034, at + up * .040
        kit.add(carve(join(rod(a, b, .0215, .002), rod(at, at - out * .045, .0215, .002), rod(b - up * .012, b, .0245, .002), rod(a, a + up * .012, .0245, .002), soft=.004), at - .07, at + .07, .002, .3), kit.with_suit, "plastic", SOOT)
        tees[s] = (at, up, out, a, b)
        # Manual add valve with its button, on the inner edge
        v = f.onto(np.array([[s * .066, 1.30, .17]]), .046)[0]
        o = f.out(v[None])[0]
        kit.add(spun([(0, .016), (.012, .016), (.014, .014), (.020, .014), (.021, .010), (.021, 0)], v, o, 28), kit.with_suit, "metal", STEEL)
        kit.add(spun([(.021, .008), (.026, .008), (.0275, .006), (.0275, 0)], v, o, 24), kit.with_suit, "paint", GREEN if s < 0 else GRAY)
        g = gas[s]
        hose(kit, [g, g + (s * -.01, -.03, .04), (s * .20, 1.00, -.12), (s * .205, 1.12, .02), (s * .165, 1.22, .135), v + (s * .035, -.045, -.012), v + (s * .017, -.008, .006)], lambda p, t: kit.with_suit(p))
        # Over-pressure valve low on the bag
        if s < 0:
            v = f.onto(np.array([[s * .125, 1.225, .17]]), .040)[0]
            kit.add(spun([(0, .019), (.008, .021), (.018, .021), (.022, .017), (.022, 0)], v, f.out(v[None])[0], 30), kit.with_suit, "plastic", SOOT)
    chest_head = kit.between((0, "chest"), (.35, "chest"), (.8, "neck"), (1, "head"))
    for s in (1, -1):
        at, up, out, a, b = tees[s]
        p = ports[s]
        side = np.array([s, 0, 0])
        # Over the shoulder from the scrubber. It enters the T from above.
        inner = b + side * .016
        loop_hose(kit, [p, p + (s * .022, .035, .040), (s * .118, 1.565, -.085), (s * .150, 1.600, .010), (s * .150, 1.575, .105), inner + (s * .020, .045, .012), inner - side * .010 + up * .002], lambda q, t: kit.with_suit(q))
        # And on to the mouth.
        m, way = mouth_ports[s]
        start = at + out * .018 + up * .012
        kit.add(carve(rod(at, start + out * .006, .0205, .002), at - .06, at + .06, .002, .3), kit.with_suit, "plastic", SOOT)

        def moving(q, t, s=s):
            low, high = kit.with_suit(q), kit.rigid("head")(q)
            k = smoothstep(.12, .95, t)[:, None]
            return low * (1 - k) + high * k
        loop_hose(kit, [start, start + out * .045 + up * .012, start * .5 + m * .5 + out * .055 + side * .055, m + way * .045 + (0, -.006, .006), m], moving, group="head")


def head_axes(figure):
    r = figure.body.turned["head"]
    return figure.at["head"], np.stack([r @ [1, 0, 0], r @ [0, 1, 0], r @ [0, 0, 1]])


def headgear(kit):
    """Hood, face, mask, helmet with its lights, and the mouthpiece."""
    fig = kit.f
    o, axes = head_axes(fig)
    put = lambda x, y, z: o + np.asarray([x, y, z]) @ axes
    inside = lambda p: (p - o) @ axes.T
    w = kit.rigid("head")
    eye_y = .0406
    face_in = lambda q: np.maximum(np.hypot(q[:, 0] / .057, (q[:, 1] + .014) / .076) - 1, (.040 - q[:, 2]) / .05)
    trim, _, weights, faces = fig.piece(fig.region("head", "neck", grow=2), 2)
    q = inside(trim)
    # The face, seen through the mask and around the mouth.
    k = face_in(q)
    tri = split_quads(faces)
    wide = lambda ww: np.pad(ww, ((0, 0), (0, 4)))
    bare, _, bare_w, bare_f = fig.piece(fig.region("head"), 1)
    under = face_in(inside(bare))
    skin = split_quads(bare_f)
    skin, used_ = compact(skin[(under[skin] < .3).all(1)])
    kit.add((bare[used_], skin, normals(bare, bare_f)[used_]), lambda p: wide(bare_w[used_]), "skin", rgb("#b98468"), "head")
    for e in fig.eyes:
        at = e.mean(0)
        pupil = lambda p, at=at: np.where((((unit(p - at)) @ (axes[2])) > .93)[:, None], SOOT, np.where((((unit(p - at)) @ (axes[2])) > .76)[:, None], rgb("#4b3a28"), rgb("#d9d4cc")))
        line = [(-.0118 * np.cos(a), .0118 * np.sin(a)) for a in np.linspace(0, np.pi, 40)]
        kit.add(spun(line, at, axes[2], 40), w, "wet", pupil, "head")
    # Neoprene hood
    ear = np.exp(-(((np.abs(q[:, 0]) - .085) / .03) ** 2 + ((q[:, 1] - .025) / .045) ** 2 + ((q[:, 2] - .0) / .045) ** 2))
    flat_ears = trim + ((np.sign(q[:, 0]) * np.minimum(np.abs(q[:, 0]), .074) - q[:, 0]) * smoothstep(.02, .4, ear))[:, None] * axes[0]
    flat_ears = smooth(flat_ears, faces, 160, .9 * np.clip(ear * 1.6, 0, 1), shrink=True)
    hood = smooth(flat_ears, faces, 40, .5, shrink=True)
    hood = smooth(hood, faces, 10, .5)
    n = normals(hood, faces)
    neck = smoothstep(.02, -.12, q[:, 1] + .25 * q[:, 2])
    lift = .0075 + .004 * neck
    hood = np.maximum(((hood - trim) * n).sum(1), 0)[:, None] * n * .3 + flat_ears * .2 + hood * .8 + n * lift[:, None]
    keep = tri[(k[tri] > .04).all(1)]
    keep, used = compact(keep)
    kit.add((hood[used], keep, normals(hood, faces)[used]), lambda p: wide(weights[used]), "neoprene", SOOT, "head")
    # Its rolled edge around the face
    loops = [np.asarray(loop) for loop in border(keep)]
    loop = min((l for l in loops if len(l) > 60), key=lambda l: np.linalg.norm(hood[used][l].mean(0) - put(0, 0, .10)))
    rim = hood[used][loop]
    for _ in range(30):
        rim = rim * .5 + (np.roll(rim, 1, 0) + np.roll(rim, -1, 0)) * .25
    rim = curve(np.vstack([rim, rim[:1]])[::2], 180)
    kit.add(tube(rim, .0046, 10, caps=False), lambda p, t: w(p), "neoprene", SOOT, "head")

    grid, low = solid(fig.points, split_quads(fig.quads), .004)
    raw = Field(gaussian_filter(grid, 1.0), low, .004)
    # Mask: a soft skirt against the face, a frame and one flat lens.
    lens_z, tilt = .124, .10

    def outline(q):
        x, y = np.abs(q[:, 0]), q[:, 1] - eye_y - .004
        d = np.stack([x - .062, np.abs(y) - (.034 + .002 * np.cos(x * 40))], 1) + .026
        frame_ = np.linalg.norm(np.maximum(d, 0), axis=1) + np.minimum(d.max(1), 0) - .026
        nose = np.hypot(q[:, 0] / 1.0, (y + .030)) - .023
        return np.minimum(frame_, nose), frame_
    depth = lambda q: q[:, 2] - lens_z + tilt * (q[:, 1] - eye_y) + 1.1 * q[:, 0] ** 2

    def skirt(p):
        q = inside(p)
        out, _ = outline(q)
        wall = np.abs(out + .003 - .010 * smoothstep(.03, -.035, depth(q))) - .0022
        return np.maximum(np.maximum(wall, depth(q)), -(raw(p) + .001)) * .8

    def nose(p):
        q = inside(p)
        return both(shell(egg((0, .008, .118), (.021, .026, .034)), .004), lambda q_: np.maximum(q_[:, 1] - eye_y + .012, .100 - q_[:, 2]))(q)

    def rim_of_mask(p):
        q = inside(p)
        _, frame_ = outline(q)
        return np.linalg.norm(np.maximum(np.stack([np.abs(frame_ + .001) - .0038 + .0015, np.abs(depth(q) - .001) - .0065 + .0015], 1), 0), axis=1) - .0015
    a, b = put(-.10, -.05, .03), put(.10, .10, .17)
    lo, hi = np.minimum(a, b) - .03, np.maximum(a, b) + .03
    kit.add(carve(join(skirt, nose, soft=.003), lo, hi, .0022, .16), w, "rubber", SOOT, "head")
    kit.add(carve(rim_of_mask, lo, hi, .0018, .2), w, "plastic", BLACK, "head")
    x, y = np.meshgrid(np.linspace(-.063, .063, 50), np.linspace(-.036, .036, 24))
    flat = np.column_stack([x.ravel(), y.ravel() + eye_y + .004, np.zeros(x.size)])
    flat[:, 2] = lens_z - tilt * (flat[:, 1] - eye_y) - 1.1 * flat[:, 0] ** 2
    i, j = np.meshgrid(np.arange(23), np.arange(49), indexing="ij")
    i, j = i.ravel(), j.ravel()
    tri2 = split_quads(np.stack([i * 50 + j, i * 50 + j + 1, (i + 1) * 50 + j + 1, (i + 1) * 50 + j], 1))
    tri2 = tri2[(outline(flat)[1][tri2] < .0005).all(1)]
    glass_n = unit(np.column_stack([2.2 * flat[:, 0], np.full(len(flat), tilt), np.ones(len(flat))]))
    kit.add(fixed(put(0, 0, 0) + flat @ axes, tri2, glass_n @ axes), w, "glass", rgb("#0d1719"), "head")

    def around_head(points, by, width, thick, color=SOOT, finish="rubber"):
        """A strap over the hood through points given in the head's own space."""
        line = curve([put(*p) for p in points], 70)
        shape = lambda p: raw(p)
        n = np.zeros_like(line)
        for _ in range(8):
            e = .006
            n = unit(np.stack([shape(line + d) - shape(line - d) for d in np.eye(3) * e], 1))
            line = line - n * (shape(line) - by)[:, None]
        line = curve(line[::3], 70)
        kit.add(ribbon(line, n, width, thick), lambda p, t: w(p), finish, color, "head")
        return line, n
    around_head([(.066, eye_y + .004, .100), (.090, eye_y + .010, .04), (.085, .055, -.03), (.045, .06, -.09), (0, .06, -.11), (-.045, .06, -.09), (-.085, .055, -.03), (-.090, eye_y + .010, .04), (-.066, eye_y + .004, .100)], .0125, .022, .003)
    # Helmet
    center = np.array([0, .062, .012])
    size = np.array([.106, .118, .128])
    brim = lambda q: -(q[:, 1] - .086 - .12 * (q[:, 2] - .02).clip(-.06, .2) + .25 * (-q[:, 2] - .02).clip(0, .1))
    dome = egg(center, size)

    def helmet(p):
        q = inside(p)
        ridge = .0022 * smoothstep(.012, .008, np.abs(np.abs(q[:, 0]) - .035)) * smoothstep(.10, .13, q[:, 1])
        return both(lambda q_: np.abs(dome(q_) - ridge / 2) - .0024 - ridge / 2, brim, soft=.002)(q)
    a, b = put(-.12, .04, -.14), put(.12, .20, .16)
    lo, hi = np.minimum(a, b) - .06, np.maximum(a, b) + .06
    kit.add(carve(helmet, lo, hi, .0026, .2), w, "paint", WHITE * .85, "head", wear=.9)
    turn = np.linspace(0, 2 * np.pi, 160)
    edge = []
    for a in turn[::2]: # Its rubber edge, found by walking down the dome
        for t in np.linspace(np.pi / 2, -.6, 240):
            p = center + size * np.array([np.cos(t) * np.sin(a), np.sin(t), np.cos(t) * np.cos(a)])
            if brim(p[None])[0] > 0:
                break
        edge.append(p)
    kit.add(tube(put(0, 0, 0) + np.array(edge) @ axes, .0042, 8, caps=False), lambda p, t: w(p), "rubber", SOOT, "head")
    for s in (1, -1):
        around_head([(s * .098, .10, .03), (s * .088, .05, .035), (s * .075, .0, .045), (s * .058, -.06, .06), (s * .030, -.098, .068), (0, -.104, .07)], .0115, .016, .002, finish="nylon")
    lights = []
    for s in (1, -1): # Backup lights on the sides of the helmet
        way = unit(np.array([s * .03, -.10, 1.0]))
        at = np.array([s * .1185, .115, -.045])
        body = [(0, 0), (0, .009), (.003, .0115), (.022, .0115), (.024, .0105), (.085, .0105), (.092, .0150), (.118, .0150), (.120, .0138), (.120, .0125)]
        kit.add(spun(body, put(*at), way @ axes, 32), w, "metal", BLACK, "head")
        kit.add(spun([(.112, .0128), (.112, 0)], put(*at), way @ axes, 32), w, "lamp", WHITE, "head")
        lights.append((put(*(at + way * .12)), way @ axes))
        for t in (.030, .072):
            kit.add(tube(np.array([put(*(at + way * t + np.array([s * .0125 * np.cos(a), .0135 * np.sin(a), 0]))) for a in np.linspace(0, 2 * np.pi, 24)]), .002, 6, caps=False), lambda p, t_: w(p), "rubber", SOOT, "head")
    # Mouthpiece: a barrel across the lips with a lever that shuts the loop.
    m = np.array([0, -.026, .150])
    barrel = join(rod(m - (.040, 0, 0), m + (.040, 0, 0), .0215, .002), rod(m - (.052, 0, 0), m + (.052, 0, 0), .0190, .002), rod(m, m - (0, -.004, .036), .0165, .003), soft=.003)
    bite = both(egg(m - (0, -.006, .040), (.029, .013, .013)), lambda q: q[:, 2] - m[2] + .026)
    a, b = put(-.08, -.08, .08), put(.08, .04, .20)
    lo, hi = np.minimum(a, b) - .02, np.maximum(a, b) + .02
    kit.add(carve(lambda p: barrel(inside(p)), lo, hi, .0020, .4), w, "plastic", BLACK, "head")
    kit.add(carve(lambda p: bite(inside(p)), lo, hi, .0020, .4), w, "rubber", SOOT, "head")
    lever = join(rod(m + (0, 0, .018), m + (0, .004, .030), .009, .002), box(m + (0, .010, .031), (.012, .030, .006), .002), soft=.003)
    kit.add(carve(lambda p: lever(inside(p)), lo, hi, .0018, .4), w, "paint", YELLOW, "head")
    # The head-up display: one small light at the edge of the mask, on an arm from the mouthpiece.
    arm = [m + (.030, .014, .012), m + (.052, .034, .020), np.array([.060, .022, .150]), np.array([.058, .028, .142])]
    kit.add(tube(curve([put(*p) for p in arm], 24), .0022, 8), lambda p, t: w(p), "plastic", SOOT, "head")
    kit.add(carve(box(put(.057, .028, .141), (.013, .011, .020), .003, axes), put(.057, .028, .141) - .02, put(.057, .028, .141) + .02, .0015, .4), w, "plastic", SOOT, "head")
    ports = {s: (put(*(m + np.array([s * .050, 0, 0]))), unit(np.array([s, -.25, 0]) @ axes)) for s in (1, -1)}
    return ports, lights, put, axes


def bailout(kit):
    """Two open-circuit cylinders along the sides, for getting out if the loop fails."""
    f = kit.field
    for s in (1, -1):
        w = lambda p: kit.rigid("chest")(p)
        way = unit(np.array([-s * .035, 1, .02]))
        base = np.array([s * .278, .735, .035])
        r = .0800
        at, side, third = cylinder(kit, base, way, .60, r, w, ALLOY * .8, [(.58, .085, YELLOW if s > 0 else WHITE)], finish="alloy", valve_side=(s * .5, 0, 1), knob=SOOT)
        reg = first_stage(kit, at - side * .024, -side + np.array([0, .2, 0]), w)
        for t in (.12, .46): # Bands, and bungee to the harness
            c = base + way * t
            kit.add(spun([(0, r), (0, r + .003), (.035, r + .003), (.035, r)], c, way, 36), w, "nylon", SOOT)
            out = unit(np.array([-s, 0, .55]))
            p = c + out * (r + .004) + way * .017
            q = f.onto(np.array([[s * .14, p[1] + .05, .15]]), .006)[0] if t > .3 else f.onto(np.array([[s * .15, 1.0, .12]]), .006)[0]
            line = curve([p, p * .5 + q * .5 + (0, 0, .012), q], 24)
            kit.add(tube(line, .0032, 8), lambda x, t_: w(x), "rubber", SOOT)
            kit.add(carve(join(ring(q, (1, 0, .2), .011, .0025), rod(q - (0, .01, 0), q - (0, .045, 0), .0045, .001), soft=.002), q - .06, q + .03, .0016, .35), w, "metal", STEEL)
        # The regulator is stowed under loops on the cylinder.
        front = unit(np.array([s * .25, 0, 1]))
        second = base + way * .40 + front * (r + .022)
        kit.add(spun([(-.020, 0), (-.020, .020), (-.010, .031), (.008, .033), (.012, .031), (.015, .022), (.016, 0)], second, front, 40), w, "plastic", BLACK)
        kit.add(spun([(.016, .018), (.0185, .017), (.0185, 0)], second, front, 32), w, "paint", YELLOW if s > 0 else BLUE)
        lead = np.cross(front, way)
        hose(kit, [reg, reg + np.array([-s * .02, .05, .03]), at + side * .03 + front * .045 + way * .03, base + way * .56 + front * (r + .010) + lead * .055, base + way * .30 + front * (r + .008) + lead * .062, base + way * .16 + front * (r + .008) + lead * .02, base + way * .22 + front * (r + .010) - lead * .035, second - lead * .034 - way * .004], lambda p, t: w(p), color=SOOT)
        for t in (.26, .52):
            kit.add(tube(np.array([base + way * t + (r + .012 if np.cos(a) > .5 else r + .004) * (front * np.cos(a) + lead * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 48)]), .003, 8, caps=False), lambda p, t_: w(p), "rubber", SOOT)


def fins(kit, tight):
    for side, s in (("l", 1), ("r", -1)):
        fig = kit.f
        ankle = fig.at[f"foot_{side}"]
        b = fig.body.at["toe2-1" + (".L" if side == "l" else ".R")]
        heel_to_toe = unit(b - ankle - np.array([0, 0, b[2] - ankle[2]]) * 1.0)
        across = unit(np.cross(heel_to_toe, (0, 0, 1)))
        sole = unit(np.cross(across, heel_to_toe))
        sole = sole if sole[2] < 0 else -sole
        axes = np.stack([across, heel_to_toe, sole])
        o = np.array([ankle[0], ankle[1], -.470]) # On the sole, under the ankle.
        o = o + across * ((fig.points[np.unique(fig.region(f"foot_{side}"))].mean(0) - o) @ across)
        inside = lambda p: (p - o) @ axes.T
        put = lambda x, y, z: o + np.array([x, y, z]) @ axes
        # Boot
        foot_w = kit.rigid(f"foot_{side}")
        cuff = lambda p: np.maximum(-(inside(p)[:, 2] + .150), 0)

        def boot(p):
            q = inside(p)
            thick = np.where(q[:, 2] > .004, .010, .0085)
            return np.maximum(tight(p) - thick, -(q[:, 2] + .118)) * .9
        lo = np.minimum(put(-.10, -.12, .05), put(.10, .27, -.15)) - .02
        hi = np.maximum(put(-.10, -.12, .05), put(.10, .27, -.15)) + .02
        kit.add(carve(boot, lo, hi, .003, .2, blur=.003), lambda p: _ankle(kit, side, p, inside(p)), "rubber", BLACK)
        # Fin: a heavy vented rubber blade, stiff enough to back up with.
        tip = .565
        half = lambda y: np.interp(y, [0, .10, .20, .30, .46, .55, .60], [.060, .070, .092, .108, .117, .115, .108])
        rise = lambda y: .010 + .06 * np.clip(y - .16, 0, 1) # The blade leans a little toward the sole side.

        def blade(q):
            x, y, z = np.abs(q[:, 0]), q[:, 1], q[:, 2] - rise(q[:, 1])
            thick = np.interp(y, [.05, .2, .56], [.0075, .0055, .0028])
            end = tip - .10 * (x / .117) ** 2 * .35
            plate = np.maximum(np.maximum(np.abs(z) - thick, x - half(y)), np.maximum(y - end, .06 - y))
            rail = np.maximum(np.maximum(np.hypot(np.maximum(np.abs(x - half(y) + .004) - .002, 0), np.maximum(np.abs(z) - np.interp(y, [.05, .2, .5, .57], [.018, .016, .007, .004]), 0)) - .003, y - end + .004), .05 - y)
            rib = np.maximum(np.maximum(np.hypot(np.minimum(np.abs(x), np.abs(x - .045)), np.maximum(np.abs(z) - np.interp(y, [.25, .5], [.008, .003]), 0)) - .0028, y - .50), .285 - y)
            d = np.minimum(np.minimum(plate, rail), rib)
            for y0, wide in ((.232, .076), (.262, .080)): # Vents
                slot = np.maximum(np.maximum(x - wide, np.abs(y - y0 + .10 * x * .5) - .0075), .012 - np.abs(x - .002))
                d = np.maximum(d, -slot)
            return d

        def fin(p):
            q = inside(p)
            pocket = np.maximum(np.maximum(tight(p) - .0195, -(tight(p) - .0095)), np.maximum(-(q[:, 1] + .005 + .55 * (q[:, 2] + .02).clip(-.09, 0) * -1), -(q[:, 2] + .092)))
            sole_plate = np.maximum(np.maximum(np.abs(q[:, 2] - .010) - .006, np.hypot(np.maximum(np.abs(q[:, 0]) - .022, 0), np.maximum(np.abs(q[:, 1] - .05) - .085, 0)) - .022), -9)
            h = np.clip(.5 + .5 * (blade(q) - pocket) / .012, 0, 1)
            d = blade(q) + (pocket - blade(q)) * h - .012 * h * (1 - h)
            return np.minimum(d, sole_plate) * .85
        lo = np.minimum(put(-.13, -.10, .06), put(.13, .60, -.10)) - .01
        hi = np.maximum(put(-.13, -.10, .06), put(.13, .60, -.10)) + .01

        def bends(p, side=side):
            y = inside(p)[:, 1]
            a, b = smoothstep(.17, .33, y), smoothstep(.33, .52, y)
            w = np.zeros((len(p), len(kit.names)))
            w[:, kit.names.index(f"foot_{side}")] = 1 - a
            w[:, kit.names.index(f"fin_{side}")] = a * (1 - b)
            w[:, kit.names.index(f"tip_{side}")] = a * b
            return w
        kit.add(carve(fin, lo, hi, .0027, .3), bends, "rubber", SOOT, wear=.9)
        fig.at[f"fin_{side}"], fig.at[f"tip_{side}"] = put(0, .20, .012), put(0, .37, .02)
        # Spring strap around the heel
        path = curve([put(.050, .035, -.012), put(.047, -.010, -.022), put(.030, -.062, -.034), put(0, -.082, -.038), put(-.030, -.062, -.034), put(-.047, -.010, -.022), put(-.050, .035, -.012)], 60)
        for _ in range(6):
            n = tight.out(path)
            path = path + n * np.maximum(.016 - tight(path), 0)[:, None]
        path = curve(path[::4], 340)
        coil = .0052 + .0009 * np.sin(np.arange(340) * 1.05)
        kit.add(tube(path, coil, 6), lambda p, t: foot_w(p), "metal", STEEL)


def _ankle(kit, side, p, q):
    w = kit.with_suit(p)
    k = smoothstep(-.11, -.075, q[:, 2])[:, None]
    return w * (1 - k) + kit.rigid(f"foot_{side}")(p) * k


def hands(kit):
    """Dry gloves on their rings, the primary light on the left hand and the handset on the right wrist."""
    fig, marks = kit.f, {}
    for side, s in (("l", 1), ("r", -1)):
        points, faces, n, w = glove(fig, side)
        w = np.pad(w, ((0, 0), (0, 4)))
        body = fig.body
        m = ".L" if side == "l" else ".R"
        wrist, fore = fig.at[f"hand_{side}"], fig.at[f"forearm_{side}"]
        along = unit(wrist - fore)
        d = unit(body.at["finger3-1" + m] - wrist)
        k = unit(body.at["finger2-1" + m] - body.at["finger5-1" + m])
        k = unit(k - (k @ d) * d)
        back = np.cross(k, d) if side == "l" else np.cross(d, k) # Out of the back of the hand
        back = back if back[2] < 0 else -back
        near_wrist = smoothstep(.030, -.030, (points - wrist) @ along)
        points = points + n * (near_wrist * .006)[:, None]
        color = lambda p: np.where((((p - wrist) @ d) > .0)[:, None], rgb("#1f2a33"), rgb("#1f2a33"))
        kit.add((points, split_quads(faces), n), lambda p: w, "glove", color, wear=.7, fine=2.2)
        # Cuff ring where the glove locks to the sleeve
        ring_at = wrist - along * .040
        cuff = kit.rigid(f"forearm_{side}")
        kit.add(spun([(-.016, .034), (-.014, .043), (-.004, .044), (-.003, .046), (.006, .046), (.007, .044), (.014, .043), (.016, .036)], ring_at, along, 48), cuff, "plastic", ORANGE)
        kit.add(spun([(-.050, .030), (-.046, .0415), (-.016, .0425), (-.016, .034)], ring_at, along, 48), cuff, "rubber", SOOT)
        rigid = kit.rigid(f"hand_{side}")
        if side == "l":
            # Goodman handle: a bar through the palm and a plate over the knuckles that carries the light head.
            mid = wrist + d * .088
            palm = -back
            out, inn = k * .058, k * -.050
            path = [mid + out * .92 + back * .030, mid + out + palm * .006, mid + out * .9 + palm * .036, mid + palm * .042, mid + inn * .9 + palm * .036, mid + inn + palm * .006, mid + inn * .92 + back * .030]
            line = curve(path, 60)
            kit.add(ribbon(line, unit(line - mid), .022, .004), lambda p, t: rigid(p), "metal", BLACK)
            axes = np.stack([k, d, back])
            kit.add(carve(box(mid + back * .032 + k * .004, (.112, .040, .004), .0015, axes), mid - .10, mid + .10, .002, .3), rigid, "metal", BLACK)
            aim = unit(d + back * .02)
            lamp = mid + back * .061 - d * .055 + k * .004
            head = [(0, 0), (0, .012), (.004, .016), (.018, .017), (.020, .022), (.024, .025)] + [p for i in range(6) for p in ((.026 + i * .007, .0255), (.029 + i * .007, .0255), (.0295 + i * .007, .0215), (.0325 + i * .007, .0215))] + [(.070, .0265), (.108, .0275), (.112, .0268), (.112, .0245), (.104, .0235)]
            kit.add(spun(head, lamp, aim, 32), rigid, "metal", BLACK)
            kit.add(spun([(.104, .0238), (.104, 0)], lamp, aim, 32), rigid, "lamp", WHITE)
            marks["light"] = (lamp + aim * .114, aim, back)
            tail = lamp - aim * .002
            # Its cord runs back along the arm, across the chest and to the battery on the right hip.
            up = lambda t, by: fore + (wrist - fore) * t + back * by
            f = kit.field
            arm, hip = fig.at["arm_l"], np.array([-.200, 1.06, -.055])
            stops = [up(.75, .062), up(.35, .062), fore * .55 + arm * .45 + (.04, -.05, -.02), fig.at["arm_l"] + (.02, -.11, .05), (.13, 1.24, .19), (.0, 1.13, .19), (-.12, 1.07, .16), (-.19, 1.06, .06)]
            laid = f.onto(np.array(stops), .012, 10)
            laid[4] = f.onto(laid[4:5], .055)[0]
            cord = [tail, tail - aim * .030 + back * .002, *laid, hip]
            soft = curve(cord, 160)
            start = np.arange(160) > 26
            soft[start] += f.out(soft[start]) * np.maximum(.009 - f(soft[start]), 0)[:, None]

            def follows(p, t):
                w = kit.with_suit(p)
                k_ = smoothstep(.06, .13, t)[:, None]
                return rigid(p) * (1 - k_) + w * k_
            kit.add(tube(soft, .0036, 10), follows, "rubber", SOOT)
            kit.add(spun([(0, .0095), (.004, .012), (.02, .012), (.024, .008), (.034, .005), (.034, 0)], tail + aim * .002, -aim, 24), rigid, "plastic", SOOT)
            hips = kit.with_suit
            kit.add(spun([(0, 0), (0, .029), (.003, .032), (.030, .032), (.032, .030), (.165, .030), (.167, .033), (.190, .033), (.194, .030), (.194, .012), (.206, .010), (.206, 0)], hip - np.array([0, .205, 0]), (0, 1, 0), 44), kit.rigid("hips"), "metal", BLACK)
        else:
            # Handset: a computer in its case on the top of the wrist, tilted to the eyes.
            up = unit(-np.array([0, 0, 1.0]) - (-along[2]) * along)
            face = unit(up * .96 - along * .22)
            across = unit(np.cross(along, up))
            top = np.cross(face, across)
            top = top if top @ along > 0 else -top
            axes = np.stack([across, top, face])
            at = wrist - along * .098 + up * .062
            case = join(box(at, (.062, .088, .020), .007, axes), box(at - face * .012, (.046, .060, .016), .006, axes), soft=.004)
            window = box(at + face * .012, (.044, .070, .010), .003, axes)
            # Read with the arm held across the chest, so the text runs along the arm, its top at the little finger.
            right = -top
            high = across if across[0] < 0 else -across
            buttons = [rod(at + top * x - high * .031, at + top * x - high * .0345, .0055, .001) for x in (-.026, .026)]
            kit.add(carve(cut(case, window), at - .08, at + .08, .0017, .4), cuff, "plastic", BLACK)
            kit.add(carve(join(*buttons), at - .06, at + .06, .0015, .5), cuff, "metal", STEEL)
            c = at + face * .0078
            corners = np.array([c + right * x * .0345 + high * y * .0205 for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
            marks["screen"] = (corners, face)
            for t in (-.030, .030):
                loop = np.array([at + top * t - face * .056 + (across * np.cos(a) * .0465 + face * np.sin(a) * .050) for a in np.linspace(0, 2 * np.pi, 48)])
                kit.add(tube(loop, .0032, 8, caps=False), lambda p, t_: cuff(p), "rubber", SOOT)
            f = kit.field
            arm = fig.at["arm_r"]
            stops = [wrist * .55 + fore * .45 + up * .055, wrist * .2 + fore * .8 + up * .062, fore * .5 + arm * .5 + up * .07, arm + (.02, .03, -.07), (-.13, 1.50, -.11), (-.10, 1.47, -.17)]
            laid = f.onto(np.array(stops[:4]), .010, 10)
            cable = curve([at - top * .046 - face * .004, at - top * .066 - face * .008, *laid, *map(np.array, stops[4:])], 120)
            safe = (np.arange(120) > 14) & (np.arange(120) < 100)
            cable[safe] += f.out(cable[safe]) * np.maximum(.008 - f(cable[safe]), 0)[:, None]
            kit.add(tube(cable, .0032, 10), lambda p, t: cuff(p) * (1 - smoothstep(.1, .2, t))[:, None] + kit.with_suit(p) * smoothstep(.1, .2, t)[:, None], "rubber", SOOT)
    return marks


def dress(figure, suit, field):
    kit = Kit(figure, suit, field)
    pad = np.pad(suit[3], ((0, 0), (0, 4)))
    kit.add(suit[:3], lambda p: pad, "suit", BLACK, wear=.6)
    grid, low = solid(figure.points, split_quads(figure.quads), .004)
    tight = Field(gaussian_filter(grid, .008 / .004), low, .004)
    mouth, lights, _, _ = headgear(kit)
    ports, gas, _ = unit_on_back(kit)
    harness(kit)
    counterlungs(kit, ports, gas, mouth)
    bailout(kit)
    fins(kit, tight)
    marks = hands(kit)
    marks["backup_l"], marks["backup_r"] = [(at, way, (0, 0, -1)) for at, way in lights]
    return kit, marks
