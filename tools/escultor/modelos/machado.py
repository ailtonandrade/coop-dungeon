"""Machado de cabo de cano, lâmina de disco de arado presa com abraçadeira. Lâmina para +X, ponta +Z."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.05, -0.05, -0.21), (0.22, 0.05, 0.78)
GRID, TRIS, SIZE, TEXEL = 0.0052, 1300, 1024, 0.004
FINE, EDGE, AO_STEPS = 0.0006, 0.003, (0.004, 0.012, 0.03, 0.07)
STEEL, PIPE, TAPE = range(3)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    pipe = tube(P, (0, 0, -0.175), (0, 0, 0.755), 0.0165, r=0.002)
    pipe = np.minimum(pipe, tube(P, (0, 0, 0.725), (0, 0, 0.768), 0.0215, r=0.003))
    pipe = np.minimum(pipe, tube(P, (0, 0, -0.195), (0, 0, -0.160), 0.0215, r=0.003))
    b.add(pipe.astype(F), PIPE)
    reach = np.hypot(x + 0.13, z - 0.58)
    head = np.maximum(np.maximum(reach - 0.320, 0.012 - x), np.maximum(np.abs(z - 0.58) - 0.045 - 0.62 * np.maximum(x - 0.03, 0), z - 0.75))
    thick = 0.0055 - 0.0050 * smooth(0.275, 0.320, reach)
    if detail:
        head = head + 0.006 * smooth(0.66, 0.80, noise(P, (30, 1, 45), 7)) * (reach > 0.29)
        thick = thick + (fbm(P, 120, 3, 2) - 0.5) * 0.0014
    b.add(smax(head, np.abs(y) - thick, 0.0006).astype(F), STEEL)
    for at in (0.555, 0.615):
        b.add(np.maximum(np.maximum(np.abs(np.hypot(x, y) - 0.0195) - 0.0030, np.abs(z - at) - 0.008), -0.05 - x).astype(F), STEEL)
        b.add(tube(P, (0.034, -0.016, at), (0.034, 0.016, at), 0.0068, r=0.0015), STEEL)
    grip = np.hypot(x, y) - 0.0205
    if detail:
        grip = grip - 0.0022 * (((z + np.arctan2(y, x) * 0.0035) / 0.022) % 1)
    b.add(np.maximum(grip, np.abs(z + 0.045) - 0.105).astype(F), TAPE)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {STEEL: ('ferro', (0.085, 0.082, 0.078), (0.330, 0.320, 0.300), {'ferrugem': 0.35, 'sujeira': 0.4}), PIPE: ('ferro', (0.07, 0.068, 0.065), (0.23, 0.22, 0.205), {'ferrugem': 0.8, 'sujeira': 0.4}),
        TAPE: ('pano', (0.130, 0.022, 0.014), (0.270, 0.062, 0.040), {'sujeira': 0.4})}, poeira=0.1, barro=0.0)
