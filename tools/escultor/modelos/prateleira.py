"""Estante de aço com sucata separada: caixas, latas, engrenagens, motor, rádio, rolos de fio."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-1.04, -0.02, -0.32), (1.04, 2.34, 0.36)
GRID, TRIS, SIZE, TEXEL = 0.012, 4600, 1024, 0.014
FINE, EDGE, AO_STEPS = 0.0016, 0.008, (0.012, 0.04, 0.10, 0.22)
STEEL, BOX, CAN, GEAR, RADIO, WIRE = range(6)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    for sx in (-0.98, 0.98):
        for sz in (-0.26, 0.26):
            b.add(box(P, (sx, 1.05, sz), (0.030, 1.05, 0.030), 0.003), STEEL)
    for k, h in enumerate((0.16, 0.72, 1.28, 1.84)):
        sag = 0.02 * np.cos(x * 1.5) * (k == 1)
        b.add((box(P + np.stack([x * 0, sag, z * 0], 1).astype(F), (0, h, 0), (1.0, 0.024, 0.29), 0.004)).astype(F), STEEL)
    b.add(capsule(P, (-0.97, 0.2, -0.27), (0.97, 1.9, -0.27), 0.016), STEEL)
    for i, (cx, h, w, t, d, turn) in enumerate(((-0.70, 0.18, 0.22, 0.17, 0.20, 4), (-0.18, 0.18, 0.24, 0.20, 0.19, -5), (-0.72, 1.86, 0.20, 0.14, 0.18, 7), (0.62, 1.86, 0.28, 0.17, 0.20, -4), (0.70, 0.74, 0.21, 0.15, 0.18, 3))):
        Q = rot(P, (cx, h + t, 0.0), 'y', turn)
        shell = box(Q, (0, 0, 0), (w, t, d), 0.010)
        b.add(np.maximum(shell, -box(Q, (0, t, 0), (w - 0.03, 0.05, d - 0.03), 0.006)).astype(F), BOX)
        for j, off in enumerate((-0.5, 0.05, 0.55)):
            b.add(box(rot(Q, (off * w, t - 0.02, 0.02 * j), 'y', 20 + 40 * j), (0, 0, 0), (0.045, 0.05 + 0.02 * j, 0.06), 0.008), GEAR)
    for i in range(7):
        cx = -0.80 + i * 0.125
        tall = 0.10 + 0.07 * ((i * 7) % 3)
        b.add(tube(P, (cx, 0.735, 0.08 * ((i % 2) * 2 - 1)), (cx, 0.74 + tall, 0.08 * ((i % 2) * 2 - 1)), 0.055, 0.055, 0.008), CAN)
    for cx, h, big in ((0.10, 0.90, 0.15), (0.34, 0.86, 0.11)):
        C = rot(P, (cx, h, -0.02), 'x', 78)
        ray, ang = np.hypot(C[:, 0], C[:, 2]), np.arctan2(C[:, 2], C[:, 0])
        teeth = big + 0.014 * np.clip(np.sin(ang * 14) * 3, -1, 1)
        b.add(np.maximum(np.maximum(ray - teeth, big * 0.3 - ray), np.abs(C[:, 1]) - 0.022).astype(F) * 0.8, GEAR)
    b.add(tube(P, (-0.78, 1.42, 0), (-0.40, 1.42, 0), 0.125, 0.125, 0.02), GEAR)
    b.add(tube(P, (-0.40, 1.42, 0), (-0.28, 1.42, 0), 0.03, 0.03, 0.004), STEEL)
    b.add(box(P, (-0.59, 1.31, 0), (0.15, 0.02, 0.13), 0.004), STEEL)
    b.add(box(P, (0.08, 1.42, 0.03), (0.21, 0.125, 0.10), 0.02), RADIO)
    b.add(tube(P, (0.0, 1.42, 0.12), (0.0, 1.42, 0.145), 0.080, 0.080, 0.006), STEEL)
    b.add(tube(P, (0.21, 1.46, 0.12), (0.21, 1.46, 0.15), 0.025, 0.025, 0.004), STEEL)
    b.add(ring(P, (0.62, 1.36, 0.0), 'y', 0.14, 0.055), WIRE)
    b.add(ring(P, (0.64, 1.45, 0.01), 'y', 0.12, 0.045), WIRE)
    b.add(ring(P, (-0.05, 1.93, 0.0), 'y', 0.15, 0.060), WIRE)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {STEEL: ('ferro', (0.10, 0.10, 0.10), (0.25, 0.245, 0.235), {'ferrugem': 0.8}), BOX: ('madeira', (0.090, 0.055, 0.030), (0.260, 0.180, 0.110), {'fibra': 'x', 'tabua': 0.11}),
        CAN: ('tinta', (0.120, 0.030, 0.020), (0.300, 0.090, 0.050), {'ferrugem': 0.8}), GEAR: ('ferro', (0.075, 0.068, 0.060), (0.210, 0.190, 0.165), {'ferrugem': 0.9}),
        RADIO: ('plastico', (0.050, 0.075, 0.070), (0.130, 0.170, 0.155), {}), WIRE: ('plastico', (0.020, 0.020, 0.020), (0.130, 0.055, 0.025), {})}, barro=0.15)
