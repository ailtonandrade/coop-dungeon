"""Mochila tática da Sinapse: cordura preta com fitas costuradas, bolsos de carregador, rádio e antena."""
import numpy as np
from mochila import *

LO, HI = (-0.25, -0.32, -0.30), (0.25, 0.42, 0.03)
GRID, TRIS, SIZE, TEXEL = 0.0050, 5200, 1024, 0.0024
FINE, EDGE, AO_STEPS = 0.0011, 0.005, (0.006, 0.015, 0.035, 0.07)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    M = mirror(P)
    painel(b, P, 0.14, -0.27, 0.140)
    # Corpo em cunha: mais fundo embaixo.
    body = box(P, (0, -0.060, -0.100), (0.150, 0.215, 0.075), 0.030)
    slope = (z + 0.205 - 0.22 * np.maximum(y - 0.02, 0)) * -1
    b.add(smax(body, slope, 0.02) + (0.004 * noise(P, 12, 2) if detail else 0), PANO)
    b.add(box(P, (0, 0.135, -0.090), (0.146, 0.026, 0.066), 0.022), PANO2, 0.004)
    # Fitas costuradas em fileiras, com os vãos da costura.
    for i in range(5):
        h = 0.085 - 0.034 * i
        front = -0.176 + 0.22 * max(h - 0.02, 0)
        band = box(P, (0, h, front), (0.140, 0.0115, 0.0040), 0.002)
        if detail:
            band = band + 0.0030 * smooth(0.40, 0.47, np.abs(((x + 0.019) / 0.038) % 1 - 0.5))
        b.add(band, PANO2)
    # Zíper em volta do corpo.
    b.add(box(P, (0, -0.060, -0.118), (0.1535, 0.200, 0.0045), 0.003), METAL)
    # Bolsão de baixo e dois porta-carregadores com tampa.
    bolso(b, P, (0, -0.205, -0.200), (0.128, 0.056, 0.030), PANO, 0.32, tira=False)
    for s in (-1, 1):
        bolso(b, P, (s * 0.066, -0.095, -0.200), (0.046, 0.048, 0.024), PANO, 0.36)
    bolso(b, M, (0.170, -0.160, -0.095), (0.022, 0.085, 0.048), PANO, 0.28, tira=False)
    # Rádio no lado esquerdo, com antena, luz e fio.
    b.add(box(P, (-0.176, 0.030, -0.085), (0.024, 0.068, 0.036), 0.007), EXTRA)
    b.add(box(P, (-0.176, 0.040, -0.123), (0.015, 0.026, 0.004), 0.002), METAL)
    b.add(ellipsoid(P, (-0.176, 0.082, -0.121), (0.0085, 0.0085, 0.006)), LUZ)
    b.add(tube(P, (-0.176, 0.090, -0.070), (-0.176, 0.128, -0.070), 0.0110, 0.0085, 0.002), EXTRA)
    b.add(capsule(P, (-0.176, 0.12, -0.070), (-0.186, 0.385, -0.082), 0.0055, 0.0042), EXTRA)
    b.add(tube(P, (-0.166, 0.095, -0.098), (-0.166, 0.112, -0.098), 0.009, 0.009, 0.002), METAL)
    b.add(capsule(P, (-0.176, -0.030, -0.110), (-0.120, -0.055, -0.180), 0.0052), EXTRA)
    # Bastão de luz química e mosquetão do outro lado.
    b.add(capsule(P, (0.166, 0.010, -0.120), (0.166, 0.105, -0.108), 0.0105), EXTRA2)
    b.add(ring(P, (0.166, -0.020, -0.128), 'x', 0.022, 0.0050), METAL)
    # Emblema da empresa.
    b.add(box(P, (0, 0.120, -0.184), (0.045, 0.016, 0.005), 0.003), SELO)
    return b.done()


def paint(P, N, mat, ao, curv):
    c, r, m = pintar(P, N, mat, ao, curv, {
        PANO: ('pano', (0.026, 0.029, 0.032), (0.088, 0.096, 0.102), {}), PANO2: ('pano', (0.016, 0.018, 0.020), (0.060, 0.066, 0.070), {}),
        COURO: ('plastico', (0.012, 0.012, 0.013), (0.050, 0.050, 0.052), {}), METAL: ('plastico', (0.018, 0.018, 0.019), (0.085, 0.085, 0.088), {}),
        CORDA: ('pano', (0.1, 0.1, 0.1), (0.2, 0.2, 0.2), {}), EXTRA: ('plastico', (0.020, 0.026, 0.020), (0.070, 0.085, 0.066), {}),
        SELO: ('plastico', (0.02, 0.02, 0.02), (0.03, 0.03, 0.03), {}), EXTRA2: ('plastico', (0.16, 0.42, 0.10), (0.36, 0.85, 0.22), {'sujeira': 0.2}), LUZ: ('vidro', (0.75, 0.05, 0.02), (1.0, 0.12, 0.05), {'sujeira': 0})}, poeira=0.28, barro=0)
    # Emblema: faixa ciano com um traço.
    badge = (mat == SELO) & (N[:, 2] < -0.5)
    c[badge] = np.where((np.abs(P[:, 1] - 0.120) < 0.0035)[:, None] | (np.abs(np.abs(P[:, 0]) - 0.030) < 0.004)[:, None], v(0.10, 0.62, 0.66), v(0.02, 0.035, 0.04))[badge]
    return c, r, m
