"""Pneu largado no chão."""
import numpy as np
from formas import *
from materiais import pintar
from pneu import pneu

LO, HI = (-0.31, -0.01, -0.31), (0.31, 0.21, 0.31)
GRID, TRIS, SIZE, TEXEL = 0.008, 700, 512, 0.006
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.01, 0.03, 0.07, 0.16)
TIRE = 0


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    b.add(pneu(P, (0, 0.094, 0), detail), TIRE)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {TIRE: ('borracha', (0.018, 0.0175, 0.017), (0.070, 0.066, 0.061), {})}, barro=0.10)
