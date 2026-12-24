"""Telefone público de rua, com a concha rachada e o fone pendurado."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.55, -0.02, -0.50), (0.55, 2.32, 0.60)
GRID, TRIS, SIZE, TEXEL = 0.013, 1900, 1024, 0.013
FINE, EDGE, AO_STEPS = 0.0016, 0.008, (0.012, 0.04, 0.10, 0.22)
SHELL, STEEL, BLACK, PHONE = range(4)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    b.add(tube(P, (0, 0, -0.30), (0, 1.80, -0.30), 0.045, r=0.004), STEEL)
    b.add(tube(P, (0, 0, -0.30), (0, 0.03, -0.30), 0.17, r=0.008), STEEL)
    egg = ellipsoid(P, (0, 1.72, 0.02), (0.50, 0.58, 0.50))
    shell = np.abs(egg) - 0.014
    front = 0.12 + 0.22 * smooth(1.5, 2.2, y) - z
    shell = smax(np.maximum(shell, -front), 1.30 - y, 0.01)
    crack = np.hypot(x - 0.42, (y - 1.65) * 0.8) - 0.15 + (noise(P, 11, 5) - 0.5) * 0.20
    shell = np.maximum(shell, -np.where(z > -0.25, crack, 1.0))
    if detail:
        shell = shell + (fbm(P, 18, 4, 7) - 0.5) * 0.006
    b.add(shell.astype(F), SHELL)
    b.add(box(P, (0, 1.62, -0.31), (0.16, 0.26, 0.10), 0.02), STEEL)
    b.add(box(P, (0, 1.62, -0.20), (0.135, 0.225, 0.045), 0.02), PHONE)
    b.add(box(P, (0.03, 1.76, -0.150), (0.085, 0.035, 0.008), 0.004), BLACK)
    for i in range(4):
        for j in range(3):
            b.add(box(P, (-0.01 + j * 0.042, 1.655 - i * 0.042, -0.150), (0.014, 0.014, 0.009), 0.004), STEEL)
    b.add(box(P, (-0.095, 1.62, -0.145), (0.022, 0.12, 0.012), 0.008), BLACK)
    pts = [(-0.10, 1.42, -0.17), (-0.17, 1.18, -0.05), (-0.14, 0.98, 0.02), (-0.08, 0.92, 0.04)]
    for a, c in zip(pts, pts[1:]):
        b.add(capsule(P, a, c, 0.009), STEEL)
    R = rot(P, (-0.06, 0.80, 0.05), 'z', 12)
    grip = smin(capsule(R, (0, -0.085, 0), (0, 0.085, 0), 0.020), np.minimum(ellipsoid(R, (0.022, 0.095, 0), (0.038, 0.030, 0.032)), ellipsoid(R, (0.022, -0.095, 0), (0.038, 0.030, 0.032))), 0.02)
    b.add(grip.astype(F), BLACK)
    return b.done()


def paint(P, N, mat, ao, curv):
    c, r, m = pintar(P, N, mat, ao, curv, {
        SHELL: ('plastico', (0.215, 0.060, 0.014), (0.420, 0.140, 0.040), {'sujeira': 1.0}), STEEL: ('ferro', (0.14, 0.135, 0.13), (0.29, 0.28, 0.27), {'ferrugem': 0.8}),
        BLACK: ('plastico', (0.018, 0.018, 0.018), (0.065, 0.062, 0.058), {}), PHONE: ('tinta', (0.030, 0.060, 0.110), (0.070, 0.110, 0.180), {'ferrugem': 0.6})}, barro=0.4)
    old = smooth(0.52, 0.68, fbm(P, 4, 5, 12)) * (mat == SHELL)
    return mix(c, v(0.33, 0.29, 0.23), old * 0.7), r, m
