"""Mesh helpers for the diver: subdivision, cloth, carving from distance fields, tubes, straps and shade.

Everything is in the space of the figure, in meters: +Y toward the head, +Z out of the chest, +X to its left.
"""
import fast_simplification
import numba
import numpy as np
from scipy import sparse
from scipy.ndimage import gaussian_filter
from skimage.measure import marching_cubes


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# --- Meshes

def split_quads(quads):
    return np.concatenate([quads[:, [0, 1, 2]], quads[:, [0, 2, 3]]])


def normals(points, faces):
    tri = split_quads(faces) if faces.shape[1] == 4 else faces
    a, b, c = points[tri[:, 0]], points[tri[:, 1]], points[tri[:, 2]]
    n = np.cross(b - a, c - a)
    out = np.zeros_like(points)
    for k in range(3):
        np.add.at(out, tri[:, k], n)
    return unit(out)


def neighbors(count, faces):
    """Averages the points around each point."""
    k = faces.shape[1]
    rows = np.concatenate([faces[:, i] for i in range(k)] + [faces[:, (i + 1) % k] for i in range(k)])
    cols = np.concatenate([faces[:, (i + 1) % k] for i in range(k)] + [faces[:, i] for i in range(k)])
    m = sparse.csr_matrix((np.ones(len(rows)), (rows, cols)), (count, count))
    m.data[:] = 1
    return sparse.diags(1 / np.maximum(np.asarray(m.sum(1)).ravel(), 1)) @ m


def smooth(points, faces, rounds, amount=0.5, shrink=False):
    """Taubin smoothing, which keeps the volume, or plain smoothing that shrinks."""
    m = neighbors(len(points), faces)
    amount = np.asarray(amount) if np.ndim(amount) == 0 else np.asarray(amount)[:, None]
    for _ in range(rounds):
        points = points + amount * (m @ points - points)
        if not shrink:
            points = points - amount * 1.04 * (m @ points - points)
    return points


def subdivision(count, quads):
    """One round of Catmull-Clark: the matrix that makes the new points, a plain linear one, and the new quads."""
    f = len(quads)
    edges = np.concatenate([np.stack([quads[:, i], quads[:, (i + 1) % 4]], 1) for i in range(4)])
    key, back, uses = np.unique(np.sort(edges, 1), axis=0, return_inverse=True, return_counts=True)
    back = back.ravel()
    e = len(key)
    face_points = sparse.csr_matrix((np.full(4 * f, .25), (np.repeat(np.arange(f), 4), quads.ravel())), (f, count))
    middle = sparse.csr_matrix((np.full(2 * e, .5), (np.repeat(np.arange(e), 2), key.ravel())), (e, count))
    touching = sparse.csr_matrix((np.ones(4 * f), (back, np.tile(np.arange(f), 4))), (e, f))
    inner = (uses == 2).astype(float)
    edge_points = sparse.diags(inner) @ (0.5 * middle + 0.25 * touching @ face_points) + sparse.diags(1 - inner) @ middle
    at_edge = sparse.csr_matrix((np.ones(2 * e), (key.ravel(), np.repeat(np.arange(e), 2))), (count, e))
    at_face = sparse.csr_matrix((np.ones(4 * f), (quads.ravel(), np.repeat(np.arange(f), 4))), (count, f))
    n = np.maximum(np.asarray(at_face.sum(1)).ravel(), 1)
    border = np.asarray((at_edge @ sparse.diags(1 - inner)).sum(1)).ravel() > 0
    valence = np.maximum(np.asarray(at_edge.sum(1)).ravel(), 1)
    free = sparse.diags((~border) / n) @ (sparse.diags(1 / n) @ at_face @ face_points + 2 * sparse.diags(1 / valence) @ at_edge @ middle) + sparse.diags(np.where(border, 0, (n - 3) / n))
    edge_side = np.maximum(np.asarray((at_edge @ sparse.diags(1 - inner)).sum(1)).ravel(), 1)
    held = sparse.diags(border * 0.5) + sparse.diags(border * 0.5 / edge_side) @ at_edge @ sparse.diags(1 - inner) @ middle
    q = np.arange(f)
    en = [count + back[i * f:(i + 1) * f] for i in range(4)]
    fp = count + e + q
    new = np.concatenate([np.stack([quads[:, i], en[i], fp, en[(i + 3) % 4]], 1) for i in range(4)])
    rounded = sparse.vstack([free + held, edge_points, face_points]).tocsr()
    return rounded, sparse.vstack([sparse.identity(count), middle, face_points]).tocsr(), new


