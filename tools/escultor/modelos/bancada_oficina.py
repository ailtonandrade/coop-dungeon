"""Bancada de mecânico: madeira grossa, morsa, painel furado com ferramentas penduradas, luminária."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-1.16, -0.02, -0.46), (1.16, 2.16, 0.56)
GRID, TRIS, SIZE, TEXEL = 0.015, 3200, 1024, 0.015
FINE, EDGE, AO_STEPS = 0.0018, 0.008, (0.012, 0.04, 0.10, 0.22)
WOOD, STEEL, RED, BLACK, BOARD = range(5)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    b.add(box(P, (0, 0.88, 0.02), (1.10, 0.045, 0.42), 0.008), WOOD)
    b.add(box(P, (0, 0.24, 0.0), (1.02, 0.020, 0.34), 0.005), WOOD)
    for sx in (-1.0, 1.0):
        for sz in (-0.32, 0.34):
            b.add(box(P, (sx, 0.42, sz), (0.050, 0.42, 0.050), 0.006), WOOD)
    b.add(box(P, (0, 1.52, -0.40), (1.08, 0.56, 0.016), 0.004), BOARD)
    # Morsa.
    b.add(box(P, (0.72, 0.96, 0.30), (0.10, 0.045, 0.13), 0.014), BLACK)
    b.add(box(P, (0.72, 1.06, 0.24), (0.085, 0.070, 0.035), 0.01), BLACK)
    b.add(box(P, (0.72, 1.06, 0.37), (0.085, 0.070, 0.030), 0.01), BLACK)
    b.add(tube(P, (0.72, 1.01, 0.20), (0.72, 1.01, 0.50), 0.018), STEEL)
    b.add(capsule(P, (0.62, 1.01, 0.48), (0.82, 1.01, 0.48), 0.010), STEEL)
    # Caixa de ferramentas e motorzinho.
    b.add(box(P, (-0.72, 1.03, 0.0), (0.24, 0.10, 0.12), 0.01), RED)
    b.add(box(rot(P, (-0.72, 1.13, -0.12), 'x', -62), (0, 0, 0.12), (0.24, 0.012, 0.12), 0.006), RED)
    b.add(capsule(P, (-0.84, 1.20, 0.0), (-0.60, 1.20, 0.0), 0.012), STEEL)
    b.add(tube(P, (-0.18, 1.02, 0.02), (0.14, 1.02, 0.02), 0.095, 0.095, 0.015), STEEL)
    b.add(tube(P, (0.14, 1.02, 0.02), (0.26, 1.02, 0.02), 0.022), STEEL)
    b.add(box(P, (-0.02, 0.945, 0.02), (0.12, 0.02, 0.10), 0.004), BLACK)
    b.add(tube(P, (0.34, 0.925, -0.18), (0.34, 1.10, -0.18), 0.055, 0.055, 0.006), RED)
    # Ferramentas penduradas: chaves, martelo, serrote, alicate.
    for i in range(6):
        cx, tall = -0.92 + i * 0.105, 0.30 - i * 0.030
        b.add(box(P, (cx, 1.88 - tall, -0.368), (0.012, tall, 0.007), 0.004), STEEL)
        for end in (1.88, 1.88 - tall * 2):
            jaw = np.maximum(np.hypot(x - cx, y - end) - 0.034, np.abs(z + 0.368) - 0.008)
            b.add(np.maximum(jaw, 0.016 - np.hypot(x - cx, y - end - 0.022 * (1 if end > 1.8 else -1))).astype(F), STEEL)
    b.add(capsule(P, (-0.12, 1.42, -0.36), (-0.12, 1.80, -0.36), 0.016), WOOD)
    b.add(box(P, (-0.12, 1.83, -0.355), (0.085, 0.032, 0.030), 0.008), STEEL)
    b.add(prism(P, 'z', [(0.10, 1.88), (0.62, 1.80), (0.62, 1.74), (0.10, 1.66)], -0.374, -0.368), STEEL)
    b.add(box(P, (0.10, 1.77, -0.362), (0.065, 0.105, 0.016), 0.02), WOOD)
    for s in (-1, 1):
        b.add(capsule(P, (0.84, 1.72, -0.36), (0.84 + 0.055 * s, 1.44, -0.36), 0.014), RED)
        b.add(capsule(P, (0.84, 1.72, -0.36), (0.84 + 0.016 * s, 1.84, -0.36), 0.014), STEEL)
    b.add(ring(P, (0.36, 1.38, -0.355), 'z', 0.14, 0.022), BLACK)
    if detail:
        hole = np.hypot((x % 0.05) - 0.025, (y % 0.05) - 0.025) - 0.006
        b.d = (b.d + 0.006 * smooth(0.002, -0.002, hole) * (b.m == BOARD)).astype(F)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {WOOD: ('madeira', (0.070, 0.042, 0.024), (0.230, 0.150, 0.088), {'fibra': 'x', 'tabua': 0.14}), STEEL: ('ferro', (0.15, 0.15, 0.15), (0.36, 0.355, 0.34), {'ferrugem': 0.5}),
        RED: ('tinta', (0.200, 0.022, 0.014), (0.380, 0.060, 0.036), {'ferrugem': 0.6}), BLACK: ('ferro', (0.030, 0.036, 0.040), (0.090, 0.100, 0.105), {'ferrugem': 0.5}),
        BOARD: ('madeira', (0.110, 0.075, 0.045), (0.240, 0.170, 0.105), {'fibra': 'x'})}, barro=0.25)
