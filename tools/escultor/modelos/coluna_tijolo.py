"""Coluna de tijolo à vista."""
from tijolo import *

HALF = (0.255, 0.350)
LO, HI = (-0.31, 0.0, -0.40), (0.31, 3.0, 0.40)
ENCAIXE = (1,)
GRID, TRIS, SIZE, TEXEL = 0.018, 420, 1024, 0.010
FINE, EDGE, AO_STEPS = 0.0022, 0.010, (0.012, 0.04, 0.10, 0.25)


def shape(P, detail):
    return parede(P, detail, HALF)


def paint(P, N, mat, ao, curv):
    return pintura(P, N, mat, ao, curv)
