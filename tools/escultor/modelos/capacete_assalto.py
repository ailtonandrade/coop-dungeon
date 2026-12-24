"""Capacete de assalto da Sinapse: casco pesado com queixeira blindada, fenda dos olhos acesa e filtros."""
import numpy as np
from capacete import *

LO, HI = (-0.18, -0.18, -0.19), (0.18, 0.17, 0.21)
GRID, TRIS, SIZE, TEXEL = 0.0030, 3800, 1024, 0.0011
FINE, EDGE, AO_STEPS = 0.0006, 0.0025, (0.003, 0.008, 0.02, 0.04)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    M = mirror(P)
    a = angulo(P)
    rim = borda(P, 0.004, -0.088, -0.096)
    d = casca(P, 0.027, 1.02)
    if detail:
        d = d + 0.0022 * smooth(0.0018, 0.0006, np.abs(np.abs(x) - 0.046)) * (y > 0.0)
    b.add(oco(d, P, rim), CASCO)
    # Crista e placa da testa.
    b.add(smax(casca(P, 0.034, 1.02), np.maximum(np.abs(x) - 0.017, 0.020 - y), 0.004), BORRACHA)
    b.add(smax(casca(P, 0.034, 1.02), box(P, (0, 0.026, 0.15), (0.072, 0.017, 0.10), 0.006), 0.004), CASCO)
    # Rosto: máscara em quilha, da fenda ao queixo.
    face = ellipsoid(P, (0, -0.050, 0.010), (0.124, 0.125, 0.142))
    face = smax(face, 0.80 * z + 0.55 * np.abs(x) - 0.137, 0.010)
    front = smax(smax(face, y + 0.040, 0.004), -(z - 0.030), 0.004)
    b.add(smax(front, -(y + 0.150), 0.006), CASCO)
    visor = smax(smax(ellipsoid(P, (0, -0.050, 0.004), (0.122, 0.125, 0.140)), y - 0.010, 0.002), np.maximum(-(y + 0.045), 0.020 - z), 0.002)
    b.add(visor, VIDRO)
    b.add(smax(visor - 0.0012, np.abs(y + 0.022) - 0.0040, 0.001), LUZ)
    # Filtros e a grade da boca.
    F2 = rot(M, (0.066, -0.098, 0.108), 'y', 42)
    b.add(tube(F2, (0, 0, -0.012), (0, 0, 0.022), 0.0250, 0.0230, 0.004), BORRACHA)
    b.add(ring(F2, (0, 0, 0.021), 'z', 0.0170, 0.0030), METAL)
    for i in range(3):
        b.add(box(M, (0.010, -0.080 - 0.014 * i, 0.150 - 0.004 * i), (0.016, 0.0036, 0.010), 0.0015), BORRACHA)
    # Pivôs, dobradiça e antena curta.
    b.add(tube(M, (0.118, -0.024, 0.016), (0.147, -0.024, 0.016), 0.0230, 0.0200, 0.004), METAL)
    b.add(tube(M, (0.145, -0.024, 0.016), (0.150, -0.024, 0.016), 0.0110, 0.0110, 0.002), BORRACHA)
    b.add(capsule(P, (-0.140, 0.000, -0.050), (-0.146, 0.125, -0.066), 0.0052, 0.0034), BORRACHA)
    b.add(box(P, (0, -0.030, -0.152), (0.046, 0.030, 0.011), 0.006), BORRACHA)
    b.add(box(M, (0.022, -0.030, -0.1635), (0.010, 0.0036, 0.002), 0.001), LUZ)
    return b.done()


def paint(P, N, mat, ao, curv):
    c, r, m = pintar(P, N, mat, ao, curv, {
        CASCO: ('tinta', (0.028, 0.032, 0.036), (0.095, 0.104, 0.112), {'ferrugem': 0.12}), BORRACHA: ('borracha', (0.010, 0.010, 0.011), (0.050, 0.050, 0.052), {}),
        METAL: ('ferro', (0.09, 0.09, 0.09), (0.28, 0.28, 0.28), {'ferrugem': 0.2}), VIDRO: ('vidro', (0.006, 0.010, 0.012), (0.014, 0.022, 0.026), {'sujeira': 0.1}),
        LUZ: ('vidro', (0.12, 0.85, 0.85), (0.22, 1.0, 1.0), {'sujeira': 0})}, poeira=0.2, barro=0)
    # Número pintado de lado e a faixa de comando.
    s = (mat == CASCO) & (P[:, 1] > 0.045) & (P[:, 1] < 0.056) & (np.abs(P[:, 0]) > 0.03)
    c[s & (noise(P, 60, 3) > 0.32)] = v(0.42, 0.10, 0.04)
    return c, r, m
