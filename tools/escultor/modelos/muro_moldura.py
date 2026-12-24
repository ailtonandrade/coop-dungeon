"""Muro de 4 x 3 m com moldura de cimento no alto e o reboco caindo."""
from tijolo import *

HALF = (2.02, 0.085)
LO, HI = (-2.0, 0.0, -0.15), (2.0, 3.0, 0.15)
ENCAIXE = (0, 1)
GRID, TRIS, SIZE, TEXEL = 0.026, 900, 1024, 0.020
FINE, EDGE, AO_STEPS = 0.0022, 0.010, (0.012, 0.04, 0.10, 0.25)


def shape(P, detail):
    return parede(P, detail, HALF, reboco=0.62, seed=2, topo=0.34)


def paint(P, N, mat, ao, curv):
    return pintura(P, N, mat, ao, curv)
