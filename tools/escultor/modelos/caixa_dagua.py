"""Caixa d'água de chapa em torre de cantoneira, com vazamento de ferrugem."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-1.45, -0.02, -1.45), (1.45, 9.40, 1.45)
GRID, TRIS, SIZE, TEXEL = 0.030, 9000, 2048, 0.05
FINE, EDGE, AO_STEPS = 0.004, 0.02, (0.03, 0.08, 0.2, 0.45)
TANK, STEEL, CONCRETE = range(3)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    M = P.copy()
    M[:, 0], M[:, 2] = np.abs(x), np.abs(z)
    leg = 1.20 - 0.28 * np.clip(y / 5.9, 0, 1)
    b.add(np.maximum(np.maximum(np.abs(M[:, 0] - leg) - 0.055, np.abs(M[:, 2] - leg) - 0.055), y - 5.95).astype(F), STEEL)
    b.add(box(M, (1.21, 0.06, 1.21), (0.20, 0.08, 0.20), 0.02), CONCRETE)
    for h in (1.95, 3.90, 5.88):
        r = 1.20 - 0.28 * h / 5.9
        beam = np.maximum(np.abs(np.maximum(M[:, 0], M[:, 2]) - r) - 0.045, np.abs(y - h) - 0.055)
        b.add(beam.astype(F), STEEL)
    for low, high in ((0.15, 1.95), (1.95, 3.90), (3.90, 5.88)):
        r0, r1 = 1.20 - 0.28 * low / 5.9, 1.20 - 0.28 * high / 5.9
        for s in (1, -1):
            b.add(np.minimum(capsule(np.stack([x, y, M[:, 2]], 1), (-r0 * s, low, r0), (r1 * s, high, r1), 0.030), capsule(np.stack([M[:, 0], y, z], 1), (r0, low, -r0 * s), (r1, high, r1 * s), 0.030)).astype(F), STEEL)
    b.add(tube(P, (0, 5.92, 0), (0, 6.02, 0), 1.33, r=0.02), STEEL)
    dent = 0.10 * smooth(0.9, 0.0, np.linalg.norm(P - v(0.9, 7.2, 0.9), axis=1))
    tank = tube(P, (0, 6.02, 0), (0, 8.35, 0), 1.16, r=0.03) + dent
    for h in (6.25, 6.95, 7.65, 8.25):
        tank = smin(tank, ring(P, (0, h, 0), 'y', 1.165, 0.030) + dent, 0.02)
    ray = np.hypot(x, z)
    roof = np.maximum((ray - 1.30 + (y - 8.35) * 1.42) * 0.575, 8.33 - y)
    tank = np.minimum(tank, roof)
    if detail:
        ang = np.arctan2(z, x)
        tank = tank + 0.010 * smooth(0.012, 0.004, np.abs((ang * 10 / (2 * np.pi)) % 1 - 0.5) * 0.6) * (y < 8.3) + (fbm(P, 7, 3, 4) - 0.5) * 0.02
    b.add(tank.astype(F), TANK)
    b.add(tube(P, (0, 0.1, 0), (0, 6.0, 0), 0.075), STEEL)
    for s in (-0.19, 0.19):
        b.add(capsule(P, (s, 0.3, 1.36), (s, 8.4, 1.30), 0.026), STEEL)
    rung = np.hypot(((y / 0.36) % 1 - 0.5) * 0.36, z - 1.36 + 0.0074 * y) - 0.022
    b.add(np.maximum(np.maximum(rung, np.abs(x) - 0.19), np.maximum(0.3 - y, y - 8.3)).astype(F), STEEL)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {TANK: ('tinta', (0.215, 0.205, 0.180), (0.380, 0.365, 0.325), {'ferrugem': 1.05}), STEEL: ('ferro', (0.09, 0.085, 0.08), (0.21, 0.2, 0.19), {'ferrugem': 0.95}),
        CONCRETE: ('concreto', (0.15, 0.143, 0.132), (0.33, 0.315, 0.29), {})}, barro=0.5)
