"""Faca de lâmina reafiada em pedra, cabo enrolado de cordão. Ponta para +Z."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.045, -0.025, -0.085), (0.045, 0.025, 0.36)
GRID, TRIS, SIZE, TEXEL = 0.0028, 900, 512, 0.002
FINE, EDGE, AO_STEPS = 0.0004, 0.0018, (0.003, 0.008, 0.02, 0.045)
STEEL, CORD, BRASS = range(3)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    edge = 0.0185 - 0.0165 * smooth(0.24, 0.345, z) ** 1.5
    back = 0.0165 - 0.012 * smooth(0.26, 0.345, z)
    blade = np.maximum(np.maximum(x - edge, -back - x), np.maximum(0.055 - z, z - 0.347))
    thick = 0.0030 - 0.0026 * smooth(0.002, 0.018, x)
    if detail:
        nick = 0.0022 * smooth(0.70, 0.80, noise(P, (1, 1, 95), 7))
        blade = blade + nick * (x > 0.010)
        thick = thick - 0.0010 * smooth(0.0045, 0.003, np.abs(x + 0.004)) * (z < 0.24) * (z > 0.08) + (fbm(P, (400, 400, 60), 3, 2) - 0.5) * 0.0004
    b.add(smax(blade, np.abs(y) - thick, 0.0004).astype(F), STEEL)
    b.add(box(P, (0, 0, 0.055), (0.034, 0.0085, 0.0055), 0.003), BRASS)
    hand = loft(P, [(-0.068, 0, 0, 0.0145, 0.0115), (-0.01, 0, 0, 0.0165, 0.0125), (0.052, 0, 0, 0.0140, 0.0110)], axis=2, r=0.0095, cap=0.004)
    if detail:
        hand = hand - 0.0014 * np.abs(np.sin((z * 1.0 + np.arctan2(y, x) * 0.0008) * np.pi / 0.0045))
    b.add(hand.astype(F), CORD)
    b.add(ellipsoid(P, (0, 0, -0.072), (0.0165, 0.0135, 0.008)), BRASS)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {STEEL: ('ferro', (0.085, 0.082, 0.078), (0.330, 0.320, 0.300), {'ferrugem': 0.22, 'sujeira': 0.4}), CORD: ('pano', (0.055, 0.042, 0.030), (0.160, 0.125, 0.085), {'sujeira': 0.3}),
        BRASS: ('ferro', (0.11, 0.075, 0.03), (0.32, 0.23, 0.11), {'ferrugem': 0.25})}, poeira=0.1, barro=0.0)
