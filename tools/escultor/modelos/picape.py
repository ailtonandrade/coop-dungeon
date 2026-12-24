"""Picape velha de duas cores, caçamba vazia de assoalho de tábua. Frente para +Z.
A borda da caçamba (1,20 m) e o assoalho (0,72 m) são medidas do jogo: o herói pula para dentro."""
import numpy as np
from formas import *
from veiculo import *

LO, HI = (-1.08, -0.02, -2.52), (1.08, 1.84, 2.56)
GRID, TRIS, SIZE, TEXEL = 0.018, 7500, 2048, 0.022
FINE, EDGE, AO_STEPS = 0.0025, 0.012, (0.02, 0.06, 0.14, 0.32)
FRONT, REAR, HUB = 1.52, -1.42, 0.36
RIM, FLOOR = 1.20, 0.72


def _cabin(P, k):
    return loft(P, [(1.02 - k * 6, 0, 0.17, 0.840 - k, 0.89 - k), (1.18, 0, 0.16, 0.825 - k, 0.83 - k), (1.45, 0, 0.09, 0.765 - k, 0.68 - k),
                    (1.66, 0, 0.04, 0.705 - k, 0.565 - k), (1.76 - k, 0, 0.03, 0.640 - k, 0.48 - k)], axis=1, r=0.09, cap=0.03)


