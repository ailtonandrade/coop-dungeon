"""Canteiro de concreto rachado, só terra seca e bituca."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-1.02, -0.01, -1.02), (1.02, 0.63, 1.02)
GRID, TRIS, SIZE, TEXEL = 0.019, 700, 1024, 0.018
FINE, EDGE, AO_STEPS = 0.002, 0.010, (0.012, 0.04, 0.10, 0.25)
CONCRETE, EARTH = range(2)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    corner = (np.abs(x) + np.abs(z)) * 0.7071 - 1.24
    body = np.maximum(box(P, (0, 0.27, 0), (0.95, 0.28, 0.95), 0.03), corner + 0.06)
    rim = np.maximum(box(P, (0, 0.525, 0), (1.0, 0.075, 1.0), 0.025), corner)
    tub = smin(body, rim, 0.02)
    tub = np.maximum(tub, -np.maximum(box(P, (0, 0.62, 0), (0.80, 0.22, 0.80), 0.02), corner + 0.24))
    if detail:
        crack = np.abs(x - 0.35 + (fbm(P, 3.5, 4, 3) - 0.5) * 0.5)
        tub = tub + 0.018 * smooth(0.010, 0.002, crack) * (z > 0) + (fbm(P, 16, 4, 4) - 0.5) * 0.012 + 0.03 * smooth(0.68, 0.8, noise(P, 5, 8)) * (y > 0.5)
    b.add(tub.astype(F), CONCRETE)
    soil = np.maximum(np.maximum(np.abs(x), np.abs(z)) - 0.83, y - 0.50 - (fbm(P, 3, 4, 6) - 0.5) * 0.12 - 0.05 * smooth(0.7, 0.0, np.hypot(x, z)))
    b.add((np.maximum(soil, 0.3 - y) + ((fbm(P, 26, 3, 7) - 0.5) * 0.03 if detail else 0)).astype(F), EARTH)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {CONCRETE: ('concreto', (0.140, 0.134, 0.124), (0.320, 0.306, 0.280), {}), EARTH: ('concreto', (0.060, 0.042, 0.027), (0.165, 0.120, 0.080), {})}, barro=0.25)
