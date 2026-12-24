"""Mesa do hacker: pilha de monitores de tubo, gabinetes abertos, ferro de solda, emaranhado de fios."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-1.16, -0.02, -0.50), (1.16, 2.12, 0.52)
GRID, TRIS, SIZE, TEXEL = 0.015, 3200, 1024, 0.015
FINE, EDGE, AO_STEPS = 0.0018, 0.008, (0.012, 0.04, 0.10, 0.22)
WOOD, CASE, SCREEN, BOARD, WIRE, STEEL = range(6)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    b.add(box(P, (0, 0.80, 0.0), (1.10, 0.030, 0.44), 0.006), WOOD)
    for sx in (-0.95, 0.95):
        b.add(box(P, (sx, 0.40, 0), (0.030, 0.40, 0.38), 0.005), STEEL)
    for i, (cx, h, w, t, turn) in enumerate(((-0.74, 1.08, 0.27, 0.23, 14), (-0.16, 1.05, 0.25, 0.21, 0), (-0.52, 1.50, 0.23, 0.19, 6), (0.46, 1.07, 0.27, 0.23, -12), (0.12, 1.47, 0.24, 0.20, -8), (0.66, 1.49, 0.21, 0.18, -20), (-0.20, 1.86, 0.21, 0.17, 3))):
        Q = rot(P, (cx, h, -0.10), 'y', turn)
        shell = np.minimum(box(Q, (0, 0, 0.08), (w, t, 0.10), 0.025), box(Q, (0, 0, -0.08), (w * 0.76, t * 0.80, 0.18), 0.05))
        b.add(shell.astype(F), CASE)
        b.cut(box(Q, (0, 0.015, 0.21), (w - 0.035, t - 0.045, 0.045), 0.02), 0.004, CASE)
        b.add(np.maximum(sphere(Q, (0, 0.015, -0.85), 1.050), box(Q, (0, 0.015, 0.16), (w - 0.032, t - 0.042, 0.06), 0.02)).astype(F), SCREEN)
    b.add(box(rot(P, (0.88, 0.96, 0.10), 'y', -24), (0, 0, 0), (0.09, 0.13, 0.20), 0.006), STEEL)
    for i, (cx, cz, turn) in enumerate(((-0.42, 0.24, 12), (0.10, 0.28, -18), (0.48, 0.26, 30))):
        Q = rot(P, (cx, 0.838, cz), 'y', turn)
        b.add(box(Q, (0, 0, 0), (0.13, 0.006, 0.09), 0.002), BOARD)
        for k in range(5):
            b.add(box(Q, (-0.09 + 0.045 * k, 0.014, 0.05 * np.sin(k * 2.4)), (0.014, 0.010, 0.018), 0.002), STEEL if k % 2 else SCREEN)
    b.add(capsule(P, (0.24, 0.86, 0.20), (0.36, 0.90, 0.36), 0.012), WIRE)
    for i in range(12):
        s = (i * 0.381) % 1
        a, c = (-1.0 + 2.0 * s, 0.84, 0.05 + 0.33 * ((i * 0.618) % 1)), (-0.9 + 1.9 * ((s + 0.37) % 1), 0.84, 0.10)
        b.add(capsule(P, a, c, 0.010), WIRE)
        if i % 3 == 0:
            b.add(capsule(P, (a[0], 0.84, 0.42), (a[0] + 0.08, 0.30 + 0.2 * s, 0.47), 0.011), WIRE)
            b.add(capsule(P, (a[0] + 0.08, 0.30 + 0.2 * s, 0.47), (a[0] + 0.3, 0.01, 0.40), 0.011), WIRE)
    return b.done()


def paint(P, N, mat, ao, curv):
    c, r, m = pintar(P, N, mat, ao, curv, {WOOD: ('madeira', (0.065, 0.040, 0.024), (0.200, 0.130, 0.080), {'fibra': 'x', 'tabua': 0.2}), CASE: ('plastico', (0.150, 0.135, 0.100), (0.300, 0.275, 0.210), {'sujeira': 0.7}),
        SCREEN: ('vidro', (0.010, 0.030, 0.026), (0.022, 0.060, 0.050), {'sujeira': 0.3}), BOARD: ('plastico', (0.015, 0.090, 0.040), (0.035, 0.170, 0.075), {}),
        WIRE: ('plastico', (0.016, 0.016, 0.018), (0.180, 0.030, 0.022), {}), STEEL: ('ferro', (0.13, 0.13, 0.13), (0.30, 0.30, 0.29), {'ferrugem': 0.4})}, barro=0.12)
    lit = (mat == SCREEN) & (P[:, 1] > 0.9) & (P[:, 0] < 0.38) & (P[:, 0] > -0.75) & (N[:, 2] > 0.5)
    row = ((P[:, 1] * 46) % 1 > 0.45) & (noise(np.stack([P[:, 0] * 60, np.floor(P[:, 1] * 46) * 3.1, P[:, 0] * 0], 1).astype(F), 1.0, 5) > 0.42)
    c[lit] = np.where(row[:, None], v(0.12, 0.95, 0.50), v(0.010, 0.085, 0.050))[lit]
    return c, r, m