def border(faces):
    """The longest open edge of a mesh, as a closed line of points."""
    half = np.concatenate([faces[:, [i, (i + 1) % 3]] for i in range(3)])
    key, uses = np.unique(np.sort(half, 1), axis=0, return_counts=True)
    after = {}
    for a, b in key[uses == 1]:
        after.setdefault(a, []).append(b)
        after.setdefault(b, []).append(a)
    loops, left = [], set(after)
    while left:
        at = left.pop()
        loop = [at]
        while True:
            step = [n for n in after[at] if n in left]
            if not step:
                break
            at = step[0]
            left.discard(at)
            loop.append(at)
        loops.append(loop)
    return loops


def compact(faces, *arrays):
    used, back = np.unique(faces, return_inverse=True)
    return (back.reshape(faces.shape), used) + tuple(a[used] for a in arrays)


# --- Cloth

@numba.njit(cache=True)
def _relax(x, home, out, low, high, edges, rest, links, reach, squeeze, rounds):
    for turn in range(rounds):
        for e in range(len(edges)):
            i, j = edges[e, 0], edges[e, 1]
            d = x[j] - x[i]
            l = np.sqrt((d * d).sum()) + 1e-12
            s = 0.5 * 0.9 * (l - rest[e]) / l
            if l < rest[e]:
                s *= 0.55
            x[i] += d * s
            x[j] -= d * s
        for e in range(len(links)):
            i, j = links[e, 0], links[e, 1]
            d = x[j] - x[i]
            l = np.sqrt((d * d).sum()) + 1e-12
            if l < reach[e]:
                s = 0.5 * 0.12 * (l - reach[e]) / l
                x[i] += d * s
                x[j] -= d * s
        for i in range(len(x)):
            d = x[i] - home[i]
            h = (d * out[i]).sum()
            t = d - h * out[i]
            h2 = h - squeeze
            if h2 < low[i]:
                h2 = low[i]
            if h2 > high[i]:
                h2 = high[i]
            far = np.sqrt((t * t).sum())
            if far > 0.02:
                t *= 0.02 / far
            x[i] = home[i] + t * 0.998 + out[i] * h2
    return x


def ripples(points, axis, along, across, seed=3):
    """Smooth noise from -1 to 1 that changes over `along` meters down an axis and `across` meters around it."""
    dice = np.random.default_rng(seed)
    total = np.zeros(len(points))
    for _ in range(40):
        way = unit(dice.normal(size=3))
        lean = way - (axis @ way)[:, None] * axis # Around the limb.
        wave = np.einsum("ij,ij->i", points, axis) / along * dice.uniform(.6, 1.3) * dice.choice([-1, 1]) + np.einsum("ij,ij->i", points, lean) / across
        total += np.sin(2 * np.pi * (wave + dice.uniform()))
    return np.clip(total / 40 ** .5, -2, 2) / 2


def cloth(home, faces, axis, low, high, slack, around, squeeze=0.0002, rounds=60, start=None, seed=3):
    """Lets loose fabric settle on a body, which folds it where there is too much. `slack` is how much longer
    it is than the body along `axis`, and `around` across it, at each point."""
    out = normals(smooth(home, faces, 12, 0.5, shrink=True), faces)
    half = np.concatenate([faces[:, [i, (i + 1) % 3]] for i in range(3)])
    key, back = np.unique(np.sort(half, 1), axis=0, return_inverse=True)
    third = np.concatenate([faces[:, (i + 2) % 3] for i in range(3)])
    order = np.argsort(back.ravel(), kind="stable")
    b, t = back.ravel()[order], third[order]
    twice = np.flatnonzero(b[1:] == b[:-1])
    links = np.stack([t[twice], t[twice + 1]], 1)
    d = home[key[:, 1]] - home[key[:, 0]]
    long = np.linalg.norm(d, axis=1)
    lean = np.einsum("ij,ij->i", unit(d), unit(axis[key].sum(1))) ** 2
    rest = long * (1 + slack[key].mean(1) * lean + around[key].mean(1) * (1 - lean))
    reach = np.linalg.norm(home[links[:, 0]] - home[links[:, 1]], axis=1) * 0.97
    dice = np.random.default_rng(seed)
    x = home + out * np.clip(start if start is not None else 0, low, high)[:, None]
    order = dice.permutation(len(key))
    pairs, rest, links = key[order].astype(np.int64), rest[order], links.astype(np.int64)
    m = neighbors(len(home), faces)
    for turn in range(rounds):
        x = _relax(x, home, out, low, high, pairs, rest, links, reach, squeeze, 6)
        # Stiffness: the fabric can't fold more finely than this lets it.
        for _ in range(1 + turn % 2 if turn < rounds * 0.8 else 1):
            x = x + 0.4 * (m @ (x - home) - (x - home))
    return x


