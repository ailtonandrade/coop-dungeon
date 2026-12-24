"""Hidrante de ferro, seco há anos."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.28, -0.01, -0.20), (0.28, 0.80, 0.26)
GRID, TRIS, SIZE, TEXEL = 0.008, 1300, 1024, 0.006
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.01, 0.03, 0.07, 0.16)
PAINT, STEEL = range(2)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    d = tube(P, (0, 0.0, 0), (0, 0.040, 0), 0.165, r=0.008)
    d = smin(d, tube(P, (0, 0.03, 0), (0, 0.55, 0), 0.105, 0.100, 0.01), 0.016)
    d = smin(d, tube(P, (0, 0.105, 0), (0, 0.135, 0), 0.140, r=0.008), 0.010)
    d = smin(d, tube(P, (0, 0.520, 0), (0, 0.560, 0), 0.145, r=0.010), 0.010)
    dome = np.maximum(ellipsoid(P, (0, 0.555, 0), (0.118, 0.145, 0.118)), 0.55 - y)
    d = smin(d, dome, 0.010)
    ang = np.arctan2(z, x)
    d = d - 0.008 * smooth(0.10, 0.02, np.abs((ang * 8 / (2 * np.pi)) % 1 - 0.5) * 0.4) * (y > 0.57) * (y < 0.68)
    d = smin(d, tube(P, (0, 0.69, 0), (0, 0.745, 0), 0.030, 0.024, 0.005), 0.012)
    for a, c, r in (((0.0, 0.385, 0), (0.225, 0.385, 0), 0.050), ((0, 0.385, 0), (-0.225, 0.385, 0), 0.050), ((0, 0.360, 0), (0, 0.360, 0.170), 0.066)):
        a, c = v(*a), v(*c)
        u = (c - a) / np.linalg.norm(c - a)
        d = smin(d, tube(P, a, c, r * 0.80, r=0.004), 0.014)
        d = smin(d, tube(P, c - u * 0.045, c, r, r=0.007), 0.006)
        d = smin(d, tube(P, c, c + u * 0.026, r * 0.36, r=0.004), 0.004)
    for i in range(8):
        t = i * np.pi / 4 + 0.2
        d = smin(d, tube(P, (0.145 * np.cos(t), 0.035, 0.145 * np.sin(t)), (0.145 * np.cos(t), 0.058, 0.145 * np.sin(t)), 0.012, r=0.003), 0.003)
    if detail:
        d = d + (fbm(P, 45, 3, 5) - 0.5) * 0.004
    b.add(d.astype(F), PAINT)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {PAINT: ('tinta', (0.170, 0.022, 0.014), (0.310, 0.060, 0.036), {'ferrugem': 0.75}), STEEL: ('ferro', (0.1, 0.1, 0.1), (0.2, 0.2, 0.2), {})}, barro=0.18)
