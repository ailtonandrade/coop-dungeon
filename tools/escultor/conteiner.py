"""Contêiner de carga (5,7 x 2,6 x 2,56 m), porta em -X, chapa ondulada amassada."""
import numpy as np
from formas import *
from materiais import pintar

PAINT, STEEL, WOOD, DECAL = range(4)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    dent = 0.09 * smooth(0.9, 0.0, np.linalg.norm(P - v(0.9, 1.0, 1.25), axis=1)) + 0.07 * smooth(0.7, 0.0, np.linalg.norm(P - v(-1.4, 1.7, -1.25), axis=1))
    dent = dent + 0.06 * smooth(1.0, 0.0, np.linalg.norm((P - v(0.2, 2.58, 0.2)) * v(0.7, 1, 1), axis=1))
    wave = lambda t: 0.017 * np.clip(np.sin(t * 2 * np.pi / 0.28) * 1.7, -1, 1)
    walls = box(P, (0, 1.30, 0), (2.79, 1.24, 1.21), 0.01)
    long_side = np.abs(z) - 1.205 - wave(x)
    front = x - 2.785 - wave(z)
    roof = y - 2.535 - wave(x) * 0.6
    walls = np.maximum(np.maximum(np.maximum(long_side, front), np.maximum(roof, 0.12 - y)), -2.775 - x)
    b.add((walls + dent).astype(F), PAINT)
    M = P.copy()
    M[:, 2] = np.abs(z)
    frame = np.minimum(np.minimum(box(M, (0, 2.545, 1.225), (2.80, 0.045, 0.045), 0.006), box(M, (0, 0.095, 1.225), (2.80, 0.075, 0.045), 0.006)),
                       np.minimum(box(M, (2.79, 1.30, 1.21), (0.055, 1.28, 0.060), 0.006), box(M, (-2.79, 1.30, 1.21), (0.055, 1.28, 0.060), 0.006)))
    ends = np.minimum(box(P, (-2.79, 2.52, 0), (0.05, 0.065, 1.22), 0.006), np.minimum(box(P, (2.79, 2.53, 0), (0.05, 0.05, 1.22), 0.006), box(P, (0, 0.10, 0), (2.80, 0.07, 1.20), 0.006)))
    b.add((np.minimum(frame, ends) + dent * 0.25).astype(F), PAINT, 0.006)
    corners = P.copy()
    corners[:, 0], corners[:, 2] = np.abs(x) - 2.775, np.abs(z) - 1.205
    corners[:, 1] = np.abs(y - 1.30) - 1.225
    block = box(corners, (0, 0, 0), (0.080, 0.070, 0.070), 0.008)
    block = smax(block, -ellipsoid(corners, (0.085, 0, 0), (0.035, 0.030, 0.042)), 0.004)
    b.add(block.astype(F), STEEL)
    # Porta: duas folhas, dobradiças e quatro varas com alavanca.
    b.cut(box(P, (-2.84, 1.33, 0), (0.035, 1.12, 0.004)), 0.003)
    for at in (-0.88, -0.32, 0.32, 0.88):
        b.add(capsule(P, (-2.845, 0.20, at), (-2.845, 2.45, at), 0.018), STEEL)
        for h in (0.24, 0.95, 1.75, 2.42):
            b.add(box(P, (-2.822, h, at), (0.022, 0.035, 0.040), 0.005), STEEL)
        b.add(capsule(P, (-2.862, 1.08, at), (-2.862, 1.02, at + (0.24 if at < 0 else -0.24)), 0.013), STEEL)
    for h in (0.35, 0.95, 1.65, 2.25):
        b.add(box(M, (-2.835, h, 1.14), (0.018, 0.05, 0.055), 0.006), STEEL)
    label = (np.abs(z) > 1.1) & (np.abs(x - 1.75) < 0.75) & (np.abs(y - 2.10) < 0.16)
    if detail:
        # Número de carga pintado à mão com estêncil: blocos gastos.
        col, row = np.floor((x - 1.0) / 0.15).astype(int), np.floor((y - 1.94) / 0.064).astype(int)
        hole = noise(np.stack([col * 1.7, row * 2.3, np.sign(z) * 3], 1).astype(F), 1.0, 5) > 0.52
        solid = (np.abs(((x - 1.0) / 0.15) % 1 - 0.45) < 0.36) & (~hole | (row == 0) | (row == 4))
        b.m = np.where(label & solid & (b.m == PAINT), DECAL, b.m).astype(np.int8)
        b.d = (b.d + (fbm(P, 12, 3, 4) - 0.5) * 0.008).astype(F)
    return b.done()


def paint(P, N, mat, ao, curv, dark, light):
    return pintar(P, N, mat, ao, curv, {
        PAINT: ('tinta', dark, light, {'ferrugem': 0.72}), STEEL: ('ferro', (0.11, 0.10, 0.095), (0.22, 0.21, 0.20), {'ferrugem': 0.9}),
        DECAL: ('tinta', (0.33, 0.32, 0.29), (0.46, 0.45, 0.41), {'ferrugem': 0.55})}, barro=0.55)
