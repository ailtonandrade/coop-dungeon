"""Barreira de plástico cheia de água, rachada."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.54, -0.01, -0.19), (0.54, 0.62, 0.19)
GRID, TRIS, SIZE, TEXEL = 0.010, 700, 1024, 0.008
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.01, 0.03, 0.07, 0.16)
BODY = 0


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    d = loft(P, [(0.0, 0, 0, 0.505, 0.160), (0.12, 0, 0, 0.505, 0.158), (0.28, 0, 0, 0.500, 0.088), (0.50, 0, 0, 0.500, 0.070), (0.60, 0, 0, 0.497, 0.058)], axis=1, r=0.035, cap=0.02)
    for at in (-0.25, 0.25):
        d = smax(d, -box(P, (at, 0.0, 0), (0.105, 0.055, 0.4), 0.03), 0.015)
    for at in (-0.34, 0.0, 0.34):
        for s in (-1, 1):
            d = smax(d, -ellipsoid(P, (at, 0.40, s * 0.115), (0.095, 0.145, 0.058)), 0.018)
    d = d + (noise(P, 6, 3) - 0.5) * 0.010
    d = smax(d, -tube(P, (0.33, 0.57, 0), (0.33, 0.70, 0), 0.035), 0.005)
    if detail:
        crack = np.abs(x + 0.12 + (noise(P, 11, 5) - 0.5) * 0.12)
        d = d + 0.006 * smooth(0.004, 0.001, crack) * (y > 0.30) + (fbm(P, 35, 3, 6) - 0.5) * 0.004
    b.add(d.astype(F), BODY)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {BODY: ('plastico', (0.360, 0.115, 0.020), (0.560, 0.245, 0.065), {})}, barro=0.30)
