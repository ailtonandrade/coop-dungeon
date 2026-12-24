"""Cavalete de obra com três tábuas listradas."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.81, -0.01, -0.47), (0.81, 1.13, 0.47)
GRID, TRIS, SIZE, TEXEL = 0.010, 700, 1024, 0.012
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.01, 0.03, 0.07, 0.16)
WHITE, ORANGE, LEG = range(3)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    for side in (-0.52, 0.52):
        b.add(box(P, (side, 0.56, 0), (0.021, 0.55, 0.021), 0.004), LEG)
        b.add(box(P, (side, 0.022, 0), (0.024, 0.021, 0.43), 0.004), LEG)
    for i, at in enumerate((0.40, 0.67, 0.94)):
        Q = rot(P, (0, at, 0.036), 'z', (2.5, -1.0, 0.8)[i])
        plank = box(Q, (0, 0, 0), (0.765, 0.095, 0.0125), 0.004) + (noise(P, 3, i) - 0.5) * 0.004
        if i == 0:
            plank = np.maximum(plank, 0.13 - np.linalg.norm(Q - v(0.78, 0.09, 0), axis=1) + (noise(P, 22, 6) - 0.5) * 0.08)
        if detail:
            plank = plank + (fbm(Q, (5, 60, 60), 3, i) - 0.5) * 0.003
        b.add(plank.astype(F), WHITE)
    stripe = ((x + y * 0.9) / 0.21) % 1 < 0.5
    b.m = np.where((b.m == WHITE) & stripe, ORANGE, b.m).astype(np.int8)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {WHITE: ('tinta', (0.30, 0.29, 0.265), (0.50, 0.485, 0.45), {'ferrugem': 0.55}), ORANGE: ('tinta', (0.300, 0.065, 0.016), (0.520, 0.150, 0.045), {'ferrugem': 0.50}),
        LEG: ('ferro', (0.13, 0.125, 0.12), (0.27, 0.26, 0.24), {'ferrugem': 0.75})}, barro=0.25)
