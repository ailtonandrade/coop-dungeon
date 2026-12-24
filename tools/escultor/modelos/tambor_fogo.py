"""Tambor furado que vira fogueira: queimado por dentro, com lenha e brasa."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.40, -0.02, -0.40), (0.40, 1.28, 0.40)
GRID, TRIS, SIZE, TEXEL = 0.011, 1300, 1024, 0.009
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.01, 0.03, 0.07, 0.16)
STEEL, ASH, WOOD, EMBER = range(4)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    dent = smooth(0.40, 0.0, np.linalg.norm(P - v(-0.32, 0.55, 0.14), axis=1)) * 0.06
    ray, ang = np.hypot(x, z), np.arctan2(z, x)
    wall = np.maximum(np.abs(ray + dent - 0.300) - 0.011, np.abs(y - 0.45) - 0.445)
    for at in (0.30, 0.60):
        wall = smin(wall, ring(P, (0, at, 0), 'y', 0.306, 0.015) + dent, 0.012)
    wall = smin(wall, ring(P, (0, 0.89, 0), 'y', 0.304, 0.016) + dent * 0.5, 0.005)
    for h, shift in ((0.16, 0.0), (0.46, 0.5), (0.75, 0.0)):
        turn = ((ang * 7 / (2 * np.pi) + shift) % 1 - 0.5) * 2 * np.pi / 7 * 0.30
        wall = np.maximum(wall, -np.maximum(np.hypot(turn, y - h) - 0.036 + (noise(P, 20, 4) - 0.5) * 0.02, 0.2 - ray))
    if detail:
        wall = wall + (fbm(P, 30, 3, 4) - 0.5) * 0.007
    b.add(wall.astype(F), STEEL)
    b.add(np.maximum(ray + dent - 0.295, y - 0.66 - (noise(P, 12, 6) - 0.5) * 0.12).astype(F) * 0.8, ASH)
    for i, (a, c) in enumerate((((-0.18, 0.55, 0.05), (0.24, 1.10, 0.12)), ((0.14, 0.55, -0.16), (-0.16, 1.17, -0.20)), ((0.02, 0.55, 0.18), (0.08, 1.02, -0.28)), ((0.18, 0.58, 0.1), (-0.27, 0.98, 0.10)))):
        b.add(capsule(P, a, c, 0.036, 0.028) + (noise(P, 22, 10 + i) - 0.5) * 0.016, WOOD if i % 2 else ASH)
    return b.done()


def paint(P, N, mat, ao, curv):
    c, r, m = pintar(P, N, mat, ao, curv, {
        STEEL: ('ferro', (0.075, 0.070, 0.066), (0.17, 0.16, 0.15), {'ferrugem': 1.35}), ASH: ('concreto', (0.018, 0.016, 0.015), (0.105, 0.095, 0.088), {'sujeira': 0.2}),
        WOOD: ('madeira', (0.030, 0.020, 0.014), (0.105, 0.070, 0.044), {'fibra': 'y', 'cinza': 0.2}), EMBER: ('concreto', (0.2, 0.04, 0.01), (0.8, 0.25, 0.04), {})}, barro=0.15, poeira=0.2)
    soot = smooth(0.45, 0.95, P[:, 1] + (noise(P, 6, 3) - 0.5) * 0.5) * 0.65
    glow = smooth(0.60, 0.72, fbm(P, 16, 3, 9)) * (P[:, 1] > 0.5) * (np.hypot(P[:, 0], P[:, 2]) < 0.28) * (mat == ASH)
    return mix(mix(c, v(0.014, 0.012, 0.011), soot), v(0.85, 0.20, 0.03), glow), r, m * (1 - soot)
