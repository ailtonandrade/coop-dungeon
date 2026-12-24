"""Coluna de tijolo com reboco pela metade."""
from tijolo import *

HALF = (0.300, 0.293)
LO, HI = (-0.35, 0.0, -0.35), (0.35, 3.0, 0.35)
ENCAIXE = (1,)
GRID, TRIS, SIZE, TEXEL = 0.018, 420, 1024, 0.010
FINE, EDGE, AO_STEPS = 0.0022, 0.010, (0.012, 0.04, 0.10, 0.25)


def shape(P, detail):
    return parede(P, detail, HALF, reboco=0.55, seed=3)


def paint(P, N, mat, ao, curv):
    return pintura(P, N, mat, ao, curv)
