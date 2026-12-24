"""Monte de entulho de prédio caído: lajes com vergalhão, blocos, tijolo e pó. 5 x 4 x 1,5 m."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-2.75, -0.10, -2.25), (2.75, 2.15, 2.25)
GRID, TRIS, SIZE, TEXEL = 0.028, 2400, 2048, 0.03
FINE, EDGE, AO_STEPS = 0.003, 0.016, (0.02, 0.07, 0.18, 0.4)
DUST, CONCRETE, BRICK, STEEL, WOOD, PLASTER = range(6)


def shape(P, detail):
    x, y, z = P.T
    rng = np.random.default_rng(77)
    b = Build(P)
    ray = np.hypot(x / 2.62, z / 2.12)
    top = 1.05 * smooth(1.0, 0.05, ray) * (0.65 + 0.7 * fbm(P * v(1, 0, 1), 0.9, 4, 3)) - 0.06
    top = top + (fbm(P * v(1, 0.3, 1), 5, 4, 8) - 0.5) * 0.22 * smooth(1.05, 0.8, ray)
    b.add(((y - top) * 0.62).astype(F), DUST)
    def drop(px, pz, half, kind, sink=0.4, wild=40):
        r = np.hypot(px / 2.62, pz / 2.12)
        at = 1.05 * max(0.0, 1 - r) ** 0.8 + 0.02
        R = rot(P, (px, at + max(half) * 0.0 + half[1] * (1 - sink), pz), 'y', rng.uniform(0, 180))
        R = rot(rot(R, (0, 0, 0), 'x', rng.uniform(-wild, wild)), (0, 0, 0), 'z', rng.uniform(-wild, wild))
        near = np.linalg.norm(R, axis=1) < np.linalg.norm(half) + 0.35
        d = np.full(len(P), 0.3, F)
        if near.any():
            q = R[near]
            chunk = box(q, (0, 0, 0), half, 0.012) + np.maximum(noise(q, 3.2 / max(half) , int(rng.integers(99))) - 0.56, 0) * max(half) * 0.9
            d[near] = np.minimum(chunk * 0.85, 0.3)
        b.add(d, kind)
        return R
    for px, pz, half in ((-0.55, 0.15, (1.05, 0.085, 0.72)), (0.95, -0.45, (0.85, 0.085, 0.62)), (0.35, 1.05, (0.70, 0.080, 0.50)), (-1.45, -0.75, (0.62, 0.080, 0.50)), (1.75, 0.55, (0.55, 0.080, 0.42))):
        R = drop(px, pz, half, CONCRETE, 0.1, 26)
        for k in range(4):
            a = v(half[0] * 0.85, 0, -half[2] * 0.7 + k * half[2] * 0.46)
            b.add(np.minimum(capsule(R, a, a + v(0.40 + 0.12 * (k % 2), 0.05 + 0.10 * (k % 3), 0.05), 0.011), 0.3).astype(F), STEEL)
    b.add(np.minimum(box(rot(rot(P, (-0.3, 0.75, -0.55), 'y', 35), (0, 0, 0), 'z', 24), (0, 0, 0), (1.15, 0.10, 0.10), 0.01), 0.3).astype(F), CONCRETE)
    for _ in range(46):
        a, r = rng.uniform(0, 2 * np.pi), rng.uniform(0.1, 1.0) ** 0.6
        px, pz = 2.35 * r * np.cos(a), 1.85 * r * np.sin(a)
        if rng.random() < 0.62:
            drop(px, pz, (0.115, 0.050, 0.055), BRICK, 0.35)
        else:
            s = rng.uniform(0.10, 0.27)
            drop(px, pz, (s, s * rng.uniform(0.4, 0.9), s * rng.uniform(0.6, 1.0)), CONCRETE if rng.random() < 0.6 else PLASTER, 0.45)
    for a, c in (((-1.9, 0.12, 0.9), (-0.2, 0.95, 0.4)), ((1.6, 0.10, -1.3), (0.5, 1.15, -0.1))):
        b.add(np.minimum(capsule(P, a, c, 0.038, 0.034), 0.3).astype(F), WOOD)
    if detail:
        b.d = (b.d + (fbm(P, 26, 3, 5) - 0.5) * 0.010).astype(F)
        course = np.abs(((y + 0.2 * x) / 0.085) % 1 - 0.5) * 0.085
        b.d = (b.d + 0.004 * smooth(0.010, 0.004, course) * (b.m == BRICK)).astype(F)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {
        DUST: ('concreto', (0.115, 0.098, 0.078), (0.270, 0.235, 0.190), {}), CONCRETE: ('concreto', (0.150, 0.143, 0.132), (0.345, 0.330, 0.305), {}),
        BRICK: ('concreto', (0.130, 0.042, 0.024), (0.310, 0.115, 0.066), {}), STEEL: ('ferro', (0.09, 0.085, 0.08), (0.18, 0.17, 0.16), {'ferrugem': 1.1}),
        WOOD: ('madeira', (0.080, 0.052, 0.032), (0.235, 0.165, 0.105), {'fibra': 'x', 'tabua': 0.12}), PLASTER: ('concreto', (0.200, 0.235, 0.215), (0.370, 0.410, 0.375), {})}, poeira=0.55, barro=0.12)