def shape(P, detail):
    Q = P.copy()
    Q[:, 1] += (noise(P, 1.5, 6) - 0.5) * 0.030 * smooth(-0.6, 0.0, P[:, 2])
    hit = smooth(0.60, 0.0, np.linalg.norm(P - v(-0.85, 0.80, 2.15), axis=1))
    Q[:, 0] -= hit * 0.13
    Q[:, 2] += hit * 0.10
    side_hit = smooth(0.45, 0.0, np.linalg.norm(P - v(0.98, 0.78, -1.05), axis=1))
    Q[:, 0] += side_hit * 0.055
    M = mirror(Q)
    x, y, z = Q.T
    ax = np.abs(x)
    b = Build(P)
    # Frente e cabine.
    nose = loft(Q, [(-0.72, 0, 0.80, 0.895, 0.375, 0.05), (0.60, 0, 0.80, 0.905, 0.375, 0.06), (1.10, 0, 0.785, 0.905, 0.365, 0.08), (1.9, 0, 0.765, 0.890, 0.335, 0.09),
                    (2.22, 0, 0.750, 0.860, 0.300, 0.08), (2.31, 0, 0.745, 0.82, 0.27, 0.06)], r=0.08, cap=0.03)
    nose = nose - 0.018 * smooth(0.16, 0.05, np.abs(ax - 0.62)) * smooth(0.95, 1.08, y) * (z > 0.95)
    body = smin(nose, _cabin(Q, 0.0), 0.03)
    # Caçamba: caixa aberta com borda larga.
    bed = loft(Q, [(-2.40, 0, 0.82, 0.900, 0.380, 0.03), (-0.76, 0, 0.82, 0.905, 0.380, 0.03)], r=0.03, cap=0.015)
    bed = smax(bed, -box(Q, (0, FLOOR + 0.6, -1.58), (0.825, 0.6, 0.745), 0.03), 0.012)
    b.add(np.minimum(body, bed).astype(F), PAINT)
    if detail:
        door = (ax > 0.60) & (z > -0.62) & (z < 0.84)
        seam = frestas(x, y, z, [
            (door & (y > 0.50) & (y < 1.16), np.minimum(np.abs(z + 0.60), np.abs(z - 0.80 + 0.10 * smooth(0.75, 0.5, y)))),
            (door, np.abs(y - 0.51)), ((y > 1.0) & (z > 0.95), np.minimum(np.abs(ax - 0.76), np.abs(z - 1.00))),
            ((z < -2.35) & (y > 0.70), np.abs(ax - 0.80)), ((z < -2.35) & (ax < 0.80), np.abs(y - 0.71))])
        b.d = (b.d + 0.010 * smooth(0.008, 0.003, seam) * (b.m == PAINT) + (fbm(P, 9, 3, 21) - 0.5) * 0.009).astype(F)
        rib = smooth(0.35, 0.10, np.abs(((z + 0.02) / 0.15) % 1 - 0.5))
        b.d = (b.d - 0.006 * rib * (y > FLOOR + 0.02) * (y < RIM - 0.08) * (ax < 0.84) * (z < -0.86) * (z > -2.30)).astype(F)
    # Friso e saia de outra cor.
    b.m = np.where((b.m == PAINT) & (y < 0.80 + 0.012 * np.sin(z * 2)) & (ax > 0.5), SECOND, b.m).astype(np.int8)
    b.add(box(M, (0.908, 0.80, 0.0), (0.010, 0.016, 2.18), 0.006).astype(F), STEEL)
    # Assoalho de tábua.
    planks = box(Q, (0, FLOOR, -1.58), (0.835, 0.014, 0.75), 0.003)
    if detail:
        planks = planks + 0.010 * smooth(0.010, 0.004, np.abs(((x / 0.16) + 0.5) % 1 - 0.5) * 0.16) + (fbm(P, (60, 60, 4), 3, 3) - 0.5) * 0.005
    b.add(planks.astype(F), WOOD)
    # Interior, janelas, caixas de roda.
    inside = smin(_cabin(Q, 0.045), box(Q, (0, 0.92, 0.18), (0.80, 0.34, 0.70), 0.06), 0.05)
    b.cut(inside, 0.01, CABIN)
    b.cut(prism(M, 'x', [(1.18, 0.74), (1.18, -0.46), (1.62, -0.38), (1.62, 0.30)], 0.45, 1.3, 0.03), 0.006)
    b.cut(prism(Q, 'z', [(-0.72, 1.19), (0.72, 1.19), (0.62, 1.64), (-0.62, 1.64)], 0.30, 1.5, 0.04), 0.006)
    b.cut(prism(Q, 'z', [(-0.60, 1.27), (0.60, 1.27), (0.55, 1.61), (-0.55, 1.61)], -0.95, -0.25, 0.04), 0.006)
    for at in (FRONT, REAR):
        b.cut(tube(M, (0.55, HUB + 0.03, at), (1.3, HUB + 0.03, at), 0.445), 0.012, STEEL)
        # Caixa de roda fechada por dentro da caçamba.
        hump = np.maximum(tube(M, (0.525, HUB + 0.03, at), (0.87, HUB + 0.03, at), 0.475, r=0.02), -tube(M, (0.55, HUB + 0.03, at), (1.3, HUB + 0.03, at), 0.445))
        if at == REAR:
            b.add(np.maximum(hump, 0.60 - y).astype(F), PAINT)
        b.add(np.maximum(ring(M, (0.900, HUB + 0.03, at), 'x', 0.455, 0.018), 0.36 - y).astype(F), SECOND, 0.012)
    # Vidro: traseiro inteiro, para-brisa com um rombo.
    shell = np.abs(_cabin(Q, 0.032)) - 0.021
    b.add(np.maximum(shell, prism(Q, 'z', [(-0.64, 1.23), (0.64, 1.23), (0.58, 1.65), (-0.58, 1.65)], -1.0, -0.2)).astype(F), GLASS)
    hole = np.hypot(x - 0.26, (y - 1.42) * 1.2) - 0.30 + (noise(P, 7, 5) - 0.5) * 0.24
    b.add(np.maximum(np.maximum(shell, prism(Q, 'z', [(-0.76, 1.15), (0.76, 1.15), (0.65, 1.68), (-0.65, 1.68)], 0.35, 1.5)), -hole).astype(F), GLASS)
    # Banco inteiriço, painel e volante.
    b.add(box(Q, (0, 0.86, 0.02), (0.70, 0.10, 0.28), 0.06), SEAT)
    b.add(box(rot(Q, (0, 1.15, -0.32), 'x', -10), (0, 0, 0), (0.69, 0.27, 0.07), 0.06), SEAT, 0.03)
    b.add(box(Q, (0, 1.06, 0.74), (0.76, 0.10, 0.13), 0.05), BLACK)
    b.add(ring(rot(Q, (0.36, 1.16, 0.50), 'x', 58), (0, 0, 0), 'y', 0.19, 0.016), BLACK)
    b.add(capsule(Q, (0.36, 1.16, 0.50), (0.36, 1.04, 0.70), 0.022), BLACK)
    # Grade, faróis redondos, para-choques, lanternas, placa, retrovisor.
    b.cut(box(Q, (0, 0.80, 2.31), (0.75, 0.125, 0.045), 0.02), 0.005, BLACK)
    bars = np.minimum(np.abs(((y - 0.80) / 0.055) % 1 - 0.5) * 0.055 - 0.009, np.abs(((x) / 0.24) % 1 - 0.5) * 0.24 - 0.009)
    b.add(np.maximum(bars, box(Q, (0, 0.80, 2.285), (0.44, 0.12, 0.016))).astype(F), STEEL)
    b.add(tube(Q, (0.60, 0.80, 2.25), (0.60, 0.80, 2.315), 0.100, r=0.02), LAMP)
    b.add(ring(M, (0.60, 0.80, 2.30), 'z', 0.108, 0.014), STEEL)
    b.add(loft(Q, [(-0.93, 0.545, 2.24, 0.075, 0.04), (-0.70, 0.545, 2.355, 0.080, 0.04), (0.70, 0.545, 2.355, 0.080, 0.04), (0.93, 0.545, 2.24, 0.075, 0.04)], axis=0, r=0.025, cap=0.02), STEEL)
    rear = rot(Q, (0, 0.50, -2.44), 'z', 3)
    b.add(box(rear, (0, 0, 0), (0.90, 0.070, 0.045), 0.025), STEEL)
    b.add(box(M, (0.852, 0.96, -2.40), (0.042, 0.135, 0.020), 0.010), TAIL)
    b.add(box(Q, (0, 0.62, -2.41), (0.20, 0.060, 0.010), 0.004), STEEL)
    b.add(capsule(Q, (0.86, 1.19, 0.66), (1.00, 1.27, 0.68), 0.013), BLACK)
    b.add(box(Q, (1.005, 1.34, 0.68), (0.022, 0.105, 0.075), 0.02), BLACK)
    b.add(box(M, (0.915, 1.06, -0.47), (0.014, 0.014, 0.070), 0.008), STEEL)
    for sx, at, flat in ((1, FRONT, 0.0), (-1, FRONT, 0.055), (1, REAR, 0.0), (-1, REAR, 0.0)):
        roda(b, P, sx, 0.78, at, HUB, 0.22, detail, flat)
    for at in (FRONT, REAR):
        b.add(tube(P, (-0.70, HUB, at), (0.70, HUB, at), 0.042), STEEL)
    b.add(box(M, (0.38, 0.42, -0.1), (0.045, 0.06, 2.1), 0.008), STEEL)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintura(P, N, mat, ao, curv, ((0.055, 0.150, 0.165), (0.150, 0.265, 0.270)), ((0.30, 0.285, 0.25), (0.46, 0.445, 0.40)), 1.0)
