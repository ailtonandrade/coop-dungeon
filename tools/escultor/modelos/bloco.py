"""Bloco de concreto de dois furos, com cantos quebrados."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.24, -0.01, -0.12), (0.24, 0.24, 0.12)
GRID, TRIS, SIZE, TEXEL = 0.006, 420, 512, 0.006
FINE, EDGE, AO_STEPS = 0.0008, 0.004, (0.005, 0.015, 0.035, 0.08)
CONCRETE = 0


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    d = box(P, (0, 0.113, 0), (0.222, 0.113, 0.102), 0.006)
    for at in (-0.103, 0.103):
        d = smax(d, -box(P, (at, 0.113, 0), (0.073, 0.2, 0.064), 0.016), 0.004)
    chip = (noise(P, 26, 3) - 0.5) * 0.045
    for c, r in (((0.222, 0.226, 0.10), 0.040), ((-0.222, 0.226, -0.10), 0.055), ((-0.22, 0.0, 0.10), 0.034)):
        d = np.maximum(d, r - np.linalg.norm(P - v(*c), axis=1) + chip)
    if detail:
        d = d + (fbm(P, 90, 3, 5) - 0.5) * 0.006 + 0.004 * smooth(0.66, 0.74, noise(P, 170, 8))
    b.add(d.astype(F), CONCRETE)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {CONCRETE: ('concreto', (0.150, 0.143, 0.132), (0.345, 0.330, 0.305), {})}, barro=0.10)
