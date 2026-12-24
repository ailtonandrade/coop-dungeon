"""Ônibus urbano queimado: janelas sem vidro, algumas tapadas com tábua, portas abertas. Frente para +Z."""
import numpy as np
from formas import *
from veiculo import *

LO, HI = (-1.42, -0.02, -4.95), (1.42, 3.22, 4.95)
GRID, TRIS, SIZE, TEXEL = 0.032, 6000, 2048, 0.045
FINE, EDGE, AO_STEPS = 0.004, 0.02, (0.03, 0.09, 0.22, 0.5)
HUB, AXLES = 0.47, (3.05, -2.55)


def _hull(P, k):
    return loft(P, [(-4.80 + k, 0, 1.72, 1.17 - k, 1.30 - k), (-4.45, 0, 1.72, 1.23 - k, 1.33 - k), (4.35, 0, 1.72, 1.23 - k, 1.33 - k), (4.82 - k, 0, 1.68, 1.16 - k, 1.25 - k)], r=0.16, cap=0.09)


def shape(P, detail):
    Q = P.copy()
    Q[:, 0] += smooth(1.3, 0.0, np.linalg.norm(P - v(1.2, 2.3, -3.4), axis=1)) * 0.13 - smooth(1.0, 0.0, np.linalg.norm(P - v(-1.2, 1.1, 1.5), axis=1)) * 0.10
    Q[:, 1] += smooth(2.0, 0.0, np.linalg.norm(P - v(0.2, 3.0, -1.0), axis=1)) * 0.16 + (noise(P, 0.8, 3) - 0.5) * 0.05
    M = mirror(Q)
    x, y, z = Q.T
    ax = np.abs(x)
    b = Build(P)
    skin = _hull(Q, 0.0)
    if detail:
        seam = np.minimum(np.abs((z + 0.6) % 1.2 - 0.6), np.abs(y - 1.36))
        skin = skin + 0.009 * smooth(0.011, 0.004, seam) * (y < 2.95) + (fbm(P, 6, 3, 21) - 0.5) * 0.014
    b.add(skin.astype(F), PAINT)
    b.m = np.where((b.m == PAINT) & (np.abs(y - 1.18) < 0.20), SECOND, b.m).astype(np.int8)
    inside = smax(_hull(Q, 0.055), 0.80 - y, 0.02)
    b.cut(inside, 0.01, CABIN)
    # Janelas: vão que se repete a cada 1,2 m.
    cell = np.floor((z + 0.6) / 1.2)
    lz = (z + 0.6) % 1.2 - 0.6
    b.cut(np.maximum(box(np.stack([ax, y, lz], 1), (1.2, 2.02, 0), (0.22, 0.44, 0.53), 0.07), np.abs(z) - 4.2), 0.012, STEEL)
    b.cut(box(Q, (0, 2.02, 4.8), (0.98, 0.60, 0.40), 0.10), 0.012, BLACK)
    b.cut(box(Q, (0, 2.15, -4.8), (0.85, 0.40, 0.40), 0.10), 0.012, BLACK)
    for at in (3.98, 0.60):
        b.cut(box(Q, (1.2, 1.58, at), (0.24, 1.02, 0.44), 0.04), 0.012, STEEL)
    for at, turn in ((4.38, 62), (3.58, -70), (1.00, 58)):
        R = rot(Q, (1.17, 1.58, at), 'y', turn)
        leaf = np.maximum(box(R, (0, 0, -0.18 if turn > 0 else 0.18), (0.018, 0.98, 0.20), 0.01), -box(R, (0, 0.25, -0.18 if turn > 0 else 0.18), (0.05, 0.62, 0.14), 0.03))
        b.add(leaf, STEEL)
    # Vidro estilhaçado que sobrou e tábuas de quem morou aqui.
    left = noise(np.stack([cell * 3.7, np.sign(x) * 5, cell * 0], 1).astype(F), 1.0, 9)
    shard = np.maximum(np.abs(ax - 1.205) - 0.006, np.maximum(np.maximum(np.abs(lz) - 0.52, np.abs(y - 2.02) - 0.43), (y - 1.72) - (noise(P, 5, 14) - 0.4) * 1.1))
    b.add(np.where((np.abs(z) < 4.2) & (left < 0.55), shard, 1.0).astype(F), GLASS)
    for at, tilt in ((2.0, 3), (1.75, -4), (2.24, 1)):
        b.add(box(rot(Q, (-1.25, at, -1.2), 'x', tilt), (0, 0, 0), (0.018, 0.105, 1.15), 0.006), WOOD)
    b.add(box(rot(Q, (1.25, 2.0, -2.4), 'x', -6), (0, 0, 0), (0.014, 0.42, 0.60), 0.006), WOOD)
    # Bancos, volante, canos.
    seat = np.stack([ax - 0.72, y, (z + 0.42) % 0.84 - 0.42], 1).astype(F)
    rows = np.minimum(box(seat, (0, 1.20, 0.05), (0.38, 0.055, 0.21), 0.04), box(rot(seat, (0, 1.52, -0.19), 'x', -8), (0, 0, 0), (0.38, 0.34, 0.035), 0.03))
    gone = noise(np.stack([np.floor((z + 0.42) / 0.84) * 2.3, np.sign(x) * 4, z * 0], 1).astype(F), 1.0, 6) > 0.62
    b.add(np.where((np.abs(z + 0.9) < 3.3) & ~gone & ~((x > 0) & (np.abs(z - 0.6) < 0.7)), rows, 1.0).astype(F), SEAT)
    for at in (-3.0, -1.2, 0.0, 1.6):
        b.add(capsule(Q, (0.40, 0.82, at), (0.40, 2.95, at), 0.017), STEEL)
    b.add(capsule(M, (0.55, 2.62, -4.2), (0.55, 2.62, 3.2), 0.015), STEEL)
    b.add(box(Q, (-0.45, 1.25, 4.35), (0.62, 0.30, 0.22), 0.08), BLACK)
    b.add(ring(rot(Q, (-0.55, 1.62, 4.02), 'x', 28), (0, 0, 0), 'y', 0.25, 0.018), BLACK)
    # Letreiro, faróis, para-choque, saída de teto.
    b.add(box(Q, (0, 2.79, 4.72), (0.86, 0.13, 0.10), 0.03), BLACK)
    b.add(box(M, (0.88, 1.02, 4.76), (0.17, 0.11, 0.05), 0.03), LAMP)
    b.add(box(M, (1.00, 1.15, -4.80), (0.08, 0.20, 0.03), 0.02), TAIL)
    b.add(loft(Q, [(-1.24, 0.60, 4.62, 0.16, 0.06), (-0.95, 0.60, 4.84, 0.17, 0.06), (0.95, 0.60, 4.84, 0.17, 0.06), (1.24, 0.56, 4.62, 0.16, 0.06)], axis=0, r=0.04, cap=0.02), BLACK)
    b.add(box(Q, (0, 0.62, -4.84), (1.18, 0.14, 0.06), 0.03), BLACK)
    for at in (-2.9, 1.9):
        b.add(box(rot(Q, (0, 3.07, at), 'x', 5), (0, 0, 0), (0.36, 0.05, 0.36), 0.03), STEEL)
    b.add(box(Q, (0, 0.62, 0), (0.95, 0.12, 4.4), 0.03), STEEL)
    for at in AXLES:
        b.cut(tube(M, (0.70, HUB + 0.02, at), (1.6, HUB + 0.02, at), 0.60), 0.015, STEEL)
        b.add(tube(P, (-1.0, HUB, at), (1.0, HUB, at), 0.07), STEEL)
    for sx, at, flat in ((1, AXLES[0], 0.09), (-1, AXLES[0], 0.05), (1, AXLES[1], 0.0), (-1, AXLES[1], 0.10)):
        roda(b, P, sx, 1.02, at, HUB, 0.27, detail, flat, 8)
    return b.done()


def paint(P, N, mat, ao, curv):
    c, r, m = pintura(P, N, mat, ao, curv, ((0.225, 0.205, 0.160), (0.385, 0.355, 0.285)), ((0.035, 0.105, 0.110), (0.075, 0.170, 0.175)), 0.95)
    # Fogo: o fundo do ônibus ficou preto, com fuligem subindo das janelas.
    soot = smooth(0.40, 0.75, fbm(P, 0.9, 4, 31) * 0.6 + 0.5 * smooth(0.5, -4.0, P[:, 2]) + 0.22 * smooth(2.0, 3.0, P[:, 1]))
    return mix(c, v(0.016, 0.014, 0.013), soot * 0.86), np.maximum(r, soot * 0.9), m * (1 - soot)
