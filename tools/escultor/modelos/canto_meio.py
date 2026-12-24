"""Canto de prédio, parte do meio."""
from tijolo import *

HALF = (0.565, 0.565)
LO, HI = (-0.64, 0.0, -0.64), (0.64, 3.0, 0.64)
ENCAIXE = (1,)
GRID, TRIS, SIZE, TEXEL = 0.026, 500, 1024, 0.017
FINE, EDGE, AO_STEPS = 0.0022, 0.010, (0.012, 0.04, 0.10, 0.25)


def shape(P, detail):
    return parede(P, detail, HALF, reboco=0.50, seed=6)


def paint(P, N, mat, ao, curv):
    return pintura(P, N, mat, ao, curv)
