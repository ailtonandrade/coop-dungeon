"""Porta redonda de cofre de banco, com volante, trincos e dobradiça. Encosta na parede (costas em z = 0)."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-1.45, -0.02, -0.06), (1.45, 2.82, 0.62)
GRID, TRIS, SIZE, TEXEL = 0.018, 3000, 1024, 0.018
FINE, EDGE, AO_STEPS = 0.002, 0.010, (0.015, 0.05, 0.12, 0.28)
FRAME, DOOR, BRASS, DARK = range(4)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    C = P - v(0, 1.40, 0)
    ray, ang = np.hypot(C[:, 0], C[:, 1]), np.arctan2(C[:, 1], C[:, 0])
    b.add(box(P, (0, 1.40, 0.06), (1.38, 1.39, 0.10), 0.02), FRAME)
    b.add(tube(C, (0, 0, 0.10), (0, 0, 0.24), 1.28, 1.20, 0.02), FRAME)
    b.cut(tube(C, (0, 0, 0.10), (0, 0, 0.40), 1.09), 0.004, DARK)
    b.add(tube(C, (0, 0, 0.05), (0, 0, 0.30), 1.06, 1.04, 0.03), DOOR)
    b.add(tube(C, (0, 0, 0.28), (0, 0, 0.37), 0.80, 0.76, 0.02), DOOR)
    turn = ((ang / (np.pi / 6)) % 1 - 0.5) * np.pi / 6
    R = np.stack([ray * np.cos(turn), ray * np.sin(turn), z], 1).astype(F)
    b.add(tube(R, (0.80, 0, 0.33), (1.13, 0, 0.33), 0.048, 0.048, 0.008), BRASS)
    b.add(np.maximum(np.hypot(ray * np.cos(turn) - 0.93, ray * np.sin(turn)) - 0.10, np.abs(z - 0.30) - 0.045).astype(F), DOOR)
    b.add(ring(C, (0, 0, 0.50), 'z', 0.36, 0.026), BRASS)
    five = ((ang / (2 * np.pi / 5)) % 1 - 0.5) * 2 * np.pi / 5
    S = np.stack([ray * np.cos(five), ray * np.sin(five), z], 1).astype(F)
    b.add(capsule(S, (0.05, 0, 0.47), (0.50, 0, 0.50), 0.021), BRASS)
    b.add(sphere(S, (0.51, 0, 0.50), 0.036), BRASS)
    b.add(tube(C, (0, 0, 0.35), (0, 0, 0.53), 0.10, 0.075, 0.02), BRASS)
    b.add(box(C, (0.0, 0.60, 0.38), (0.12, 0.08, 0.022), 0.01), BRASS)
    for h in (0.62, 2.18):
        b.add(tube(P, (-1.24, h - 0.20, 0.28), (-1.24, h + 0.20, 0.28), 0.085, 0.085, 0.015), FRAME)
        b.add(box(P, (-1.00, h, 0.30), (0.26, 0.085, 0.030), 0.01), FRAME)
    if detail:
        spin = np.abs((ray / 0.05) % 1 - 0.5) * 0.05
        b.d = (b.d + 0.003 * smooth(0.006, 0.0, spin) * (b.m == DOOR) * (z > 0.35) + (fbm(P, 20, 3, 5) - 0.5) * 0.004).astype(F)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {FRAME: ('tinta', (0.050, 0.066, 0.066), (0.130, 0.155, 0.150), {'ferrugem': 0.6}), DOOR: ('ferro', (0.17, 0.17, 0.17), (0.40, 0.39, 0.37), {'ferrugem': 0.4}),
        BRASS: ('ferro', (0.22, 0.13, 0.035), (0.52, 0.34, 0.11), {'ferrugem': 0.15}), DARK: ('plastico', (0.01, 0.01, 0.01), (0.03, 0.03, 0.03), {})}, barro=0.12)
