"""Escopeta serrada de cano duplo com coronha curta remendada de arame. Canos para +Z, cabo na origem."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.05, -0.14, -0.17), (0.05, 0.08, 0.68)
GRID, TRIS, SIZE, TEXEL = 0.0045, 2200, 1024, 0.004
FINE, EDGE, AO_STEPS = 0.0006, 0.003, (0.004, 0.012, 0.03, 0.07)
STEEL, WOOD, WIRE, BLACK = range(4)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    M = mirror(P)
    barrels = tube(M, (0.0155, 0.036, 0.06), (0.0155, 0.036, 0.655), 0.0150, 0.0135, 0.001)
    barrels = np.minimum(barrels, box(P, (0, 0.045, 0.355), (0.0045, 0.0045, 0.295), 0.002))
    b.add(barrels.astype(F), STEEL)
    b.cut(tube(M, (0.0155, 0.036, 0.60), (0.0155, 0.036, 0.70), 0.0105), 0.0005, BLACK)
    b.add(sphere(P, (0, 0.0535, 0.640), 0.004), STEEL)
    body = loft(P, [(-0.045, 0, 0.014, 0.0165, 0.022), (0.02, 0, 0.020, 0.0225, 0.031), (0.075, 0, 0.021, 0.0245, 0.033), (0.095, 0, 0.022, 0.0245, 0.030)], axis=2, r=0.009, cap=0.004)
    if detail:
        vine = np.abs(np.sin(z * 130 + np.sin(y * 210) * 1.6)) - 0.10
        body = body + 0.0009 * smooth(0.10, 0.0, vine) * (np.abs(x) > 0.018)
    b.add(body.astype(F), STEEL)
    b.add(tube(P, (-0.028, 0.006, 0.082), (0.028, 0.006, 0.082), 0.007, r=0.001), STEEL)
    fore = loft(P, [(0.105, 0, 0.012, 0.0240, 0.018), (0.20, 0, 0.011, 0.0265, 0.020), (0.32, 0, 0.016, 0.0225, 0.015)], axis=2, r=0.013, cap=0.006)
    stock = loft(rot(P, (0, 0.012, -0.02), 'x', -30), [(-0.165, 0, -0.010, 0.0175, 0.033), (-0.10, 0, -0.004, 0.0165, 0.024), (-0.03, 0, 0, 0.0165, 0.021), (0.03, 0, 0, 0.0165, 0.020)], axis=2, r=0.015, cap=0.008)
    timber = np.minimum(fore, stock)
    if detail:
        timber = timber + (fbm(P, (170, 170, 16), 3, 5) - 0.5) * 0.0022
        check = np.minimum(np.abs(((z + y) / 0.006) % 1 - 0.5), np.abs(((z - y) / 0.006) % 1 - 0.5))
        timber = timber + 0.0008 * smooth(0.22, 0.05, check) * (z > 0.15) * (z < 0.28) * (np.abs(x) > 0.012)
    b.add(timber.astype(F), WOOD, 0.002)
    Q = rot(P, (0, 0.012, -0.02), 'x', -30)
    wrap = np.abs(stock) - 0.0022 + 0.0022 * smooth(0.15, 0.5, np.abs((Q[:, 2] / 0.0052) % 1 - 0.5))
    b.add(np.maximum(wrap, np.abs(Q[:, 2] + 0.080) - 0.020).astype(F), WIRE)
    guard = np.maximum(np.abs(np.hypot((y + 0.016) * 1.1, (z - 0.028) * 0.8) - 0.023) - 0.0022, np.abs(x) - 0.0055)
    b.add(np.maximum(guard, y + 0.004).astype(F), STEEL, 0.002)
    for at in (0.016, 0.038):
        b.add(capsule(P, (0, -0.004, at), (0, -0.027, at - 0.005), 0.0024), STEEL)
    b.add(capsule(rot(M, (0.012, 0.054, -0.012), 'x', 35), (0, -0.01, 0), (0, 0.014, 0), 0.0045, 0.0030), STEEL)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {STEEL: ('ferro', (0.035, 0.034, 0.033), (0.150, 0.142, 0.132), {'ferrugem': 0.22, 'sujeira': 0.4}), WOOD: ('madeira', (0.065, 0.027, 0.012), (0.225, 0.110, 0.050), {'fibra': 'z', 'cinza': 0.12, 'sujeira': 0.4}),
        WIRE: ('ferro', (0.12, 0.10, 0.07), (0.30, 0.25, 0.17), {'ferrugem': 0.5}), BLACK: ('borracha', (0.006, 0.006, 0.006), (0.02, 0.02, 0.02), {})}, poeira=0.1, barro=0.0)
