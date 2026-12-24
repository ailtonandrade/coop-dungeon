"""Condensadora de ar-condicionado amassada, hélice atrás da grade, em mão-francesa. Costas em -Z."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.47, -0.02, -0.19), (0.47, 0.62, 0.21)
GRID, TRIS, SIZE, TEXEL = 0.0085, 2200, 1024, 0.008
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.008, 0.025, 0.06, 0.14)
PAINT, BLACK, STEEL = range(3)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    dent = 0.018 * smooth(0.16, 0.0, np.linalg.norm(P - v(0.40, 0.48, 0.15), axis=1))
    case = box(P, (0, 0.315, -0.005), (0.435, 0.285, 0.150), 0.018) + dent
    if detail:
        slit = np.abs(((y / 0.026) % 1) - 0.5) * 0.026
        case = case + 0.006 * smooth(0.006, 0.003, slit) * (x > 0.19) * (x < 0.40) * (np.abs(y - 0.315) < 0.22) * (z > 0.10) + (fbm(P, 14, 3, 4) - 0.5) * 0.005
    b.add(case.astype(F), PAINT)
    b.cut(tube(P, (-0.13, 0.315, 0.04), (-0.13, 0.315, 0.3), 0.222), 0.006, BLACK)
    ray, ang = np.hypot(x + 0.13, y - 0.315), np.arctan2(y - 0.315, x + 0.13)
    blade = np.maximum(np.maximum(np.abs(z - 0.075 - 0.10 * (((ang * 3 / (2 * np.pi)) % 1) - 0.4) * 0.8) - 0.005, ray - 0.195), np.abs((ang * 3 / (2 * np.pi)) % 1 - 0.4) * ray * 1.6 - 0.09)
    b.add((blade * 0.6).astype(F), BLACK)
    b.add(tube(P, (-0.13, 0.315, 0.04), (-0.13, 0.315, 0.115), 0.045, r=0.01), BLACK)
    rings = np.hypot((((ray - 0.012) / 0.034) % 1 - 0.5) * 0.034, z - 0.150) - 0.0045
    b.add(np.maximum(rings, ray - 0.225).astype(F), STEEL)
    spoke = np.hypot(np.sin(ang * 3) / 3 * ray, z - 0.146) - 0.005
    b.add(np.maximum(spoke, ray - 0.225).astype(F), STEEL)
    for s in (-0.30, 0.30):
        b.add(box(P, (s, 0.014, 0.0), (0.020, 0.016, 0.175), 0.004), STEEL)
    b.add(capsule(P, (0.436, 0.14, -0.06), (0.455, 0.06, -0.17), 0.012), BLACK)
    b.add(capsule(P, (0.436, 0.19, -0.06), (0.458, 0.10, -0.17), 0.009), STEEL)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {PAINT: ('tinta', (0.215, 0.210, 0.190), (0.390, 0.380, 0.345), {'ferrugem': 0.75}), BLACK: ('plastico', (0.018, 0.017, 0.016), (0.055, 0.052, 0.048), {}), STEEL: ('ferro', (0.09, 0.085, 0.08), (0.24, 0.23, 0.215), {'ferrugem': 0.7})}, barro=0.0)
