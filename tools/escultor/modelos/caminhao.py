"""Caminhão baú abandonado: cabine por cima do motor, baú de chapa amassado, porta traseira de enrolar
emperrada. Frente para +Z."""
import numpy as np
from formas import *
from veiculo import *

LO, HI = (-1.34, -0.02, -3.05), (1.34, 2.90, 2.35)
GRID, TRIS, SIZE, TEXEL = 0.024, 8000, 2048, 0.03
FINE, EDGE, AO_STEPS = 0.003, 0.016, (0.025, 0.07, 0.16, 0.36)
FRONT, REAR, HUB = 1.45, -1.80, 0.38


def _cab(P, k):
    return loft(P, [(0.50, 0, 1.42, 1.00 - k, 0.76 - k), (1.15, 0, 1.42, 1.01 - k, 0.76 - k), (1.32, 0, 1.40, 1.00 - k, 0.72 - k),
                    (1.95, 0, 1.24, 0.93 - k, 0.54 - k), (2.12 - k, 0, 1.18, 0.87 - k, 0.44 - k)], axis=1, r=0.12, cap=0.05)


def shape(P, detail):
    Q = P.copy()
    hit = smooth(0.75, 0.0, np.linalg.norm(P - v(1.1, 1.9, -1.2), axis=1)) * 0.10 + smooth(0.6, 0.0, np.linalg.norm(P - v(-1.1, 1.2, -2.2), axis=1)) * -0.08
    Q[:, 0] += hit
    Q[:, 1] += (noise(P, 1.1, 3) - 0.5) * 0.04
    M = mirror(Q)
    x, y, z = Q.T
    ax = np.abs(x)
    b = Build(P)
    trunk = loft(Q, [(-2.88, 0, 1.71, 1.18, 1.05, 0.04), (0.55, 0, 1.71, 1.18, 1.05, 0.04)], r=0.04, cap=0.03)
    if detail:
        trunk = trunk - 0.006 * smooth(0.35, 0.1, np.abs((z / 0.42) % 1 - 0.5)) * (ax > 1.1) * (y > 0.9) * (y < 2.55)
        rivet = np.hypot((z % 0.105) - 0.0525, np.minimum(np.abs(y - 0.83), np.abs(y - 2.60))) - 0.010
        trunk = trunk - 0.006 * smooth(0.004, 0.0, rivet) * (ax > 1.1)
    b.add(trunk.astype(F), SECOND)
    for h in (0.70, 2.70):
        b.add(box(M, (1.175, h, -1.165), (0.025, 0.055, 1.73), 0.01).astype(F), STEEL)
    # Faixa pintada na lateral.
    band = (ax > 1.12) & (np.abs(y - 1.35 - 0.16 * np.clip(z + 1.0, 0, 1)) < 0.17)
    b.m = np.where((b.m == SECOND) & band, PAINT, b.m).astype(np.int8)
    # Fundo aberto pela metade: porta de enrolar emperrada.
    b.cut(box(Q, (0, 1.70, -2.60), (1.05, 0.88, 0.62), 0.02), 0.01, CABIN)
    roll = np.abs(z + 2.82) - 0.018
    if detail:
        roll = roll + 0.012 * smooth(0.10, 0.03, np.abs((y / 0.13) % 1 - 0.5))
    slope = 1.62 + 0.10 * x
    b.add(np.maximum(np.maximum(roll, ax - 1.06), np.maximum(slope - y, y - 2.58)).astype(F), STEEL)
    cab = _cab(Q, 0.0)
    if detail:
        seam = frestas(x, y, z, [((ax > 0.8) & (y > 0.62) & (y < 1.95), np.minimum(np.abs(z - 0.86), np.abs(z - 1.84 + 0.45 * np.maximum(y - 1.3, 0)))),
                                 ((z > 1.9) & (ax < 0.8), np.abs(y - 1.18))])
        cab = cab + 0.012 * smooth(0.010, 0.004, seam) + (fbm(P, 8, 3, 21) - 0.5) * 0.012
    b.add(cab.astype(F), PAINT)
    b.cut(_cab(Q, 0.05) + np.maximum(0.80 - y, 0) * 3, 0.01, CABIN)
    b.cut(prism(Q, 'z', [(-0.86, 1.30), (0.86, 1.30), (0.78, 1.92), (-0.78, 1.92)], 1.5, 2.6, 0.05), 0.008)
    b.cut(prism(M, 'x', [(1.30, 1.80), (1.30, 0.92), (1.90, 0.92), (1.90, 1.56)], 0.6, 1.4, 0.04), 0.008)
    shell = np.abs(_cab(Q, 0.040)) - 0.026
    hole = np.hypot(x + 0.35, (y - 1.62) * 1.2) - 0.34 + (noise(P, 6, 5) - 0.5) * 0.30
    b.add(np.maximum(np.maximum(shell, prism(Q, 'z', [(-0.90, 1.26), (0.90, 1.26), (0.81, 1.96), (-0.81, 1.96)], 1.5, 2.6)), -hole).astype(F), GLASS)
    for at in (-0.42, 0.42):
        b.add(box(Q, (at, 0.95, 1.05), (0.27, 0.11, 0.26), 0.05), SEAT)
        b.add(box(Q, (at, 1.32, 0.84), (0.26, 0.34, 0.07), 0.05), SEAT, 0.03)
    b.add(box(Q, (0, 1.17, 1.82), (0.86, 0.12, 0.17), 0.05), BLACK)
    b.add(ring(rot(Q, (0.42, 1.34, 1.56), 'x', 35), (0, 0, 0), 'y', 0.22, 0.018), BLACK)
    b.add(capsule(Q, (0.42, 1.34, 1.56), (0.42, 1.10, 1.74), 0.024), BLACK)
    # Grade, faróis, para-choque, retrovisores, degrau, tanque.
    b.cut(box(Q, (0, 0.92, 2.18), (0.62, 0.14, 0.05), 0.02), 0.006, BLACK)
    slats = np.abs(((y - 0.92) / 0.07) % 1 - 0.5) * 0.07 - 0.012
    b.add(np.maximum(slats, box(Q, (0, 0.92, 2.155), (0.60, 0.14, 0.020))).astype(F), STEEL)
    b.add(box(M, (0.80, 0.92, 2.15), (0.115, 0.095, 0.045), 0.02), LAMP)
    b.add(loft(Q, [(-1.02, 0.62, 2.10, 0.11, 0.05), (-0.80, 0.62, 2.23, 0.115, 0.05), (0.80, 0.60, 2.23, 0.115, 0.05), (1.02, 0.58, 2.10, 0.11, 0.05)], axis=0, r=0.03, cap=0.02), BLACK)
    b.add(capsule(M, (0.96, 1.80, 1.78), (1.20, 1.76, 1.88), 0.014), BLACK)
    b.add(box(M, (1.215, 1.56, 1.88), (0.028, 0.18, 0.09), 0.02), BLACK)
    b.add(tube(Q, (1.02, 0.56, -0.60), (1.02, 0.56, 0.18), 0.20, r=0.03), STEEL)
    b.add(box(Q, (-1.0, 0.56, -0.25), (0.13, 0.17, 0.36), 0.02), STEEL)
    b.add(box(M, (0.42, 0.55, -0.6), (0.05, 0.08, 2.2), 0.01), STEEL)
    b.add(box(Q, (0, 0.52, -2.86), (1.10, 0.055, 0.045), 0.015), STEEL)
    b.add(box(M, (0.98, 0.64, -2.89), (0.12, 0.05, 0.025), 0.01), TAIL)
    for at in (FRONT, REAR):
        arch = tube(M, (0.50, HUB + 0.03, at), (1.5, HUB + 0.03, at), 0.48)
        b.cut(arch, 0.012, STEEL)
        if at == REAR:
            b.add(np.maximum(np.maximum(tube(M, (0.47, HUB + 0.03, at), (1.15, HUB + 0.03, at), 0.515, r=0.02), -arch), 0.70 - y).astype(F), CABIN)
    for sx, at, flat in ((1, FRONT, 0.06), (-1, FRONT, 0.0), (1, REAR, 0.0), (-1, REAR, 0.045)):
        roda(b, P, sx, 0.88, at, HUB, 0.24, detail, flat, 6)
        if at == REAR:
            roda(b, P, sx, 0.62, at, HUB, 0.20, detail, flat, 6)
    for at in (FRONT, REAR):
        b.add(tube(P, (-0.80, HUB, at), (0.80, HUB, at), 0.055), STEEL)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintura(P, N, mat, ao, curv, ((0.170, 0.110, 0.018), (0.330, 0.235, 0.070)), ((0.265, 0.255, 0.225), (0.42, 0.405, 0.365)), 1.0)
