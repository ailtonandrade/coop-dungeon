"""Outdoor da Sinapse, rasgado: a promessa de vida boa em cima da cidade morta. Frente para +Z."""
import numpy as np
from formas import *
from materiais import pintar
from letreiro import aplica, fonte, simbolo, tela

LO, HI = (-3.65, -0.03, -0.95), (3.65, 7.75, 0.75)
GRID, TRIS, SIZE, TEXEL = 0.028, 5000, 2048, 0.04
FINE, EDGE, AO_STEPS = 0.003, 0.016, (0.025, 0.07, 0.18, 0.4)
STEEL, FACE, BACK, CONCRETE, WOOD = range(5)
CY, WIDE, HIGH = 5.95, 3.45, 1.60


def _desenho(d):
    d.rectangle((0, 0, 1380, 640), (196, 201, 184))
    d.polygon([(0, 640), (0, 420), (560, 640)], (31, 112, 112))
    d.polygon([(1380, 0), (1380, 640), (900, 640), (1160, 0)], (24, 74, 80))
    simbolo(d, 1175, 270, 118, (226, 222, 200), (24, 74, 80))
    d.text((70, 120), 'VIDA PLENA', (20, 58, 62), fonte(158))
    d.text((74, 300), 'RACIÓN Y AGUA PURA PARA TODOS', (150, 58, 34), fonte(58))
    d.text((74, 392), 'SINAPSE CUIDA DE VOS', (20, 58, 62), fonte(58))
    d.text((1175, 480), 'SINAPSE', (226, 222, 200), fonte(64), anchor='mm')


DESENHO = tela(1380, 640, (196, 201, 184), _desenho)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    M = mirror(P)
    b.add(tube(M, (2.05, 0.0, -0.30), (2.05, 7.35, -0.30), 0.135, 0.120, 0.01), STEEL)
    b.add(box(M, (2.05, 0.10, -0.30), (0.40, 0.14, 0.40), 0.03), CONCRETE)
    for h in (4.62, 5.95, 7.25):
        b.add(box(P, (0, h, -0.10), (3.40, 0.060, 0.050), 0.008), STEEL)
    for at in (0.30, 1.15, 2.95):
        b.add(box(M, (at, CY, -0.045), (0.030, 1.55, 0.030), 0.004), STEEL)
    b.add(capsule(M, (2.05, 3.5, -0.30), (0.55, 4.60, -0.15), 0.045), STEEL)
    # Chapas da face: painéis de 1,15 m, um caiu e dois estão soltos.
    col, row = np.floor((x + WIDE) / 1.15), np.floor((y - CY + HIGH) / 1.60)
    bend = 0.32 * smooth(0.9, 0.0, np.hypot(x + 3.4, y - 7.5)) + 0.20 * smooth(0.8, 0.0, np.hypot(x - 1.0, y - 4.4))
    face = np.abs(z - 0.02 - bend - (noise(P, 0.9, 3) - 0.5) * 0.06) - 0.014
    edge = np.maximum(np.abs(x) - WIDE, np.abs(y - CY) - HIGH)
    if detail:
        gap = np.minimum(np.abs((x + WIDE) % 1.15 - 0.575) - 0.575, np.abs((y - CY + HIGH) % 1.60 - 0.80) - 0.80)
        face = face + 0.010 * smooth(-0.012, -0.004, gap)
    torn = np.hypot((x - 1.75) * 0.8, y - 7.35) - 0.52 + (noise(P, 2.6, 6) - 0.5) * 0.7
    lost = box(P, (-0.575, 5.15, 0.1), (0.560, 0.79, 0.5))
    d = np.maximum(np.maximum(face, edge), -np.minimum(torn, np.maximum(lost, -((noise(P, 3, 8) - 0.62) * 0.6))))
    b.add((d * 0.85).astype(F), FACE)
    b.m = np.where((b.m == FACE) & (z < 0.02 + bend), BACK, b.m).astype(np.int8)
    b.add(np.minimum(box(P, (0, CY + HIGH, 0.03), (WIDE + 0.05, 0.045, 0.06), 0.008), np.minimum(box(P, (0, CY - HIGH, 0.03), (WIDE + 0.05, 0.045, 0.06), 0.008), box(M, (WIDE, CY, 0.03), (0.045, HIGH, 0.06), 0.008))), STEEL)
    # Passarela com guarda-corpo e refletores mortos.
    b.add(box(P, (0, 4.18, 0.30), (3.35, 0.025, 0.28), 0.004) + 0.02 * smooth(0.30, 0.46, np.abs((x / 0.09) % 1 - 0.5)), STEEL)
    for at in (-3.2, -1.6, 0.0, 1.6, 3.2):
        b.add(box(P, (at, 4.13, 0.05), (0.028, 0.035, 0.50), 0.004), STEEL)
    for at in (-2.4, -0.8, 0.8, 2.4):
        b.add(capsule(P, (at, 4.18, 0.50), (at, 4.36, 0.66), 0.018), STEEL)
        b.add(box(rot(P, (at, 4.40, 0.66), 'x', -35), (0, 0, 0), (0.15, 0.07, 0.06), 0.015), STEEL)
    b.add(box(rot(P, (2.05, 1.55, -0.13), 'z', 6), (0, 0, 0), (0.42, 0.28, 0.012), 0.006), WOOD)
    return b.done()


def paint(P, N, mat, ao, curv):
    c, r, m = pintar(P, N, mat, ao, curv, {
        STEEL: ('ferro', (0.10, 0.095, 0.09), (0.21, 0.20, 0.19), {'ferrugem': 1.0}), FACE: ('tinta', (0.20, 0.19, 0.16), (0.33, 0.31, 0.27), {'ferrugem': 0.75}),
        BACK: ('ferro', (0.13, 0.125, 0.12), (0.27, 0.26, 0.25), {'ferrugem': 0.8}), CONCRETE: ('concreto', (0.15, 0.143, 0.132), (0.33, 0.315, 0.29), {}),
        WOOD: ('madeira', (0.09, 0.06, 0.036), (0.26, 0.19, 0.12), {'fibra': 'x', 'tabua': 0.3})}, barro=0.5)
    return aplica(c, DESENHO, (P[:, 0] + WIDE) / (2 * WIDE), (P[:, 1] - CY + HIGH) / (2 * HIGH), mat == FACE, P, 0.13), r, m
