"""Balcão de loja: chapas e tábuas pregadas, caixa registradora velha, balança de prato, sininho."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-1.32, -0.02, -0.42), (1.32, 1.62, 0.46)
GRID, TRIS, SIZE, TEXEL = 0.016, 2600, 1024, 0.016
FINE, EDGE, AO_STEPS = 0.0018, 0.008, (0.012, 0.04, 0.10, 0.22)
WOOD, PLATE, STEEL, DARK, BRASS = range(5)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    b.add(box(P, (0, 1.02, 0), (1.28, 0.040, 0.38), 0.010), WOOD)
    b.add(box(P, (0, 0.50, 0), (1.20, 0.50, 0.30), 0.006), WOOD)
    b.cut(box(P, (0, 0.52, -0.30), (1.10, 0.38, 0.22), 0.004), 0.003, WOOD)
    for i, (cx, w, turn) in enumerate(((-0.86, 0.34, 1.5), (-0.20, 0.36, -2), (0.46, 0.34, 1), (0.98, 0.24, -1.5))):
        Q = rot(P, (cx, 0.52, 0.312 + 0.006 * (i % 2)), 'z', turn)
        wave = 0.008 * np.sin(x * 2 * np.pi / 0.075) * (i % 2 == 0)
        b.add(box(Q - np.stack([x * 0, y * 0, wave], 1).astype(F), (0, 0, 0), (w, 0.43, 0.008), 0.003), PLATE)
    b.add(box(P, (0, 0.06, 0.02), (1.24, 0.06, 0.32), 0.006), STEEL)
    # Registradora.
    b.add(prism(P, 'x', [(1.06, -0.22), (1.06, 0.20), (1.16, 0.20), (1.32, 0.02), (1.40, 0.0), (1.40, -0.22)], 0.56, 1.00, 0.012), DARK)
    b.add(box(P, (0.78, 1.46, -0.10), (0.17, 0.065, 0.035), 0.008), BRASS)
    b.add(box(P, (0.78, 1.105, 0.215), (0.19, 0.034, 0.012), 0.004), STEEL)
    for i in range(4):
        for j in range(3):
            b.add(sphere(P, (0.64 + i * 0.092, 1.19 + j * 0.050, 0.180 - j * 0.056), 0.020), BRASS)
    b.add(capsule(P, (1.02, 1.20, -0.02), (1.08, 1.38, 0.06), 0.012), STEEL)
    # Balança.
    b.add(box(P, (-0.70, 1.10, 0), (0.15, 0.045, 0.13), 0.015), DARK)
    b.add(tube(P, (-0.70, 1.13, 0), (-0.70, 1.24, 0), 0.020), STEEL)
    b.add(np.maximum(np.abs(np.linalg.norm(P - v(-0.70, 1.62, 0), axis=1) - 0.37) - 0.006, y - 1.32).astype(F), STEEL)
    b.add(tube(P, (-0.70, 1.10, 0.125), (-0.70, 1.10, 0.145), 0.040), BRASS)
    b.add(np.maximum(sphere(P, (0.18, 1.06, 0.16), 0.050), 1.06 - y).astype(F), BRASS)
    b.add(box(rot(P, (-0.15, 1.075, -0.04), 'y', 14), (0, 0, 0), (0.13, 0.014, 0.17), 0.004), DARK)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {WOOD: ('madeira', (0.075, 0.045, 0.026), (0.240, 0.155, 0.092), {'fibra': 'x', 'tabua': 0.15}), PLATE: ('tinta', (0.060, 0.095, 0.090), (0.170, 0.230, 0.210), {'ferrugem': 1.0}),
        STEEL: ('ferro', (0.13, 0.13, 0.125), (0.31, 0.30, 0.285), {'ferrugem': 0.6}), DARK: ('tinta', (0.030, 0.034, 0.034), (0.090, 0.098, 0.095), {'ferrugem': 0.6}), BRASS: ('ferro', (0.20, 0.12, 0.035), (0.46, 0.30, 0.10), {'ferrugem': 0.2})}, barro=0.25)
