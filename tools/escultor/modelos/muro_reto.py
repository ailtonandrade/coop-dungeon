"""Muro de tijolo, módulo de 2 x 3 m."""
from tijolo import *

HALF = (1.02, 0.095)
LO, HI = (-1.0, 0.0, -0.13), (1.0, 3.0, 0.13)
ENCAIXE = (0, 1)
GRID, TRIS, SIZE, TEXEL = 0.022, 500, 1024, 0.014
FINE, EDGE, AO_STEPS = 0.0022, 0.010, (0.012, 0.04, 0.10, 0.25)


def shape(P, detail):
    return parede(P, detail, HALF, reboco=0.45)


def paint(P, N, mat, ao, curv):
    return pintura(P, N, mat, ao, curv)
