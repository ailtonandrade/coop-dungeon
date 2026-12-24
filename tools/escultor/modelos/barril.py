"""Tambor de óleo amassado, tinta comida e ferrugem subindo do fundo."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.37, -0.02, -0.37), (0.37, 1.17, 0.37)
GRID, TRIS, SIZE, TEXEL = 0.011, 900, 1024, 0.008
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.01, 0.03, 0.07, 0.16)
PAINT, STEEL = range(2)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    Q = P.copy()
    dent = smooth(0.42, 0.0, np.linalg.norm(P - v(0.34, 0.62, 0.16), axis=1)) * 0.075 + smooth(0.30, 0.0, np.linalg.norm(P - v(-0.25, 0.86, -0.28), axis=1)) * 0.045
    drum = tube(Q, (0, 0.008, 0), (0, 1.125, 0), 0.318, r=0.012) + dent + (noise(P, 4, 2) - 0.5) * 0.012
    for at in (0.39, 0.74):
        drum = smin(drum, ring(Q, (0, at, 0), 'y', 0.314, 0.017) + dent, 0.014)
    ray = np.hypot(x, z)
    drum = np.maximum(drum, -np.maximum(ray - 0.290, 1.105 - y))
    for at in (0.018, 1.128):
        drum = smin(drum, ring(Q, (0, at, 0), 'y', 0.320, 0.014) + dent * 0.4, 0.005)
    if detail:
        drum = drum + (fbm(P, 30, 3, 4) - 0.5) * 0.004 + 0.003 * smooth(0.004, 0.001, np.abs(np.arctan2(z, x) - 2.2) * ray) * (ray > 0.29)
    b.add(drum.astype(F), PAINT)
    b.add(tube(P, (0.18, 1.10, 0.08), (0.18, 1.126, 0.08), 0.034, r=0.006), STEEL, 0.004)
    b.add(tube(P, (-0.20, 1.10, -0.06), (-0.20, 1.122, -0.06), 0.018, r=0.004), STEEL, 0.004)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {PAINT: ('tinta', (0.050, 0.105, 0.120), (0.120, 0.190, 0.200), {'ferrugem': 1.05}),
        STEEL: ('ferro', (0.16, 0.15, 0.14), (0.30, 0.29, 0.27), {})})
