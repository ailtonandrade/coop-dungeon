"""Poste de rua torto, de braço comprido, com fio solto."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.22, -0.02, -0.22), (0.22, 6.68, 2.80)
GRID, TRIS, SIZE, TEXEL = 0.018, 900, 1024, 0.02
FINE, EDGE, AO_STEPS = 0.0018, 0.01, (0.015, 0.04, 0.09, 0.2)
METAL, CONCRETE, LAMP, WIRE = range(4)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    b.add(tube(P, (0, 0.0, 0), (0, 0.10, 0), 0.170, 0.150, 0.015), CONCRETE)
    pole = tube(P, (0, 0.05, 0), (0.0, 5.75, 0.02), 0.072, 0.046, 0.004)
    pole = smin(pole, tube(P, (0, 0.09, 0), (0, 0.72, 0), 0.090, r=0.008), 0.010)
    pts = [(0, 5.70, 0.02), (0, 6.12, 0.10), (0, 6.40, 0.42), (0, 6.52, 0.95), (0, 6.53, 1.55), (0, 6.48, 2.15)]
    for a, c in zip(pts, pts[1:]):
        pole = smin(pole, capsule(P, a, c, 0.044, 0.040), 0.02)
    if detail:
        pole = pole + (fbm(P, 24, 3, 4) - 0.5) * 0.005
        hatch = np.maximum(np.abs(x) - 0.045, np.abs(y - 0.46) - 0.12)
        pole = pole + 0.006 * smooth(0.006, 0.002, np.abs(hatch)) * (z > 0)
    b.add(pole.astype(F), METAL)
    b.add(ring(P, (0, 3.9, 0.015), 'y', 0.062, 0.016), METAL)
    head = loft(rot(P, (0, 6.46, 2.42), 'x', 4), [(-0.30, 0, 0, 0.055, 0.045), (-0.12, 0, 0, 0.135, 0.075), (0.18, 0, 0, 0.140, 0.070), (0.33, 0, 0, 0.085, 0.045)], axis=2, r=0.045, cap=0.03)
    b.add(head.astype(F), METAL)
    b.add(ellipsoid(P, (0, 6.405, 2.45), (0.105, 0.055, 0.210)), LAMP)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {METAL: ('tinta', (0.105, 0.112, 0.108), (0.210, 0.215, 0.205), {'ferrugem': 0.62}), CONCRETE: ('concreto', (0.15, 0.143, 0.132), (0.33, 0.315, 0.29), {}),
        LAMP: ('plastico', (0.42, 0.40, 0.33), (0.60, 0.58, 0.50), {}), WIRE: ('borracha', (0.02, 0.02, 0.02), (0.05, 0.05, 0.05), {})}, barro=0.5)
