"""Cone de trânsito encardido, com faixa refletiva."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.28, -0.01, -0.28), (0.28, 0.70, 0.28)
GRID, TRIS, SIZE, TEXEL = 0.009, 500, 512, 0.008
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.01, 0.03, 0.07, 0.16)
ORANGE, WHITE, BASE = range(3)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    Q = P.copy()
    Q[:, 0] += 0.035 * smooth(0.25, 0.68, y)
    base = box(P, (0, 0.022, 0), (0.245, 0.022, 0.245), 0.018)
    b.add(base, BASE)
    cone = tube(Q, (0, 0.03, 0), (0, 0.67, 0), 0.165, 0.030, 0.008)
    cone = np.maximum(cone, -tube(Q, (0, 0.5, 0), (0, 0.72, 0), 0.040, 0.016))
    if detail:
        cone = cone + (fbm(P, 30, 3, 2) - 0.5) * 0.003 + 0.0015 * (np.abs(np.abs(y - 0.40) - 0.075) < 0.002)
    b.add(cone.astype(F), ORANGE, 0.012)
    b.m = np.where((b.m == ORANGE) & (np.abs(y - 0.40) < 0.075), WHITE, b.m).astype(np.int8)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {ORANGE: ('plastico', (0.300, 0.060, 0.014), (0.540, 0.150, 0.045), {}), WHITE: ('plastico', (0.30, 0.29, 0.27), (0.52, 0.51, 0.48), {}),
        BASE: ('borracha', (0.022, 0.021, 0.020), (0.075, 0.070, 0.065), {})}, barro=0.14)
