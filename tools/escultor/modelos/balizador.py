"""Balizador de calçada em ferro fundido, torto e ralado."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.14, -0.01, -0.14), (0.14, 0.92, 0.14)
GRID, TRIS, SIZE, TEXEL = 0.0085, 520, 512, 0.007
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.008, 0.025, 0.06, 0.14)
IRON, BAND = range(2)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    Q = P.copy()
    Q[:, 0] -= 0.035 * (y / 0.9) ** 2
    d = tube(Q, (0, 0.05, 0), (0, 0.76, 0), 0.066, 0.056, 0.01)
    d = smin(d, tube(Q, (0, 0.0, 0), (0, 0.07, 0), 0.105, 0.090, 0.012), 0.015)
    d = smin(d, tube(Q, (0, 0.745, 0), (0, 0.785, 0), 0.074, r=0.012), 0.008)
    d = smin(d, ellipsoid(Q, (0, 0.80, 0), (0.062, 0.088, 0.062)), 0.012)
    if detail:
        d = d + (fbm(P, 40, 3, 4) - 0.5) * 0.005
    b.add(d.astype(F), IRON)
    b.m = np.where(np.abs(y - 0.62) < 0.05, BAND, b.m).astype(np.int8)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {IRON: ('tinta', (0.022, 0.023, 0.022), (0.070, 0.070, 0.064), {'ferrugem': 0.8}), BAND: ('tinta', (0.32, 0.30, 0.24), (0.50, 0.47, 0.39), {'ferrugem': 0.7})}, barro=0.25)
