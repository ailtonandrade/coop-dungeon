"""Bancada de laboratório: pia de aço, monitor morto, microscópio, vidros, gaveteiro aberto."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-1.02, -0.02, -0.44), (1.02, 1.62, 0.62)
GRID, TRIS, SIZE, TEXEL = 0.014, 2600, 1024, 0.014
FINE, EDGE, AO_STEPS = 0.0016, 0.008, (0.012, 0.04, 0.10, 0.22)
WHITE, STEEL, BLACK, GLASS, PAPER, LIQUID = range(6)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    b.add(box(P, (0, 0.90, 0), (0.98, 0.028, 0.40), 0.008), STEEL)
    for cx in (-0.70, 0.66):
        b.add(box(P, (cx, 0.46, -0.02), (0.27, 0.42, 0.34), 0.012), WHITE)
        for h in (0.72, 0.46, 0.20):
            pull = 0.20 if (cx > 0 and h == 0.72) else 0.0
            b.add(box(P, (cx, h, 0.32 + pull), (0.245, 0.115, 0.022), 0.008), WHITE)
            b.add(box(P, (cx, h + 0.05, 0.355 + pull), (0.07, 0.009, 0.012), 0.004), STEEL)
            if pull:
                b.add(box(P, (cx, h - 0.06, 0.40), (0.22, 0.012, 0.14), 0.004), STEEL)
    b.add(box(P, (0, 0.05, -0.02), (0.96, 0.05, 0.30), 0.004), BLACK)
    b.add(box(P, (0, 1.10, -0.38), (0.98, 0.19, 0.012), 0.004), WHITE)
    b.cut(box(P, (0.62, 0.92, 0.04), (0.22, 0.10, 0.20), 0.03), 0.004, STEEL)
    b.add(capsule(P, (0.62, 0.92, -0.26), (0.62, 1.20, -0.26), 0.014), STEEL)
    b.add(capsule(P, (0.62, 1.20, -0.26), (0.62, 1.16, -0.08), 0.013), STEEL, 0.02)
    M = rot(P, (-0.55, 1.26, -0.12), 'y', 16)
    b.add(box(M, (0, 0, 0), (0.27, 0.20, 0.022), 0.012), BLACK)
    b.add(box(M, (0, 0.005, 0.022), (0.248, 0.176, 0.004), 0.002), GLASS)
    b.add(box(M, (0, -0.24, -0.02), (0.025, 0.08, 0.02), 0.004), BLACK)
    b.add(box(M, (0, -0.325, 0.0), (0.13, 0.010, 0.09), 0.004), BLACK)
    b.add(box(rot(P, (-0.50, 0.94, 0.20), 'y', 9), (0, 0, 0), (0.21, 0.011, 0.070), 0.005), BLACK)
    # Microscópio.
    b.add(box(P, (0.10, 0.945, 0.02), (0.075, 0.020, 0.10), 0.01), WHITE)
    b.add(capsule(P, (0.10, 0.95, -0.06), (0.10, 1.20, -0.08), 0.026), WHITE)
    b.add(capsule(P, (0.10, 1.20, -0.08), (0.10, 1.20, 0.02), 0.028), WHITE, 0.02)
    b.add(tube(P, (0.10, 1.05, 0.03), (0.10, 1.32, -0.03), 0.020, 0.026, 0.004), BLACK)
    b.add(box(P, (0.10, 1.03, 0.02), (0.055, 0.006, 0.055), 0.003), BLACK)
    for i, (cx, cz, h, wide) in enumerate(((0.28, -0.24, 0.20, 0.034), (0.35, -0.17, 0.13, 0.050), (0.26, -0.10, 0.10, 0.030), (-0.10, -0.26, 0.24, 0.030), (-0.17, -0.20, 0.15, 0.045))):
        b.add(tube(P, (cx, 0.93, cz), (cx, 0.93 + h * 0.45, cz), wide, wide, 0.004), LIQUID)
        b.add(tube(P, (cx, 0.93 + h * 0.45, cz), (cx, 0.93 + h, cz), wide, wide * 0.55, 0.004), GLASS)
    b.add(box(rot(P, (-0.12, 0.936, 0.22), 'y', -21), (0, 0, 0), (0.10, 0.006, 0.14), 0.002), PAPER)
    b.add(box(rot(P, (0.30, 0.934, 0.24), 'y', 33), (0, 0, 0), (0.10, 0.004, 0.14), 0.002), PAPER)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {WHITE: ('tinta', (0.260, 0.275, 0.260), (0.470, 0.480, 0.455), {'ferrugem': 0.5}), STEEL: ('ferro', (0.16, 0.16, 0.16), (0.36, 0.36, 0.35), {'ferrugem': 0.4}),
        BLACK: ('plastico', (0.016, 0.016, 0.017), (0.055, 0.054, 0.052), {}), GLASS: ('vidro', (0.040, 0.055, 0.055), (0.120, 0.150, 0.145), {'sujeira': 0.6}),
        PAPER: ('pano', (0.30, 0.28, 0.22), (0.50, 0.47, 0.38), {}), LIQUID: ('plastico', (0.040, 0.230, 0.110), (0.090, 0.400, 0.190), {})}, barro=0.15)
