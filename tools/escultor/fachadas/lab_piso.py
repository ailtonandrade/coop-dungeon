"""Piso de laboratório: placas vinílicas gastas, ralo, trilho de carrinho e marca de arrasto. 8 x 8 m deitado."""
from fachadas.base import *

HIGH = 8.0


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    col, row = np.floor(x / 0.5) % 16, np.floor(y / 0.5) % 16
    name = np.modf(np.abs(np.sin(col * 12.9 + row * 78.2) * 4375.8))[0]
    seam = np.minimum(np.minimum(x % 0.5, 0.5 - x % 0.5), np.minimum(y % 0.5, 0.5 - y % 0.5))
    tile = z + 0.006 * smooth(0.006, 0.002, seam) - 0.003 * name
    if detail:
        tile = tile + (fbm(volta(P), 8, 4, 4) - 0.5) * 0.004
    b.add(np.where(name > 0.95, 1.0, tile).astype(F), PLASTER)
    b.add((z + 0.014 + (noise(P, 14, 3) - 0.5) * 0.006).astype(F), TRIM)
    return b.done()


def paint(P, N, mat, ao, curv):
    color, rough, metal = pintura(P, N, mat, ao, curv, ((0.200, 0.215, 0.200), (0.330, 0.345, 0.320)))
    col, row = np.floor(P[:, 0] / 0.5), np.floor(P[:, 1] / 0.5)
    dark = ((col + row) % 2 == 0) & (mat == PLASTER)
    color[dark] *= 0.62
    tall = 2 * np.pi / 8.0
    ring8 = np.stack([1.27 * np.cos(P[:, 0] * tall), 1.27 * np.sin(P[:, 0] * tall) + 1.27 * np.cos(P[:, 1] * tall) * 2, 1.27 * np.sin(P[:, 1] * tall) * 2], 1).astype(F)
    dirt = smooth(0.42, 0.66, fbm(ring8, 3.1, 6, 9))
    rough = np.where(mat == PLASTER, 0.34 + 0.55 * dirt, rough)
    return mix(color, v(0.055, 0.046, 0.034), dirt * 0.55), rough, metal * 0
