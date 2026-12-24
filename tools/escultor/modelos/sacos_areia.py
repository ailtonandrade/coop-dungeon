"""Trincheira de sacos de areia: três fiadas, 2,6 m de largura."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-1.48, -0.02, -0.42), (1.48, 0.92, 0.42)
GRID, TRIS, SIZE, TEXEL = 0.014, 2600, 1024, 0.016
FINE, EDGE, AO_STEPS = 0.002, 0.009, (0.012, 0.04, 0.09, 0.2)
CLOTH, PALE = range(2)


def shape(P, detail):
    b = Build(P)
    rng = np.random.default_rng(12)
    for row, (count, deep) in enumerate(((5, 2), (4, 2), (4, 1), (2, 1))):
        for k in range(deep):
            for i in range(count):
                if row == 3 and i == 1:
                    continue
                px = (i - (count - 1) / 2) * 0.545 + rng.uniform(-0.03, 0.03) + (-0.45 if row == 3 else 0)
                pz = (k - (deep - 1) / 2) * 0.30 + rng.uniform(-0.03, 0.03)
                R = rot(rot(P, (px, 0.105 + row * 0.190, pz), 'y', rng.uniform(-9, 9)), (0, 0, 0), 'z', rng.uniform(-5, 5))
                q = R / v(0.295, 0.118, 0.185)
                d = (np.sum(np.abs(q) ** 3.2, 1) ** (1 / 3.2) - 1) * 0.118
                d = d + (noise(R, 6, row * 9 + i + k * 40) - 0.5) * 0.035
                knot = box(R, (0.30, 0.0, 0), (0.035, 0.022, 0.075), 0.012)
                d = smin(d, knot, 0.03)
                if detail:
                    d = d + 0.006 * smooth(0.55, 0.8, noise(R, (9, 26, 9), 7))
                b.add((d * 0.8).astype(F), PALE if rng.random() < 0.3 else CLOTH, 0.004)
    b.d = np.maximum(b.d, -P[:, 1]).astype(F)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {CLOTH: ('pano', (0.110, 0.090, 0.058), (0.245, 0.205, 0.140), {}), PALE: ('pano', (0.145, 0.135, 0.110), (0.290, 0.270, 0.220), {})}, barro=0.25)
