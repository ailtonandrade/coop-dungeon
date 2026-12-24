"""Sofá de três lugares rasgado, com espuma aparecendo, calçado em blocos."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-1.55, -0.01, -0.82), (1.55, 1.28, 0.62)
GRID, TRIS, SIZE, TEXEL = 0.018, 2200, 1024, 0.02
FINE, EDGE, AO_STEPS = 0.0018, 0.01, (0.015, 0.045, 0.1, 0.22)
CLOTH, FOAM, BLOCK, WOOD = range(4)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    sag = lambda cx: 0.035 * smooth(0.40, 0.0, np.hypot(x - cx, z - 0.05))
    b.add(box(P, (0, 0.36, -0.08), (1.24, 0.135, 0.50), 0.03), CLOTH)
    b.add(box(rot(P, (0, 0.72, -0.56), 'x', -10), (0, 0, 0), (1.24, 0.42, 0.11), 0.07), CLOTH, 0.02)
    M = mirror(P)
    arm = smin(box(M, (1.31, 0.47, -0.06), (0.105, 0.25, 0.52), 0.05), capsule(M, (1.32, 0.72, -0.52), (1.32, 0.72, 0.42), 0.125), 0.04)
    b.add(arm.astype(F), CLOTH, 0.02)
    for i, cx in enumerate((-0.79, 0.0, 0.79)):
        seat = box(rot(P, (cx, 0.555, 0.03), 'z', (1.5, -2.0, 0.5)[i]), (0, 0, 0), (0.385, 0.090, 0.42), 0.075) + sag(cx)
        b.add(seat.astype(F), CLOTH)
        back = box(rot(P, (cx, 0.90, -0.40), 'x', (-14, -11, -17)[i]), (0, 0, 0), (0.380, 0.275, 0.095), 0.085) + (noise(P, 4, i) - 0.5) * 0.03
        b.add(back.astype(F), CLOTH)
    if detail:
        fold = 1 - np.abs(2 * noise(P + (noise(P, 5, 8)[:, None] - 0.5) * 0.2, 11, 4) - 1)
        b.d = (b.d - 0.008 * fold ** 2).astype(F)
    tear = noise(P, 3.2, 12) + (noise(P, 26, 6) - 0.5) * 0.16
    hole = smooth(0.80, 0.83, tear) * (b.m == CLOTH)
    b.d = (b.d + 0.012 * hole).astype(F)
    b.m = np.where(hole > 0.4, FOAM, b.m).astype(np.int8)
    for bx in (-1.05, 1.05):
        for bz in (-0.42, 0.26):
            b.add(box(rot(P, (bx, 0.112, bz), 'y', bx * 6 + bz * 9), (0, 0, 0), (0.19, 0.112, 0.095), 0.01), BLOCK)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {CLOTH: ('pano', (0.120, 0.070, 0.040), (0.270, 0.170, 0.095), {}), FOAM: ('pano', (0.36, 0.25, 0.10), (0.56, 0.43, 0.21), {}),
        BLOCK: ('concreto', (0.15, 0.143, 0.132), (0.345, 0.33, 0.305), {}), WOOD: ('madeira', (0.09, 0.05, 0.03), (0.25, 0.16, 0.1), {})}, barro=0.25)
