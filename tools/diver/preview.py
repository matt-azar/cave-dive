"""Draws meshes on the processor, for a quick look without the graphics card."""
import numba
import numpy as np
from PIL import Image


@numba.njit(cache=True)
def _fill(p, n, c, faces, wide, tall, picture, depth):
    for f in range(len(faces)):
        a, b, d = faces[f]
        ax, ay, bx, by, cx, cy = p[a, 0], p[a, 1], p[b, 0], p[b, 1], p[d, 0], p[d, 1]
        area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
        if area >= 0: # Faces away.
            continue
        for y in range(max(int(min(ay, by, cy)), 0), min(int(max(ay, by, cy)) + 2, tall)):
            for x in range(max(int(min(ax, bx, cx)), 0), min(int(max(ax, bx, cx)) + 2, wide)):
                u = ((bx - x) * (cy - y) - (by - y) * (cx - x)) / area
                v = ((cx - x) * (ay - y) - (cy - y) * (ax - x)) / area
                w = 1 - u - v
                if u < 0 or v < 0 or w < 0:
                    continue
                z = u * p[a, 2] + v * p[b, 2] + w * p[d, 2]
                if z >= depth[y, x]:
                    continue
                depth[y, x] = z
                m = u * n[a] + v * n[b] + w * n[d]
                m /= np.sqrt((m * m).sum()) + 1e-9
                key = max(m[0] * -.45 + m[1] * .65 + m[2] * .61, 0.0)
                rim = max(m[0] * .8 + m[1] * .1 + m[2] * -.1, 0.0)
                shine = max(m[0] * -.25 + m[1] * .36 + m[2] * .9, 0.0) ** 40
                for k in range(3):
                    picture[y, x, k] = (u * c[a, k] + v * c[b, k] + w * c[d, k]) * (.16 + .95 * key + .3 * rim) + .10 * shine
    return picture


def draw(parts, eye, target, up, path, size=(1000, 700), tall=1.2):
    """`parts` are (points, faces, normals, color). Flat view, `tall` meters high."""
    eye, target = np.asarray(eye, float), np.asarray(target, float)
    z = (eye - target) / np.linalg.norm(eye - target)
    x = np.cross(up, z)
    x /= np.linalg.norm(x)
    turn = np.stack([x, np.cross(z, x), z])
    wide, high = size[0] * 2, size[1] * 2
    picture, depth = np.full((high, wide, 3), .30), np.full((high, wide), 1e9)
    for p, f, n, c in parts:
        q = (p - target) @ turn.T
        s = high / tall
        flat = np.stack([q[:, 0] * s + wide / 2, high / 2 - q[:, 1] * s, -q[:, 2]], 1)
        color = np.broadcast_to(np.asarray(c, float), p.shape).copy()
        _fill(flat, n @ turn.T, color, np.asarray(f, np.int64), wide, high, picture, depth)
    picture = np.clip(picture, 0, 1) ** (1 / 2.2) * 255
    Image.fromarray(picture.astype(np.uint8)).resize(size, Image.LANCZOS).save(path)
