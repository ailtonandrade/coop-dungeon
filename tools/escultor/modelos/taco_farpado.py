"""Taco de madeira rachado, enrolado de arame farpado e prego. Ponta para +Z."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.085, -0.085, -0.27), (0.085, 0.085, 0.72)
GRID, TRIS, SIZE, TEXEL = 0.0048, 2200, 1024, 0.004
FINE, EDGE, AO_STEPS = 0.0006, 0.003, (0.004, 0.012, 0.03, 0.07)
WOOD, WIRE, TAPE = range(3)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    ray, ang = np.hypot(x, y), np.arctan2(y, x)
    size = curve(z, np.array([-0.245, -0.215, -0.06, 0.20, 0.45, 0.62, 0.695], F), np.array([0.026, 0.0165, 0.0165, 0.0235, 0.036, 0.038, 0.031], F))
    bat = smax(ray - size, np.abs(z - 0.225) - 0.470, 0.014)
    if detail:
        bat = bat + (fbm(P, (130, 130, 9), 3, 5) - 0.5) * 0.0030
        split = np.abs(x + 0.006 + (noise(P, 30, 3) - 0.5) * 0.012)
        bat = bat + 0.006 * smooth(0.0025, 0.0005, split) * (y > 0) * (z > 0.34)
    b.add(bat.astype(F), WOOD)
    for lead, start in ((0.052, 0.0), (0.071, 2.0)):
        turn = z / lead * 2 * np.pi + start
        off = (ang - turn + np.pi) % (2 * np.pi) - np.pi
        coil = np.hypot(ray - size - 0.0022, off * ray * 0.27 / np.hypot(0.27, ray * 0) ) - 0.0021
        b.add(np.maximum(coil * 0.6, np.abs(z - 0.52) - 0.145).astype(F), WIRE)
    for i in range(16):
        at, t = 0.385 + i * 0.0182, i * 2.4
        r = float(np.interp(at, [0.20, 0.45, 0.62, 0.695], [0.0235, 0.036, 0.038, 0.031]))
        n = v(np.cos(t), np.sin(t), 0)
        long = 0.030 if i % 4 == 0 else 0.014
        b.add(capsule(P, n * (r - 0.004) + v(0, 0, at), n * (r + long) + v(0, 0, at + 0.004 * (i % 3 - 1)), 0.0022, 0.0009), WIRE)
    grip = ray - size - 0.0030
    if detail:
        grip = grip - 0.0020 * (((z + ang * 0.0032) / 0.020) % 1)
    b.add(np.maximum(grip, np.abs(z + 0.095) - 0.105).astype(F), TAPE)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {WOOD: ('madeira', (0.105, 0.055, 0.026), (0.340, 0.215, 0.115), {'fibra': 'z', 'cinza': 0.2, 'sujeira': 0.4}), WIRE: ('ferro', (0.10, 0.095, 0.09), (0.28, 0.27, 0.25), {'ferrugem': 0.7}),
        TAPE: ('pano', (0.115, 0.095, 0.070), (0.260, 0.225, 0.170), {'sujeira': 0.4})}, poeira=0.1, barro=0.0)
