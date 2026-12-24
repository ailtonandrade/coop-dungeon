"""Cavalete baixo de uma tábua."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.81, -0.01, -0.42), (0.81, 0.83, 0.42)
GRID, TRIS, SIZE, TEXEL = 0.010, 600, 1024, 0.012
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.01, 0.03, 0.07, 0.16)
WHITE, ORANGE, LEG = range(3)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    M = mirror(P)
    for s in (-1, 1):
        b.add(box(rot(M, (0.66, 0.40, s * 0.19), 'x', s * -24), (0, 0, 0), (0.026, 0.42, 0.017), 0.004), LEG)
    b.add(box(M, (0.66, 0.020, 0), (0.030, 0.018, 0.375), 0.004), LEG)
    plank = box(P, (0, 0.68, 0.038), (0.765, 0.095, 0.0135), 0.004) + (noise(P, 3, 2) - 0.5) * 0.005
    if detail:
        plank = plank + (fbm(P, (5, 60, 60), 3, 3) - 0.5) * 0.003
    b.add(plank.astype(F), WHITE)
    stripe = ((x + y * 0.9) / 0.21) % 1 < 0.5
    b.m = np.where((b.m == WHITE) & stripe, ORANGE, b.m).astype(np.int8)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {WHITE: ('tinta', (0.30, 0.29, 0.265), (0.50, 0.485, 0.45), {'ferrugem': 0.55}), ORANGE: ('tinta', (0.300, 0.065, 0.016), (0.520, 0.150, 0.045), {'ferrugem': 0.50}),
        LEG: ('ferro', (0.13, 0.125, 0.12), (0.27, 0.26, 0.24), {'ferrugem': 0.75})}, barro=0.25)
