"""Três pneus empilhados de qualquer jeito."""
import numpy as np
from formas import *
from materiais import pintar
from pneu import pneu

LO, HI = (-0.37, -0.01, -0.33), (0.35, 0.63, 0.33)
GRID, TRIS, SIZE, TEXEL = 0.010, 1500, 1024, 0.006
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.01, 0.03, 0.07, 0.16)
TIRE = 0


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    b.add(pneu(P, (0.0, 0.094, 0.0), detail), TIRE)
    b.add(pneu(P, (-0.055, 0.284, 0.020), detail, (0, 1)), TIRE)
    b.add(pneu(P, (0.030, 0.480, -0.025), detail, (3, -3)), TIRE)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {TIRE: ('borracha', (0.018, 0.0175, 0.017), (0.070, 0.066, 0.061), {})})
