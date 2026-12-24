"""Capacete militar de aço: capa de pano camuflado com rede, elástico com carta de baralho e óculos de poeira."""
import numpy as np
from capacete import *

LO, HI = (-0.17, -0.10, -0.18), (0.17, 0.17, 0.20)
GRID, TRIS, SIZE, TEXEL = 0.0030, 3000, 1024, 0.0011
FINE, EDGE, AO_STEPS = 0.0006, 0.0025, (0.003, 0.008, 0.02, 0.04)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    a = angulo(P)
    rim = borda(P, 0.010, -0.050, -0.066)
    flare = 0.013 * smooth(0.040, 0.0, y - rim) * smooth(0.5, 1.2, a)
    d = casca(P, 0.022, 1.02) - flare
    if detail:
        w = (noise(P, 26, 3) - 0.5) * 0.004
        net = np.minimum(np.abs((((a * 0.14 + y) / 0.022) % 1) - 0.5), np.abs((((a * 0.14 - y) / 0.022) % 1) - 0.5))
        d = d + w - 0.0018 * smooth(0.09, 0.03, net)
    b.add(oco(d, P, rim), PANO)
    # Beirada de borracha.
    b.add(smax(np.abs(casca(P, 0.021, 1.02) - flare) - 0.0045, np.abs(y - rim) - 0.0045, 0.003), BORRACHA)
    # Elástico com a carta e dois cartuchos.
    b.add(cinta(P, 0.0255, 0.030, 0.0085, 0.0022, 1.02), FITA)
    b.add(smax(np.abs(casca(P, 0.0290, 1.02)) - 0.0018, box(P, (0.13, 0.046, 0.030), (0.05, 0.0235, 0.0165), 0.002), 0.001), LUZ2)
    for i in range(2):
        t = 1.95 + 0.17 * i
        c = v(-np.sin(t) * (RX + 0.027), 0, np.cos(t) * (RZ + 0.027))
        b.add(tube(P, c + v(0, 0.012, 0), c + v(0, 0.046, 0), 0.0058, 0.0058, 0.001), METAL)
        b.add(tube(P, c + v(0, 0.046, 0), c + v(0, 0.060, 0), 0.0040, 0.0020, 0.001), METAL)
    # Óculos de poeira levantados na testa.
    G = rot(P, (0, 0.052, 0.132), 'x', -24)
    frame = box(G, (0, 0, 0), (0.074, 0.028, 0.018), 0.017) + 0.10 * np.maximum(np.abs(G[:, 0]) - 0.02, 0) ** 1.6
    M = mirror(G)
    b.add(frame, BORRACHA)
    b.add(box(M, (0.034, 0, 0.0165), (0.029, 0.019, 0.004), 0.012), VIDRO)
    b.add(cinta(P, 0.0265, 0.055 - 0.020 * smooth(0.5, 2.2, a), 0.0105, 0.0022, 1.02) + 0.02 * (a < 0.35), BORRACHA)
    return b.done()


def paint(P, N, mat, ao, curv):
    c, r, m = pintar(P, N, mat, ao, curv, {
        PANO: ('pano', (0.070, 0.074, 0.040), (0.180, 0.180, 0.105), {}), BORRACHA: ('borracha', (0.016, 0.015, 0.013), (0.070, 0.064, 0.055), {}),
        FITA: ('pano', (0.040, 0.044, 0.026), (0.110, 0.115, 0.070), {}), METAL: ('ferro', (0.30, 0.19, 0.06), (0.62, 0.42, 0.16), {'ferrugem': 0.15}),
        VIDRO: ('vidro', (0.055, 0.030, 0.008), (0.130, 0.070, 0.018), {'sujeira': 0.35}), LUZ2: ('plastico', (0.40, 0.37, 0.30), (0.68, 0.64, 0.54), {'sujeira': 0.4})}, poeira=0.3, barro=0)
    # Camuflado: manchas de terra e de sombra.
    s = mat == PANO
    a, d = noise(P, (24, 34, 24), 31), noise(P, (30, 44, 30), 47)
    c[s & (a > 0.57)] *= v(0.95, 0.62, 0.55)
    c[s & (d > 0.60)] *= v(0.34, 0.38, 0.42)
    ace = (mat == LUZ2) & (np.abs(P[:, 1] - 0.048) + np.abs(P[:, 2] - 0.030) * 1.3 < 0.009)
    c[ace] = v(0.45, 0.03, 0.02)
    return c, r, m
