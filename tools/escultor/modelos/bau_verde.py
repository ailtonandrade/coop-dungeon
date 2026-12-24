"""Baú de saque: caixa de ferramentas verde-oliva trancada no cadeado."""
from bau import *

HALF = 0.310
LO, HI = (-HALF - 0.05, -0.01, -0.26), (HALF + 0.05, 0.43, 0.27)
GRID, TRIS, SIZE, TEXEL = 0.0062, 1500, 1024, 0.007
FINE, EDGE, AO_STEPS = 0.0008, 0.004, (0.006, 0.018, 0.045, 0.10)


def shape(P, detail):
    return forma(P, detail, HALF)


def paint(P, N, mat, ao, curv):
    return pintura(P, N, mat, ao, curv, (0.060, 0.085, 0.030), (0.135, 0.165, 0.070))
