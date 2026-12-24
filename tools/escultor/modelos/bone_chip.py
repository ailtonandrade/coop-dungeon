"""Boné surrado com chip neural soldado do lado, fio até a nuca e luzes acesas."""
import numpy as np
from capacete import *

LO, HI = (-0.17, -0.09, -0.18), (0.17, 0.16, 0.26)
GRID, TRIS, SIZE, TEXEL = 0.0030, 2600, 1024, 0.0011
FINE, EDGE, AO_STEPS = 0.0006, 0.0025, (0.003, 0.008, 0.02, 0.04)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    a = angulo(P)
    rim = borda(P, 0.016, -0.004, -0.030)
    d = casca(P, 0.013, 1.12) - 0.009 * smooth(0.02, 0.06, y) * smooth(1.0, 0.2, a)
    if detail:
        seam = np.abs(((np.arctan2(x, z) / (np.pi / 3)) % 1) - 0.5)
        d = d + 0.0016 * smooth(0.46, 0.49, seam) + (noise(P, 30, 5) - 0.5) * 0.004
        d = d + 0.0012 * smooth(0.0016, 0.0004, np.abs(y - rim - 0.014))
    b.add(oco(d, P, rim), PANO)
    b.add(ellipsoid(P, (0, RY * 1.12 + 0.014, 0), (0.0085, 0.0050, 0.0085)), PANO)
    # Aba curva: chapa que sai da testa, cai dos lados e desce na ponta.
    top = 0.016 - 2.6 * x * x - 1.5 * np.maximum(z - 0.10, 0) ** 2 - 0.10 * np.maximum(z - 0.10, 0)
    outline = np.maximum(np.hypot(x / 0.092, np.maximum(z - 0.105, 0) / 0.112) - 1, 0) * 0.09
    inside = np.where(outline > 0, outline, (np.hypot(x / 0.092, np.maximum(z - 0.105, 0) / 0.112) - 1) * 0.09)
    brim = smax(smax(np.abs(y - top) - 0.0034, inside, 0.003), 0.075 - z, 0.002)
    if detail:
        brim = brim + 0.0007 * smooth(0.35, 0.47, np.abs((inside / 0.011) % 1 - 0.5)) * (y > top)
    b.add(brim, FITA)
    # Chip do lado direito de quem veste, com fio até a nuca e o contato na têmpora.
    chip(b, P, (-0.1245, 0.034, 0.030), -76, 0.025)
    b.add(capsule(P, (-0.124, 0.030, 0.004), (-0.112, 0.006, -0.072), 0.0030), METAL)
    b.add(capsule(P, (-0.112, 0.006, -0.072), (-0.050, -0.022, -0.136), 0.0030), METAL)
    b.add(capsule(P, (-0.120, 0.016, 0.040), (-0.113, -0.018, 0.052), 0.0026), LUZ2)
    b.add(box(P, (-0.112, -0.024, 0.052), (0.004, 0.0075, 0.0075), 0.003), BORRACHA)
    b.add(box(P, (0, -0.012, -0.143), (0.024, 0.010, 0.006), 0.003), BORRACHA)
    b.add(box(P, (0, -0.012, -0.1495), (0.010, 0.003, 0.0015), 0.0005), LUZ)
    # Remendo bordado na frente.
    b.add(smax(np.abs(casca(P, 0.024, 1.12)) - 0.0030, box(P, (0, 0.050, 0.14), (0.027, 0.017, 0.05), 0.004), 0.001), PLACA)
    return b.done()


def paint(P, N, mat, ao, curv):
    c, r, m = pintar(P, N, mat, ao, curv, {
        PANO: ('pano', (0.026, 0.030, 0.036), (0.090, 0.100, 0.114), {}), FITA: ('pano', (0.120, 0.030, 0.016), (0.300, 0.080, 0.042), {}),
        PLACA: ('plastico', (0.012, 0.075, 0.040), (0.030, 0.150, 0.080), {'sujeira': 0.2}), BORRACHA: ('plastico', (0.010, 0.010, 0.011), (0.045, 0.045, 0.047), {'sujeira': 0.3}),
        METAL: ('ferro', (0.30, 0.20, 0.08), (0.62, 0.44, 0.20), {'ferrugem': 0.0}), LUZ: ('vidro', (0.15, 0.90, 0.75), (0.30, 1.0, 0.90), {'sujeira': 0}),
        LUZ2: ('vidro', (0.95, 0.30, 0.05), (1.0, 0.45, 0.10), {'sujeira': 0})}, poeira=0.25, barro=0)
    # Raio bordado no remendo.
    x, y = P[:, 0], P[:, 1] - 0.050
    patch = (mat == PLACA) & (P[:, 2] > 0.09) & (np.abs(P[:, 0]) < 0.035)
    c[patch] = v(0.030, 0.030, 0.034)
    bolt = np.where(y > 0, np.abs(x - 0.003 - y * 0.45), np.abs(x + 0.003 - y * 0.45)) < 0.0042 - 0.0002 * np.abs(y) * 100
    c[patch & (bolt | (np.abs(y) < 0.0022) & (np.abs(x) < 0.008)) & (np.abs(y) < 0.013)] = v(0.85, 0.55, 0.06)
    return c, r, m
