"""Friso de tijolo dentado de 2 m."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-1.0, -0.01, -0.05), (1.0, 0.33, 0.05)
GRID, TRIS, SIZE, TEXEL = 0.010, 700, 512, 0.012
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.008, 0.025, 0.06, 0.14)
BRICK, TRIM = range(2)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    q = ((x / 0.2222) % 1 - 0.5) * 0.2222
    d = box(np.stack([q, y, z], 1), (0, 0.157, -0.004), (0.075, 0.118, 0.026), 0.006)
    if detail:
        d = d + (fbm(P, 45, 3, 4) - 0.5) * 0.007
    b.add(d.astype(F), BRICK)
    for h in (0.022, 0.292):
        b.add((box(P, (0, h, -0.002), (1.1, 0.022, 0.030), 0.005) + (fbm(P, 30, 3, 5) - 0.5) * 0.004).astype(F), TRIM)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {BRICK: ('concreto', (0.115, 0.042, 0.026), (0.270, 0.118, 0.074), {}), TRIM: ('concreto', (0.16, 0.152, 0.138), (0.36, 0.345, 0.312), {})}, barro=0.0)
