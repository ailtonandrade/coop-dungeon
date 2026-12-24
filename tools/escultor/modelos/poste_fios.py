"""Poste de concreto da rede elétrica: cruzetas, transformador, gambiarra de fios e bobina pendurada."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-1.35, -0.03, -0.75), (1.35, 9.15, 0.75)
GRID, TRIS, SIZE, TEXEL = 0.021, 1700, 1024, 0.03
FINE, EDGE, AO_STEPS = 0.0025, 0.012, (0.02, 0.05, 0.12, 0.28)
CONCRETE, STEEL, WOOD, WIRE, CERAMIC, BOX = range(6)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    k = 1 - 0.45 * np.clip(y / 9.0, 0, 1)
    pole = np.maximum(np.maximum(np.abs(x) - 0.165 * k, np.abs(z) - 0.125 * k), np.maximum(y - 8.95, -y))
    pole = smax(pole, (np.abs(x) + np.abs(z)) * 0.707 - 0.175 * k, 0.01)
    if detail:
        hole = np.hypot(x, (y % 0.75) - 0.375) - 0.028
        pole = np.maximum(pole, -np.maximum(hole, 2.2 - y)) + (fbm(P, 14, 4, 4) - 0.5) * 0.012
        pole = pole + 0.03 * smooth(0.60, 0.72, noise(P, 2.4, 9)) * smooth(0.06, 0.0, np.abs(np.abs(x) - 0.165 * k))
    b.add(pole.astype(F), CONCRETE)
    for h, turn in ((8.55, 2), (7.55, -5)):
        R = rot(P, (0, h, 0.12), 'z', turn)
        b.add(box(R, (0, 0, 0), (1.10, 0.055, 0.045), 0.006), WOOD)
        b.add(capsule(mirror(R), (0.55, -0.02, 0.0), (0.05, -0.42, -0.02), 0.014), STEEL)
        for at in (-0.98, -0.45, 0.45, 0.98):
            b.add(capsule(R, (at, 0.05, 0), (at, 0.12, 0), 0.012), STEEL)
            for j in range(3):
                b.add(ellipsoid(R, (at, 0.13 + j * 0.035, 0), (0.052 - j * 0.008, 0.020, 0.052 - j * 0.008)), CERAMIC)
    # Transformador com aletas.
    T = P - v(0.0, 6.35, 0.42)
    can = tube(T, (0, -0.42, 0), (0, 0.40, 0), 0.245, r=0.03)
    ang = np.arctan2(T[:, 2], T[:, 0])
    fins = np.maximum(np.maximum(np.hypot(T[:, 0], T[:, 2]) - 0.30, np.abs(T[:, 1]) - 0.28), np.abs((ang * 14 / (2 * np.pi)) % 1 - 0.5) * 0.12 - 0.012)
    b.add(np.minimum(can, fins).astype(F), BOX)
    for at in (-0.11, 0.11):
        b.add(tube(T, (at, 0.38, 0), (at, 0.58, 0), 0.030, 0.020, 0.005), CERAMIC)
    b.add(box(P, (0, 6.62, 0.16), (0.20, 0.04, 0.10), 0.006), STEEL)
    b.add(box(P, (0, 6.05, 0.16), (0.20, 0.04, 0.10), 0.006), STEEL)
    # Emaranhado: rolos de fio, caixas de ligação clandestina, descidas.
    for c, r, w, tilt in (((0.27, 5.15, 0.10), 0.27, 0.030, 14), ((-0.24, 4.85, 0.14), 0.22, 0.026, -20), ((0.05, 5.30, 0.22), 0.33, 0.022, 6), ((0.12, 4.75, -0.18), 0.25, 0.020, 30)):
        R = rot(P, c, 'x', tilt)
        b.add(ring(R + (noise(P, 5, 3)[:, None] - 0.5) * 0.08, (0, 0, 0), 'z', r, w).astype(F) * 0.85, WIRE)
    for i in range(7):
        a = v(-1.0 + i * 0.33, 7.6 if i % 2 else 8.5, 0.14)
        c = v(0.16 * np.sin(i * 2.1), 5.2 + 0.1 * i, 0.19)
        mid = (a + c) / 2 + v(0.18 * np.cos(i), -0.55, 0.10)
        for p, q in ((a, mid), (mid, c)):
            b.add(capsule(P, p, q, 0.011), WIRE)
    for i, at in enumerate((-0.10, 0.02, 0.12)):
        b.add(capsule(P, (at, 5.1, 0.16), (at * 0.8, 1.9 - i * 0.4, 0.165), 0.012), WIRE)
    b.add(box(P, (0.0, 1.62, 0.20), (0.17, 0.24, 0.075), 0.012), BOX)
    b.add(box(P, (0.24, 2.75, 0.05), (0.075, 0.13, 0.10), 0.010), BOX)
    b.add(capsule(P, (0.0, 1.4, 0.18), (0.02, 0.02, 0.18), 0.018), STEEL)
    for h in (1.9, 3.1, 4.6, 5.9):
        b.add(box(P, (0, h, 0), (0.180 * (1 - 0.05 * h), 0.018, 0.140 * (1 - 0.05 * h)), 0.004), STEEL)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {
        CONCRETE: ('concreto', (0.150, 0.143, 0.132), (0.330, 0.315, 0.290), {}), STEEL: ('ferro', (0.10, 0.095, 0.09), (0.21, 0.20, 0.19), {'ferrugem': 1.0}),
        WOOD: ('madeira', (0.060, 0.042, 0.028), (0.170, 0.125, 0.085), {'fibra': 'x', 'tabua': 0.2}), WIRE: ('borracha', (0.012, 0.012, 0.012), (0.040, 0.038, 0.036), {}),
        CERAMIC: ('plastico', (0.120, 0.050, 0.030), (0.230, 0.110, 0.070), {}), BOX: ('tinta', (0.120, 0.130, 0.120), (0.225, 0.235, 0.215), {'ferrugem': 0.85})}, barro=0.6)
