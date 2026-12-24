"""Piso de cimento queimado de 4 x 4 m, manchado e trincado."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-2.0, -0.01, -2.0), (2.0, 0.12, 2.0)
GRID, TRIS, SIZE, TEXEL = 0.030, 300, 1024, 0.018
CHAO = (np.arange(-2, 2.1, 1.0), np.arange(-2, 2.1, 1.0))
FINE, EDGE, AO_STEPS = 0.0025, 0.012, (0.012, 0.04, 0.10, 0.25)
CONCRETE = 0


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    d = box(P, (0, 0.04, 0), (2.1, 0.06, 2.1))
    if detail:
        line = np.minimum(np.abs(((x / 1.0) % 1) - 0.5), np.abs(((z / 1.0) % 1) - 0.5))
        # A trinca só aparece em manchas, senão vira um risco sem fim (parece minhoca).
        crack = np.abs(noise(P, 1.6, 5) + 0.35 * noise(P, 6, 6) - 0.70) + 0.03 * smooth(0.66, 0.56, noise(P, 0.8, 11))
        d = d + 0.006 * smooth(0.007, 0.003, line) + 0.007 * smooth(0.012, 0.003, crack) + (emenda(P, 8, 4, 4) - 0.5) * 0.006
    b.add(d.astype(F), CONCRETE)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {CONCRETE: ('concreto', (0.145, 0.130, 0.108), (0.300, 0.275, 0.235), {})}, poeira=0.35, barro=0.0)
