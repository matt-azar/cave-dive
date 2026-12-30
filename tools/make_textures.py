"""Generates the seamless limestone and silt textures (needs numpy and pillow).

    python3 tools/make_textures.py

limestone.png / silt.png: normal X, normal Y, height. Scallops are the dish shapes that
flowing water dissolves into cave walls; they come from tiling cellular noise.
"""
import numpy as np
from PIL import Image

N = 1024
rng = np.random.default_rng(4)


def fbm(power, low=1):
    f = np.fft.fftfreq(N) * N
    r = np.hypot(*np.meshgrid(f, f))
    r[r < low] = np.inf
    h = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) / r ** power).real
    return (h - h.mean()) / h.std()


def scallops(cells):
    """Distance to the nearest jittered grid point, tiling."""
    pts = rng.random((cells, cells, 2))
    y, x = np.mgrid[0:N, 0:N] / N * cells
    x = x + 0.22 * fbm(2.0, 3)
    y = y + 0.22 * fbm(2.0, 3)
    best = np.full((N, N), 9.0)
    for dy in (-2, -1, 0, 1, 2):
        for dx in (-2, -1, 0, 1, 2):
            cy, cx = np.floor(y).astype(int) + dy, np.floor(x).astype(int) + dx
            p = pts[cy % cells, cx % cells]
            best = np.minimum(best, np.hypot((cy + p[..., 0] - y) * 1.25, cx + p[..., 1] - x))
    return best


def save(name, h, strength):
    h = (h - h.min()) / (h.max() - h.min())
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * N * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * N * strength
    l = np.sqrt(gx ** 2 + gy ** 2 + 1)
    out = np.dstack([-gx / l * 0.5 + 0.5, -gy / l * 0.5 + 0.5, h])
    Image.fromarray((out * 255).round().astype(np.uint8)).save(f"textures/{name}.png", optimize=True)


pits = np.clip(fbm(1.1, 12) - 1.3, 0, 2)
save("limestone", 1.0 * scallops(9) ** 1.6 + 0.35 * scallops(23) ** 1.5 + 0.10 * fbm(1.7) - 0.16 * pits + 0.012 * fbm(0.8, 40), 0.055)
save("silt", 0.6 * fbm(2.0) + 0.10 * fbm(0.7, 60), 0.03)
