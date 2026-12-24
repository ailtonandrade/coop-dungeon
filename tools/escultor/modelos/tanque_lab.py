"""Tanque de cultivo da Sinapse: base e tampa de aço, colunas e mangueiras. O vidro e o líquido são postos na cena."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.95, -0.02, -0.95), (0.95, 3.32, 0.95)
GRID, TRIS, SIZE, TEXEL = 0.018, 3000, 1024, 0.018
FINE, EDGE, AO_STEPS = 0.002, 0.010, (0.015, 0.05, 0.12, 0.28)
PAINT, STEEL, RUBBER, SCREEN = range(4)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    ray, ang = np.hypot(x, z), np.arctan2(z, x)
    b.add(tube(P, (0, 0, 0), (0, 0.16, 0), 0.86, 0.84, 0.02), STEEL)
    b.add(tube(P, (0, 0.14, 0), (0, 0.56, 0), 0.74, 0.70, 0.03), PAINT)
    b.add(tube(P, (0, 0.54, 0), (0, 0.66, 0), 0.68, 0.68, 0.015), STEEL)
    b.cut(tube(P, (0, 0.60, 0), (0, 0.80, 0), 0.60), 0.004, RUBBER)
    b.add(tube(P, (0, 2.62, 0), (0, 2.74, 0), 0.68, 0.68, 0.015), STEEL)
    b.add(tube(P, (0, 2.72, 0), (0, 3.02, 0), 0.72, 0.58, 0.04), PAINT)
    b.add(tube(P, (0, 3.0, 0), (0, 3.14, 0), 0.30, 0.26, 0.02), STEEL)
    turn = ((ang / (np.pi / 2) + 0.5) % 1 - 0.5) * np.pi / 2
    R = np.stack([ray * np.cos(turn), y, ray * np.sin(turn)], 1).astype(F)
    b.add(box(R, (0.665, 1.64, 0), (0.030, 1.02, 0.045), 0.008), STEEL)
    bolt = ((ang / (np.pi / 12)) % 1 - 0.5) * np.pi / 12
    for h in (0.60, 2.68):
        b.add(np.maximum(np.hypot(bolt * 0.68, y - h) - 0.018, np.abs(ray - 0.685) - 0.014).astype(F) * 0.8, STEEL)
    for i, (a, w) in enumerate(((2.2, 0.045), (2.6, 0.035), (3.9, 0.05))):
        c, s = np.cos(a), np.sin(a)
        b.add(capsule(P, (0.20 * c, 3.08, 0.20 * s), (0.62 * c, 3.22, 0.62 * s), w), RUBBER)
        b.add(capsule(P, (0.62 * c, 3.22, 0.62 * s), (0.86 * c, 2.70, 0.86 * s), w), RUBBER, 0.02)
        b.add(capsule(P, (0.86 * c, 2.70, 0.86 * s), (0.85 * c, 0.10, 0.85 * s), w), RUBBER, 0.02)
    b.add(box(rot(P, (0, 0.44, 0.76), 'x', -28), (0, 0, 0), (0.24, 0.17, 0.06), 0.02), PAINT)
    b.add(box(rot(P, (0, 0.44, 0.76), 'x', -28), (0, 0.03, 0.058), (0.19, 0.09, 0.008), 0.004), SCREEN)
    if detail:
        b.d = (b.d + (fbm(P, 24, 3, 5) - 0.5) * 0.004).astype(F)
    return b.done()


def paint(P, N, mat, ao, curv):
    c, r, m = pintar(P, N, mat, ao, curv, {
        PAINT: ('tinta', (0.200, 0.215, 0.205), (0.400, 0.415, 0.390), {'ferrugem': 0.55}), STEEL: ('ferro', (0.13, 0.13, 0.13), (0.30, 0.30, 0.29), {'ferrugem': 0.55}),
        RUBBER: ('plastico', (0.014, 0.014, 0.015), (0.050, 0.048, 0.046), {}), SCREEN: ('vidro', (0.010, 0.060, 0.050), (0.020, 0.120, 0.095), {'sujeira': 0.5})}, barro=0.2)
    band = (mat == PAINT) & (P[:, 1] > 0.22) & (P[:, 1] < 0.31)
    ang = np.arctan2(P[:, 2], P[:, 0])
    stripe = ((ang * 9 + P[:, 1] * 10) % 1.6) > 0.8
    c[band] = np.where(stripe[:, None], v(0.50, 0.30, 0.02), v(0.025, 0.024, 0.022))[band] * (0.5 + 0.5 * ao)[band, None]
    return c, r, m