def solid(points, tris, step=0.004, margin=0.05):
    """The signed distance to a closed mesh on a grid: the grid and its corner."""
    from scipy.ndimage import binary_fill_holes, binary_closing, distance_transform_edt
    low = points.min(0) - margin
    size = np.ceil((points.max(0) + margin - low) / step).astype(int) + 1
    full = np.zeros(size, bool)
    p = points[tris]
    long = np.linalg.norm(p - np.roll(p, 1, 1), axis=2).max(1)
    m = int(np.ceil(long.max() / step * 1.5))
    for few, most in ((4, 0), (12, 4), (m, 12)):
        some = p[(long / step * 1.5 > most) & (long / step * 1.5 <= few)]
        u, v = np.meshgrid(np.linspace(0, 1, few + 1), np.linspace(0, 1, few + 1))
        ok = u + v <= 1.0001
        for a, b in zip(u[ok], v[ok]):
            q = some[:, 0] + a * (some[:, 1] - some[:, 0]) + b * (some[:, 2] - some[:, 0])
            full[tuple(((q - low) / step + 0.5).astype(int).T)] = True
    full = binary_fill_holes(binary_closing(full, iterations=2))
    return (distance_transform_edt(~full) - distance_transform_edt(full)) * step, low


class Field:
    """A distance on a grid, read between its points."""
    def __init__(self, grid, low, step):
        self.grid, self.low, self.step = grid.astype(np.float32), low, step

    def __call__(self, p):
        from scipy.ndimage import map_coordinates
        return map_coordinates(self.grid, ((p - self.low) / self.step).T, order=1, mode="nearest")

    def out(self, p):
        e = self.step
        return unit(np.stack([self(p + d) - self(p - d) for d in np.eye(3) * e], 1))

    def onto(self, p, by=0.0, rounds=6):
        """Moves points onto the surface, or `by` meters above it."""
        for _ in range(rounds):
            p = p - self.out(p) * (self(p) - by)[:, None]
        return p


# --- Carving. A shape is a function from points (n, 3) to the distance from its surface, negative inside.

def ball(at, r):
    return lambda p: np.linalg.norm(p - np.asarray(at), axis=1) - r


