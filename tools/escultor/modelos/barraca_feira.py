"""Barraca de feira largada: bancada de tábua, armação de cano e toldo listrado rasgado."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-1.65, -0.02, -1.15), (1.65, 2.90, 1.20)
GRID, TRIS, SIZE, TEXEL = 0.019, 2200, 1024, 0.026
FINE, EDGE, AO_STEPS = 0.0025, 0.012, (0.02, 0.05, 0.14, 0.32)
CLOTH, STRIPE, STEEL, WOOD, CRATE, ROT = range(6)


def shape(P, detail):
    x, y, z = P.T
    ax = np.abs(x)
    b = Build(P)
    M = mirror(P)
    for pz, top in ((-0.85, 2.70), (0.85, 2.33)):
        b.add(capsule(M, (1.42, 0.0, pz), (1.42, top, pz), 0.020), STEEL)
        b.add(capsule(P, (-1.42, top, pz), (1.42, top, pz), 0.017), STEEL)
    b.add(capsule(M, (1.42, 2.70, -0.85), (1.42, 2.33, 0.85), 0.017), STEEL)
    # Toldo: barriga entre os canos, franja na frente, rasgos.
    roof = 2.52 - 0.217 * z - 0.13 * np.clip(1 - (x / 1.45) ** 2, 0, 1) * np.clip(1 - (z / 0.95) ** 2, 0, 1) + 0.03
    cloth = np.maximum(np.abs(y - roof - (noise(P, 4, 3) - 0.5) * 0.04) - 0.011, np.maximum(ax - 1.50, np.abs(z) - 0.93))
    fringe = np.maximum(np.abs(z - 0.93 - (noise(P, 5, 4) - 0.5) * 0.04) - 0.011, np.maximum(ax - 1.50, np.maximum(y - 2.36, 2.08 + 0.06 * np.abs(np.sin(x * np.pi / 0.25)) - y)))
    hole = np.minimum(np.hypot(x + 0.75, z - 0.25) - 0.26, np.hypot(x - 1.1, z + 0.5) - 0.18) + (noise(P, 6, 6) - 0.5) * 0.30
    rip = np.maximum(np.abs(x - 0.35 - 0.1 * np.sin(z * 9)) - 0.03 - 0.10 * smooth(0.2, 0.95, z), -z)
    d = np.maximum(np.minimum(cloth, fringe), -np.minimum(hole, rip)) * 0.85
    b.add(d.astype(F), CLOTH)
    b.m = np.where((b.m == CLOTH) & (np.floor((x + 5) / 0.25) % 2 == 0), STRIPE, b.m).astype(np.int8)
    # Bancada em dois degraus.
    for i in range(4):
        b.add(box(rot(P, (0.0, 0.86, -0.27 + i * 0.205), 'z', (0.4, -0.5, 0.3, 1.2)[i]), (0, 0, 0), (1.36, 0.014, 0.096), 0.003), WOOD)
    for px in (-1.2, 0.0, 1.2):
        b.add(box(P, (px, 0.42, -0.25), (0.030, 0.43, 0.030), 0.004), WOOD)
        b.add(box(P, (px, 0.42, 0.33), (0.030, 0.43, 0.030), 0.004), WOOD)
        b.add(box(P, (px, 0.81, 0.04), (0.025, 0.035, 0.36), 0.004), WOOD)
    # Caixotes de feira: ripas.
    def crate(c, turn, tilt, half=(0.27, 0.15, 0.18)):
        R = rot(rot(P, c, 'y', turn), (0, 0, 0), 'x', tilt)
        d = np.maximum(box(R, (0, 0, 0), half, 0.004), -box(R, (0, 0.03, 0), (half[0] - 0.016, half[1], half[2] - 0.016)))
        gap = np.maximum(np.abs(((R[:, 1] + half[1]) / 0.10) % 1 - 0.5) * 0.10 - 0.011, half[2] * 0 + 0.012 - (R[:, 1] + half[1]) + 0.01)
        gap = np.maximum(gap, np.abs(R[:, 0]) - half[0] + 0.03)
        return np.maximum(d, -np.where(np.abs(R[:, 2]) > half[2] - 0.02, gap, 1.0)).astype(F)
    for c, turn, tilt in (((-0.85, 1.03, 0.02), 6, 12), ((-0.15, 1.03, 0.0), -4, 12), ((0.75, 1.02, 0.05), 15, 0), ((-0.95, 0.155, 0.75), 24, 0), ((1.0, 0.155, 0.05), -10, 0)):
        b.add(crate(c, turn, tilt), CRATE)
    rng = np.random.default_rng(5)
    for cx in (-0.85, -0.15):
        for _ in range(9):
            b.add(ellipsoid(P, (cx + rng.uniform(-0.2, 0.2), 1.03 + rng.uniform(-0.03, 0.05), rng.uniform(-0.11, 0.12)), (0.045, 0.036, 0.042)), ROT)
    if detail:
        b.d = (b.d + (fbm(P, 24, 3, 5) - 0.5) * 0.004).astype(F)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {
        CLOTH: ('pano', (0.190, 0.175, 0.140), (0.350, 0.325, 0.265), {}), STRIPE: ('pano', (0.130, 0.036, 0.020), (0.270, 0.090, 0.052), {}),
        STEEL: ('ferro', (0.12, 0.115, 0.11), (0.25, 0.24, 0.23), {'ferrugem': 1.0}), WOOD: ('madeira', (0.085, 0.055, 0.034), (0.250, 0.175, 0.110), {'fibra': 'x', 'tabua': 0.2}),
        CRATE: ('madeira', (0.110, 0.072, 0.042), (0.310, 0.225, 0.140), {'fibra': 'x', 'tabua': 0.1}), ROT: ('lixo', (0.030, 0.020, 0.012), (0.100, 0.060, 0.028), {})}, barro=0.35)
