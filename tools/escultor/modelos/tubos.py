"""Três canos de esgoto amarrados."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.38, -0.01, -1.71), (0.38, 0.69, 1.71)
GRID, TRIS, SIZE, TEXEL = 0.014, 1500, 1024, 0.012
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.01, 0.03, 0.07, 0.16)
PIPE, STRAP = range(2)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    for i, (cx, cy) in enumerate(((-0.178, 0.170), (0.178, 0.170), (0.0, 0.478))):
        off = (0.0, 0.03, -0.02)[i]
        pipe = tube(P, (cx, cy, -1.62 + off), (cx, cy, 1.62 + off), 0.158, r=0.006)
        pipe = np.minimum(pipe, tube(P, (cx, cy, 1.42 + off), (cx, cy, 1.66 + off), 0.172, r=0.008))
        pipe = np.maximum(pipe, -tube(P, (cx, cy, -2), (cx, cy, 2), 0.132))
        if i == 2:
            pipe = np.maximum(pipe, 0.17 - np.linalg.norm(P - v(0.08, 0.62, -1.62), axis=1) + (noise(P, 16, 3) - 0.5) * 0.12)
        if detail:
            pipe = pipe + (fbm(P, 28, 3, i) - 0.5) * 0.004
        b.add(pipe.astype(F), PIPE)
    tri = smin(smin(tube(P, (-0.178, 0.170, -2), (-0.178, 0.170, 2), 0.165), tube(P, (0.178, 0.170, -2), (0.178, 0.170, 2), 0.165), 0.30), tube(P, (0, 0.478, -2), (0, 0.478, 2), 0.165), 0.30)
    for at in (-0.85, 0.80):
        b.add(np.maximum(np.maximum(np.abs(tri) - 0.007, np.abs(z - at) - 0.022), 0.003 - y).astype(F), STRAP)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {PIPE: ('concreto', (0.170, 0.150, 0.120), (0.360, 0.330, 0.275), {}), STRAP: ('ferro', (0.10, 0.09, 0.085), (0.22, 0.2, 0.18), {})}, barro=0.22)