def capsule(a, b, r, r2=None):
    a, b = np.asarray(a, float), np.asarray(b, float)
    r2 = r if r2 is None else r2

    def f(p):
        t = np.clip((p - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
        return np.linalg.norm(p - a - t[:, None] * (b - a), axis=1) - (r + (r2 - r) * t)
    return f


def rod(a, b, r, edge=0.002, r2=None):
    """A cylinder or cone with flat ends and rounded edges."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    long = np.linalg.norm(b - a)
    way = (b - a) / long
    r2 = r if r2 is None else r2

    def f(p):
        t = (p - a) @ way
        away = np.linalg.norm(p - a - t[:, None] * way, axis=1)
        d = np.stack([away - (r + (r2 - r) * np.clip(t / long, 0, 1)) + edge, np.abs(t - long / 2) - long / 2 + edge], 1)
        return np.linalg.norm(np.maximum(d, 0), axis=1) + np.minimum(d.max(1), 0) - edge
    return f


def frame(x, y):
    """Axes from the way X points and roughly where Y does, as rows."""
    x = unit(x)
    z = unit(np.cross(x, y))
    return np.stack([x, np.cross(z, x), z])


def box(at, size, edge=0.004, axes=np.eye(3)):
    half = np.asarray(size, float) / 2 - edge

    def f(p):
        q = np.abs((p - np.asarray(at)) @ np.asarray(axes).T) - half
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - edge
    return f


def ring(at, axis, big, small):
    axis = unit(axis)

    def f(p):
        q = p - np.asarray(at)
        h = q @ axis
        return np.hypot(np.linalg.norm(q - h[:, None] * axis, axis=1) - big, h) - small
    return f


def egg(at, size, axes=np.eye(3)):
    size = np.asarray(size, float)

    def f(p):
        q = (p - np.asarray(at)) @ np.asarray(axes).T
        a, b = np.linalg.norm(q / size, axis=1), np.linalg.norm(q / size ** 2, axis=1)
        return a * (a - 1) / np.maximum(b, 1e-9)
    return f


def join(*shapes, soft=0.0):
    def f(p):
        d = shapes[0](p)
        for s in shapes[1:]:
            e = s(p)
            if soft:
                h = np.clip(0.5 + 0.5 * (e - d) / soft, 0, 1)
                d = e + (d - e) * h - soft * h * (1 - h)
            else:
                d = np.minimum(d, e)
        return d
    return f


def cut(shape, *others, soft=0.0):
    def f(p):
        d = shape(p)
        for s in others:
            e = -s(p)
            h = np.clip(0.5 - 0.5 * (e - d) / soft, 0, 1) if soft else 0
            d = e + (d - e) * h + soft * h * (1 - h) if soft else np.maximum(d, e)
        return d
    return f


def both(a, b, soft=0.0):
    return cut(a, lambda p: -b(p), soft=soft)


def shell(shape, thick):
    return lambda p: np.abs(shape(p)) - thick / 2


def grown(shape, by):
    return lambda p: shape(p) - by


def carve(shape, low, high, step=0.003, keep=0.25, blur=0.0):
    """The surface of a shape inside a box, as points, faces and normals."""
    low, high = np.asarray(low, float), np.asarray(high, float)
    axes = [np.arange(a, b + step, step) for a, b in zip(low, high)]
    grid = np.empty((len(axes[0]), len(axes[1]), len(axes[2])), np.float32)
    yz = np.stack(np.meshgrid(axes[1], axes[2], indexing="ij"), -1).reshape(-1, 2)
    for i, x in enumerate(axes[0]):
        grid[i] = shape(np.column_stack([np.full(len(yz), x), yz])).reshape(grid.shape[1:])
    if blur:
        grid = gaussian_filter(grid, blur / step)
    points, faces, _, _ = marching_cubes(grid, 0.0, spacing=(step,) * 3)
    points, faces = (points + low).astype(np.float32), faces[:, ::-1]
    if keep < 1:
        points, faces = fast_simplification.simplify(points, faces.astype(np.int32), 1 - keep, agg=4)
    points = points.astype(float)
    e = step * 0.35
    n = np.stack([shape(points + d) - shape(points - d) for d in np.eye(3) * e], 1)
    n = unit(n)
    # The order of the corners decides which side is seen.
    a, b, c = (points[faces[:, k]] for k in range(3))
    if (np.einsum("ij,ij->i", np.cross(b - a, c - a), n[faces[:, 0]]) > 0).mean() < 0.5:
        faces = faces[:, ::-1]
    if blur:
        n = normals(points, faces)
    return points, faces, n


# --- Lines

def curve(points, count, ends=None):
    """A smooth line through points, evenly spaced (Catmull-Rom, centripetal)."""
    p = np.asarray(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        t = [0.0]
        for k in range(3):
            t.append(t[-1] + max(np.linalg.norm(p[i + k] - p[i + k - 1]), 1e-6) ** 0.5)
        s = np.linspace(t[1], t[2], 40, endpoint=i == len(p) - 3)[:, None]
        mix = lambda a, b, ta, tb: ((tb - s) * a + (s - ta) * b) / (tb - ta)
        a1, a2, a3 = mix(p[i - 1], p[i], t[0], t[1]), mix(p[i], p[i + 1], t[1], t[2]), mix(p[i + 1], p[i + 2], t[2], t[3])
        out.append(mix(mix(a1, a2, t[0], t[2]), mix(a2, a3, t[1], t[3]), t[1], t[2]))
    line = np.vstack(out)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    return np.stack([np.interp(np.linspace(0, far[-1], count), far, line[:, k]) for k in range(3)], 1)


def carried(line, up):
    """Axes that travel along a line without twisting."""
    along = unit(np.gradient(line, axis=0))
    side = unit(np.cross(along[0], up))
    sides = [side]
    for t in along[1:]:
        side = unit(side - (side @ t) * t)
        sides.append(side)
    sides = np.array(sides)
    return along, sides, np.cross(sides, along)


def tube(line, radius, around=20, up=(0, 0, 1), caps=True):
    """A pipe. `radius` is a number or one for each point of the line. Also gives how far along each point is."""
    line = np.asarray(line, float)
    r = np.broadcast_to(radius, len(line)).astype(float)
    along, a, b = carried(line, up)
    turn = np.linspace(0, 2 * np.pi, around, endpoint=False)
    ringed = a[:, None] * np.cos(turn)[None, :, None] + b[:, None] * np.sin(turn)[None, :, None]
    points = (line[:, None] + ringed * r[:, None, None]).reshape(-1, 3)
    far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    slope = np.gradient(r, far)
    n = unit(ringed - slope[:, None, None] * along[:, None]).reshape(-1, 3)
    i, j = np.meshgrid(np.arange(len(line) - 1), np.arange(around), indexing="ij")
    i, j, k = i.ravel(), j.ravel(), ((j + 1) % around).ravel()
    faces = split_quads(np.stack([i * around + j, (i + 1) * around + j, (i + 1) * around + k, i * around + k], 1))
    t = np.repeat(far / far[-1], around)
    if caps:
        for end, sign in ((0, -1), (len(line) - 1, 1)):
            base = len(points)
            edge = points[end * around:(end + 1) * around]
            points = np.vstack([points, edge, line[end]])
            n = np.vstack([n, np.tile(along[end] * sign, (around + 1, 1))])
            t = np.r_[t, np.full(around + 1, float(end > 0))]
            m = np.arange(around)
            fan = np.stack([base + m, base + (m + 1) % around, np.full(around, base + around)], 1)
            faces = np.vstack([faces, fan])
    return fixed(points, faces, n) + (t,)


def fixed(points, faces, n):
    """Turns every triangle so that its front is where its normals point."""
    a, b, c = (points[faces[:, k]] for k in range(3))
    wrong = np.einsum("ij,ij->i", np.cross(b - a, c - a), n[faces].sum(1)) < 0
    faces = faces.copy()
    faces[wrong] = faces[wrong][:, ::-1]
    return points, faces, n


def spun(profile, at, axis, around=48):
    """A turned part: (distance along, radius) pairs around an axis from `at`. Repeat a pair for a sharp edge."""
    profile = np.asarray(profile, float)
    axis = unit(axis)
    side = unit(np.cross(axis, [0.3, 0.2, 0.9]))
    other = np.cross(axis, side)
    turn = np.linspace(0, 2 * np.pi, around + 1)
    way = np.cos(turn)[:, None] * side + np.sin(turn)[:, None] * other
    points, n, faces = [], [], []
    base = 0
    for (h0, r0), (h1, r1) in zip(profile[:-1], profile[1:]):
        if abs(h0 - h1) + abs(r0 - r1) < 1e-9:
            continue
        slope = unit(np.array([-(r1 - r0), h1 - h0]))
        for h, r in ((h0, r0), (h1, r1)):
            points.append(np.asarray(at) + axis * h + way * r)
            n.append(unit(axis * slope[0] + way * slope[1]))
        m = np.arange(around)
        faces += [np.stack([base + m, base + m + 1, base + around + 1 + m + 1], 1), np.stack([base + m, base + around + 2 + m, base + around + 1 + m], 1)]
        base += 2 * (around + 1)
    points, n, faces = np.vstack(points), np.vstack(n), np.vstack(faces)
    # Gentle corners share a normal, so only real edges look sharp.
    key = np.round(points / 1e-5).astype(np.int64)
    _, back = np.unique(key, axis=0, return_inverse=True)
    back = back.ravel()
    total = np.zeros((back.max() + 1, 3))
    np.add.at(total, back, n)
    mean = unit(total)[back]
    n = np.where((np.einsum("ij,ij->i", mean, n) > 0.86)[:, None], mean, n)
    return fixed(points, faces, n)


def arc(h, r, big, start, stop, steps=8):
    """Points of a profile on a circle around (h, r), in degrees from the axis."""
    a = np.radians(np.linspace(start, stop, steps))
    return [(h + big * np.cos(t), r + big * np.sin(t)) for t in a]


def ribbon(line, out, width, thick):
    """Webbing along a line, lying flat against what `out` points away from."""
    along = unit(np.gradient(line, axis=0))
    out = unit(out - np.einsum("ij,ij->i", out, along)[:, None] * along)
    side = np.cross(along, out)
    w, h = width / 2, thick / 2
    shape = [(-w, -h), (-w, h * .5), (-w + h * .8, h), (w - h * .8, h), (w, h * .5), (w, -h)]
    rows = np.stack([line + side * a + out * b for a, b in shape], 1)
    k = len(shape)
    points = rows.reshape(-1, 3)
    i, j = np.meshgrid(np.arange(len(line) - 1), np.arange(k), indexing="ij")
    i, j, m = i.ravel(), j.ravel(), ((j + 1) % k).ravel()
    faces = split_quads(np.stack([i * k + j, i * k + m, (i + 1) * k + m, (i + 1) * k + j], 1))
    n = normals(points, faces)
    middle = np.repeat(line, k, 0)
    if np.einsum("ij,ij->i", n, points - middle).mean() < 0:
        faces, n = faces[:, ::-1], -n
    t = np.repeat(np.linspace(0, 1, len(line)), k)
    return points, faces, n, t


# --- Shade

@numba.njit(parallel=True, cache=True)
def _march(solid, starts, ways, normals_, step, steps, low, cell):
    shade = np.zeros(len(starts))
    for i in numba.prange(len(starts)):
        total, seen = 0.0, 0.0
        for d in range(len(ways)):
            c = (ways[d] * normals_[i]).sum()
            if c < 0.08:
                continue
            total += c
            free = 1.0
            for s in range(steps):
                p = (starts[i] + ways[d] * (step * (s + 1)) - low) / cell
                a, b, e = int(p[0]), int(p[1]), int(p[2])
                if a < 0 or b < 0 or e < 0 or a >= solid.shape[0] or b >= solid.shape[1] or e >= solid.shape[2]:
                    break
                if solid[a, b, e]:
                    free = (s / steps) ** 1.0
                    break
            seen += c * free
        shade[i] = seen / total if total > 0 else 1.0
    return shade


def shade(points, n, tris, cell=0.007, reach=0.16, rays=96):
    """How open each point is to the light around it, from 0 to 1. `tris` are the corners of all that blocks it."""
    low, high = tris.reshape(-1, 3).min(0) - 3 * cell, tris.reshape(-1, 3).max(0) + 3 * cell
    solid = np.zeros(np.ceil((high - low) / cell).astype(int) + 1, bool)
    long = np.linalg.norm(tris - np.roll(tris, 1, 1), axis=2).max(1)
    for fine in (4, 8, 24, 80):
        lower = {4: 0, 8: 4, 24: 8, 80: 24}[fine]
        some = tris[(long > lower * cell * .7) & (long <= fine * cell * .7)]
        if len(some) == 0:
            continue
        u, v = np.meshgrid(np.linspace(0, 1, fine + 1), np.linspace(0, 1, fine + 1))
        ok = u + v <= 1.0001
        for a, b in zip(u[ok], v[ok]):
            p = some[:, 0] + a * (some[:, 1] - some[:, 0]) + b * (some[:, 2] - some[:, 0])
            solid[tuple(((p - low) / cell).astype(int).T)] = True
    k = np.arange(rays) + 0.5
    up, turn = 1 - 2 * k / rays, np.pi * (1 + 5 ** 0.5) * k
    ways = np.stack([np.sqrt(1 - up ** 2) * np.cos(turn), up, np.sqrt(1 - up ** 2) * np.sin(turn)], 1)
    step = cell * 0.9
    return _march(solid, points + n * cell * 1.9, ways, n, step, int(reach / step), low, cell)
