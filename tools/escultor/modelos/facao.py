"""Facão de mato afiado em mola de caminhão, cabo de madeira com rebites. Ponta para +Z, fio em +X."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.06, -0.03, -0.115), (0.07, 0.03, 0.55)
GRID, TRIS, SIZE, TEXEL = 0.0038, 900, 1024, 0.003
FINE, EDGE, AO_STEPS = 0.0004, 0.0018, (0.003, 0.008, 0.02, 0.045)
STEEL, WOOD, RIVET = range(3)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    belly = 0.022 + 0.014 * smooth(0.10, 0.42, z) - 0.050 * smooth(0.43, 0.535, z) ** 1.6
    blade = np.maximum(np.maximum(x - belly, -0.021 - 0.004 * smooth(0.2, 0.5, z) - x), np.maximum(0.02 - z, z - 0.535))
    thick = 0.0032 - 0.0028 * smooth(belly - 0.020, belly, x)
    if detail:
        blade = blade + 0.0035 * smooth(0.70, 0.82, noise(P, (1, 1, 60), 7)) * (x > 0.008)
        thick = thick + (fbm(P, (260, 260, 40), 3, 2) - 0.5) * 0.0006
    b.add(smax(blade, np.abs(y) - thick, 0.0005).astype(F), STEEL)
    hand = loft(P, [(-0.100, 0.010, 0, 0.0200, 0.0125), (-0.075, 0.002, 0, 0.0165, 0.0125), (-0.02, 0, 0, 0.0180, 0.0135), (0.032, 0, 0, 0.0185, 0.0120)], axis=2, r=0.010, cap=0.005)
    if detail:
        hand = hand + (fbm(P, (240, 240, 20), 3, 5) - 0.5) * 0.0018
    b.add(hand.astype(F), WOOD)
    for at in (-0.075, -0.030, 0.014):
        b.add(tube(P, (0, -0.0145, at), (0, 0.0145, at), 0.0045, r=0.001), RIVET)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {STEEL: ('ferro', (0.085, 0.082, 0.078), (0.330, 0.320, 0.300), {'ferrugem': 0.22, 'sujeira': 0.4}), WOOD: ('madeira', (0.060, 0.030, 0.015), (0.210, 0.115, 0.058), {'fibra': 'z', 'cinza': 0.15, 'sujeira': 0.4}),
        RIVET: ('ferro', (0.12, 0.085, 0.04), (0.33, 0.25, 0.13), {'ferrugem': 0.2})}, poeira=0.1, barro=0.0)
