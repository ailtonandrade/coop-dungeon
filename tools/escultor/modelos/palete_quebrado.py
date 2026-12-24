"""Palete com ripa solta, ripa partida e ripa faltando."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.50, -0.01, -0.66), (0.50, 0.17, 0.66)
GRID, TRIS, SIZE, TEXEL = 0.0065, 1100, 1024, 0.008
FINE, EDGE, AO_STEPS = 0.0008, 0.004, (0.006, 0.02, 0.05, 0.1)
WOOD, BEAM, NAIL = range(3)
SLATS = (-0.560, -0.420, -0.280, -0.140, 0.0, 0.140, 0.420, 0.560)
BROKEN = {1: (0.0, 0.0, 0.10), 4: (0.03, 9.0, 0.0), 6: (0.0, -4.0, -0.12)}


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    for at in (-0.40, 0.0, 0.40):
        beam = box(P, (at, 0.068, 0), (0.026, 0.046, 0.600), 0.004)
        for gap in (-0.30, 0.30):
            beam = smax(beam, -box(P, (at, 0.018, gap), (0.1, 0.026, 0.125), 0.014), 0.004)
        b.add(beam.astype(F), BEAM)
    for i, at in enumerate(SLATS):
        off, turn, cut = BROKEN.get(i, (0.0, 0.0, 0.0)) if BROKEN else (0.0, 0.0, 0.0)
        Q = rot(P, (0, 0.124 + (noise(v(i, 0, 0)[None], 3.3, 1)[0] - 0.5) * 0.006, at), 'y', turn + (i % 3 - 1) * 0.5)
        slat = box(Q, (off, 0, 0), (0.440, 0.010, 0.046), 0.003)
        if cut:
            slat = np.maximum(slat, Q[:, 0] - cut + (noise(P, (3, 60, 90), 7) - 0.5) * 0.14)
        if detail:
            slat = slat + (fbm(Q, (4, 60, 90), 3, i) - 0.5) * 0.004
        b.add(slat.astype(F), WOOD)
        if detail:
            nail = np.hypot(np.minimum(np.abs(Q[:, 0]), np.abs(np.abs(Q[:, 0]) - 0.40)), np.abs(Q[:, 2]) - 0.018) - 0.004
            b.add(np.maximum(nail, np.abs(Q[:, 1] - 0.008) - 0.003).astype(F), NAIL)
    for at in (-0.555, 0.0, 0.555):
        b.add(box(P, (0, 0.012, at), (0.440, 0.010, 0.046), 0.003), WOOD)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {WOOD: ('madeira', (0.105, 0.062, 0.034), (0.330, 0.225, 0.135), {'fibra': 'x', 'cinza': 0.55}),
        BEAM: ('madeira', (0.095, 0.056, 0.031), (0.290, 0.195, 0.118), {'fibra': 'z', 'cinza': 0.45}), NAIL: ('ferro', (0.10, 0.09, 0.08), (0.2, 0.19, 0.18), {})}, barro=0.05)
