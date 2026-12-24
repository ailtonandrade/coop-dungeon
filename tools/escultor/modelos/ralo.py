"""Ralo de calçada de ferro fundido, entupido de barro."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.31, -0.01, -0.31), (0.31, 0.05, 0.31)
GRID, TRIS, SIZE, TEXEL = 0.0075, 700, 512, 0.012
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.008, 0.025, 0.06, 0.14)
IRON, MUD = range(2)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    d = box(P, (0, 0.012, 0), (0.292, 0.022, 0.292), 0.006)
    hole = np.maximum(np.abs(((x / 0.062) % 1) - 0.5) * 0.062 - 0.014, np.maximum(np.abs(np.abs(z) - 0.125) - 0.100, np.abs(x) - 0.245))
    d = np.maximum(d, -hole)
    if detail:
        d = d + (fbm(P, 60, 3, 4) - 0.5) * 0.004
    b.add(d.astype(F), IRON)
    b.add((box(P, (0, 0.004, 0), (0.27, 0.010, 0.27)) + (fbm(P, 14, 4, 6) - 0.5) * 0.02).astype(F), MUD)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {IRON: ('ferro', (0.045, 0.042, 0.040), (0.170, 0.160, 0.148), {'ferrugem': 0.8}), MUD: ('concreto', (0.030, 0.024, 0.018), (0.085, 0.067, 0.048), {})}, barro=0.0)
