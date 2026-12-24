"""Vulto dentro do tanque: silhueta humana escura boiando, cabeça baixa, com mangueiras. Só contorno."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.45, 0.60, -0.45), (0.45, 2.72, 0.45)
GRID, TRIS, SIZE, TEXEL = 0.014, 900, 512, 0.02
FINE, EDGE, AO_STEPS = 0.003, 0.010, (0.015, 0.05, 0.12, 0.28)
SKIN, RUBBER = range(2)


def shape(P, detail):
    b = Build(P)
    d = ellipsoid(P, (0.02, 2.20, 0.10), (0.095, 0.125, 0.110))
    d = smin(d, capsule(P, (0.01, 2.08, 0.05), (0, 1.98, 0.0), 0.055), 0.04)
    d = smin(d, ellipsoid(P, (0, 1.78, -0.01), (0.185, 0.24, 0.115)), 0.06)
    d = smin(d, ellipsoid(P, (0, 1.46, 0.0), (0.150, 0.20, 0.105)), 0.08)
    for s, lift, knee in ((-1, 0.0, 0.16), (1, 0.10, 0.06)):
        d = smin(d, capsule(P, (0.18 * s, 1.92, 0), (0.29 * s, 1.62 + lift * 0.3, 0.02), 0.052, 0.042), 0.04)
        d = smin(d, capsule(P, (0.29 * s, 1.62 + lift * 0.3, 0.02), (0.25 * s, 1.36 + lift, 0.17), 0.042, 0.030), 0.02)
        d = smin(d, capsule(P, (0.085 * s, 1.36, 0), (0.105 * s, 1.02, knee), 0.080, 0.055), 0.05)
        d = smin(d, capsule(P, (0.105 * s, 1.02, knee), (0.095 * s, 0.70, knee - 0.12), 0.052, 0.034), 0.02)
    b.add(d.astype(F), SKIN)
    b.add(capsule(P, (0.02, 2.15, 0.19), (0.10, 2.70, 0.05), 0.022), RUBBER)
    b.add(capsule(P, (0, 1.80, -0.11), (-0.12, 2.70, -0.10), 0.018), RUBBER)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {SKIN: ('plastico', (0.030, 0.050, 0.045), (0.075, 0.100, 0.085), {}), RUBBER: ('plastico', (0.012, 0.012, 0.013), (0.04, 0.04, 0.04), {})}, barro=0.0, poeira=0.0)
