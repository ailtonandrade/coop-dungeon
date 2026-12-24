"""Barraco de favela erguido com o que sobrou: compensado, zinco, porta de carro, lona. Porta em +Z."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-2.35, -0.03, -1.95), (2.35, 3.05, 2.35)
GRID, TRIS, SIZE, TEXEL = 0.024, 5400, 2048, 0.03
FINE, EDGE, AO_STEPS = 0.003, 0.014, (0.02, 0.07, 0.18, 0.4)
ZINC, PLY, WOOD, TARP, BLUE, TIRE, DARK = range(7)


def _onda(t, step=0.13, deep=0.016):
    return deep * np.sin(t * 2 * np.pi / step)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    slope = 2.42 + 0.13 * z
    # Quatro paredes de chapas diferentes, cada chapa com sua folga e inclinação.
    def wall(axis, at, start, wide, high, kind, tilt, seed):
        o = 2 if axis == 0 else 0
        t = P[:, o] - start
        lean = tilt * (y - 1.0) * 0.02
        thick = 0.013 if kind == ZINC else 0.011
        d = np.abs(P[:, axis] - at - lean - (_onda(t) if kind == ZINC else 0) - (noise(P, 1.3, seed) - 0.5) * 0.05) - thick
        ragged = (noise(P, 7, seed + 2) - 0.5) * (0.06 if kind != ZINC else 0.02)
        return np.maximum(np.maximum(d, np.abs(t) - wide + ragged), np.maximum(y - np.minimum(high, slope), 0.02 - y) + ragged)
    for a, at, s, w, h, k, t, seed in (
            (0, -1.80, -0.85, 0.82, 2.4, ZINC, 1.0, 1), (0, -1.83, 0.72, 0.86, 2.2, PLY, -0.7, 2),
            (0, 1.80, -0.80, 0.78, 2.3, PLY, 0.6, 3), (0, 1.84, 0.78, 0.84, 2.5, BLUE, -1.0, 4),
            (2, -1.50, -1.05, 0.80, 2.3, BLUE, 0.6, 5), (2, -1.53, 0.55, 0.88, 2.3, ZINC, -0.8, 6), (2, -1.48, 1.50, 0.36, 2.0, PLY, 0.4, 7),
            (2, 1.50, -1.20, 0.66, 2.6, ZINC, 0.7, 8), (2, 1.52, 1.12, 0.72, 2.6, PLY, -0.6, 9)):
        b.add(wall(a, at, s, w, h, k, t, seed).astype(F), k)
    # Vão de janela tapado com ripas.
    b.cut(box(P, (1.84, 1.48, 0.70), (0.20, 0.32, 0.42), 0.02), 0.004)
    for h, t in ((1.32, 4), (1.62, -7)):
        b.add(box(rot(P, (1.90, h, 0.70), 'x', t), (0, 0, 0), (0.014, 0.050, 0.60), 0.004), WOOD)
    # Esteios.
    for px, pz, top in ((-1.74, -1.44, 2.28), (1.74, -1.44, 2.28), (-1.74, 1.44, 2.64), (1.74, 1.44, 2.64), (-0.52, 1.50, 2.62), (0.38, 1.50, 2.62), (-1.95, 2.20, 2.55), (1.95, 2.18, 2.50)):
        b.add(tube(P, (px, 0.0, pz), (px + 0.03, top, pz), 0.045, 0.038, 0.006), WOOD)
    for h in (0.45, 1.75):
        for at in (-1.72, 1.72):
            b.add(box(P, (at, h, 0), (0.022, 0.040, 1.46), 0.004), WOOD)
        b.add(box(P, (0, h, -1.44), (1.74, 0.040, 0.022), 0.004), WOOD)
    b.add(box(P, (-0.07, 2.06, 1.53), (0.55, 0.05, 0.03), 0.006), WOOD)
    # Telhado: três chapas de zinco sobrepostas e um beiral de lona.
    for i, (px, lift, turn, k) in enumerate(((-1.35, 0.03, 2, ZINC), (0.0, 0.055, -2, BLUE), (1.35, 0.03, 1, ZINC))):
        R = rot(P, (px, 2.44 + lift, 0.0), 'x', -7.4)
        R = rot(R, (0, 0, 0), 'y', turn)
        sag = 0.03 * np.cos(R[:, 0] * 1.5) + (noise(P, 1.6, 30 + i) - 0.5) * 0.07
        d = np.abs(R[:, 1] - _onda(R[:, 0]) + sag - 0.02) - 0.012
        rag = (noise(P, 5, 40 + i) - 0.5) * 0.08
        b.add(np.maximum(d, np.maximum(np.abs(R[:, 0]) - 0.78, np.abs(R[:, 2] - 0.02) - 1.72 + rag)).astype(F), k)
    fall = 2.62 - 0.05 * (z - 1.6) - 0.16 * np.sin(np.clip((x + 1.95) / 3.9, 0, 1) * np.pi) * smooth(1.6, 2.25, z)
    cloth = np.abs(y - fall - (noise(P, 4, 50) - 0.5) * 0.05) - 0.012
    hole = np.hypot(x - 0.9, z - 2.0) - 0.14 + (noise(P, 9, 51) - 0.5) * 0.12
    b.add(np.maximum(np.maximum(cloth, np.maximum(np.abs(x) - 2.05, np.maximum(1.45 - z, z - 2.24 + (noise(P, 6, 52) - 0.5) * 0.12))), -hole).astype(F) * 0.85, TARP)
    # Pesos em cima: pneu, pedras; cama e prateleira dentro.
    T = rot(P, (-0.75, 2.62, -0.45), 'x', -7)
    b.add(ring(T, (0, 0, 0), 'y', 0.25, 0.085), TIRE)
    for c, r in (((0.85, 2.60, 0.65), 0.13), ((1.55, 2.55, -0.9), 0.11), ((-1.6, 2.66, 0.9), 0.12)):
        b.add((np.linalg.norm((P - v(*c)) * v(1, 1.4, 1), axis=1) - r + (noise(P, 6, 60) - 0.5) * 0.07).astype(F) * 0.7, DARK)
    b.add(box(P, (-1.25, 0.24, -0.55), (0.42, 0.10, 0.88), 0.07) + (noise(P, 4, 70) - 0.5) * 0.04, TARP)
    b.add(box(P, (-1.25, 0.09, -0.55), (0.46, 0.05, 0.92), 0.01), WOOD)
    b.add(box(P, (1.15, 1.05, -1.34), (0.52, 0.018, 0.15), 0.004), WOOD)
    if detail:
        nails = np.hypot((P[:, 0] + P[:, 2]) % 0.33 - 0.165, y % 0.58 - 0.29) - 0.010
        b.d = (b.d - 0.004 * smooth(0.004, 0.0, nails) + (fbm(P, 30, 3, 5) - 0.5) * 0.004).astype(F)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {
        ZINC: ('ferro', (0.17, 0.17, 0.165), (0.34, 0.34, 0.33), {'ferrugem': 1.0}), BLUE: ('tinta', (0.050, 0.120, 0.150), (0.120, 0.215, 0.250), {'ferrugem': 0.95}),
        PLY: ('madeira', (0.105, 0.066, 0.038), (0.300, 0.205, 0.125), {'fibra': 'y', 'tabua': 0.9, 'cinza': 0.45}),
        WOOD: ('madeira', (0.080, 0.052, 0.032), (0.235, 0.165, 0.105), {'fibra': 'y', 'tabua': 0.12}),
        TARP: ('pano', (0.075, 0.070, 0.045), (0.170, 0.155, 0.105), {}), TIRE: ('borracha', (0.017, 0.0165, 0.016), (0.062, 0.058, 0.054), {}),
        DARK: ('concreto', (0.12, 0.112, 0.10), (0.28, 0.262, 0.235), {})}, barro=0.55)
