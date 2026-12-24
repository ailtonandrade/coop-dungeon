"""Dois sacos encostados, um caído."""
import numpy as np
from formas import *
from materiais import pintar
from saco import saco

LO, HI = (-0.54, -0.01, -0.33), (0.50, 0.58, 0.33)
GRID, TRIS, SIZE, TEXEL = 0.012, 1500, 1024, 0.006
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.01, 0.03, 0.07, 0.16)
BAG, TIE = range(2)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    b.add(np.maximum(saco(P, (-0.20, 0, 0.0), 0.235, 0.52, detail, 5), 0.002 - y).astype(F), BAG)
    fallen = rot(P, (0.10, 0.17, 0.03), 'z', 72)
    b.add(np.maximum(saco(fallen, (0, -0.10, 0), 0.195, 0.46, detail, 9), 0.002 - y).astype(F), BAG)
    b.add(ring(P, (-0.196, 0.422, 0.002), 'y', 0.040, 0.007), TIE)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {BAG: ('lixo', (0.0095, 0.0098, 0.0105), (0.050, 0.052, 0.056), {'sujeira': 0.7}), TIE: ('plastico', (0.28, 0.05, 0.03), (0.42, 0.10, 0.06), {})}, poeira=0.35, barro=0.12)
