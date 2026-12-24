"""Gorro de lã de estivador com chip neural preso na barra, fios e luzes acesas."""
import numpy as np
from capacete import *

LO, HI = (-0.17, -0.10, -0.18), (0.17, 0.19, 0.18)
GRID, TRIS, SIZE, TEXEL = 0.0026, 4200, 1024, 0.0011
FINE, EDGE, AO_STEPS = 0.0006, 0.0025, (0.003, 0.008, 0.02, 0.04)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    a = np.arctan2(x, z)
    rim = borda(P, 0.012, -0.040, -0.052)
    # Ponta mole caída para trás.
    S = P.copy()
    S[:, 2] += 0.22 * np.maximum(y - 0.05, 0)
    d = casca(S, 0.015, 1.14)
    if detail:
        d = d - 0.0034 * np.abs(np.sin(a * 22)) * smooth(0.150, 0.09, y) + (noise(P, 18, 4) - 0.5) * 0.008
        d = d + 0.0005 * np.sin(y * 1100 + np.sin(a * 44))
    b.add(oco(d, P, rim), PANO)
    # Barra dobrada, grossa.
    mid = rim + 0.026
    cuff = smax(np.abs(casca(P, 0.019)) - 0.0085, np.abs(y - mid) - 0.0225, 0.007)
    if detail:
        cuff = cuff - 0.0024 * np.abs(np.sin(a * 30))
    b.add(cuff, FITA, 0.004)
    # Chip na barra, do lado esquerdo da testa, com fios que somem na lã.
    chip(b, P, (0.0905, 0.026, 0.1125), 39, 0.025)
    for s, h in ((0.006, 0.055), (0.012, 0.062)):
        b.add(capsule(P, (0.100, 0.044, 0.106), (0.118, h, 0.060 + s), 0.0026), LUZ2 if s > 0.01 else METAL)
        b.add(capsule(P, (0.118, h, 0.060 + s), (0.134, 0.012, 0.004 - s), 0.0026), LUZ2 if s > 0.01 else METAL)
    b.add(box(P, (0.140, -0.008, -0.004), (0.0060, 0.0130, 0.0115), 0.003), BORRACHA)
    b.add(box(P, (0.1465, -0.006, -0.004), (0.0015, 0.0025, 0.0065), 0.0005), LUZ)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {
        PANO: ('pano', (0.095, 0.050, 0.018), (0.270, 0.150, 0.055), {}), FITA: ('pano', (0.070, 0.036, 0.014), (0.215, 0.115, 0.042), {}),
        PLACA: ('plastico', (0.012, 0.075, 0.040), (0.030, 0.150, 0.080), {'sujeira': 0.2}), BORRACHA: ('plastico', (0.010, 0.010, 0.011), (0.045, 0.045, 0.047), {'sujeira': 0.3}),
        METAL: ('ferro', (0.32, 0.30, 0.27), (0.66, 0.62, 0.56), {'ferrugem': 0.0}), LUZ: ('vidro', (0.15, 0.90, 0.75), (0.30, 1.0, 0.90), {'sujeira': 0}),
        LUZ2: ('vidro', (0.70, 0.08, 0.05), (0.95, 0.16, 0.08), {'sujeira': 0})}, poeira=0.2, barro=0)
