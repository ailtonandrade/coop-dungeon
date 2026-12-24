"""Mochila de contenção do Laboratório 4: casco rígido amarelo, dois cilindros, mangueiras e mostrador aceso."""
import numpy as np
from mochila import *

LO, HI = (-0.26, -0.34, -0.31), (0.26, 0.30, 0.03)
GRID, TRIS, SIZE, TEXEL = 0.0050, 5600, 1024, 0.0024
FINE, EDGE, AO_STEPS = 0.0011, 0.005, (0.006, 0.015, 0.035, 0.07)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    M = mirror(P)
    painel(b, P, 0.14, -0.27, 0.145)
    # Casco rígido com nervuras e a junta de borracha no meio.
    shell = box(P, (0, -0.055, -0.100), (0.128, 0.225, 0.078), 0.038)
    if detail:
        shell = shell + 0.0045 * smooth(0.36, 0.44, np.abs((y / 0.062) % 1 - 0.5)) * smooth(-0.13, -0.16, z)
    b.add(shell, PANO)
    b.add(box(P, (0, -0.055, -0.092), (0.1325, 0.2295, 0.0070), 0.004), COURO)
    # Cilindros dos lados, com domo, gargalo e cintas.
    b.add(tube(M, (0.170, -0.225, -0.095), (0.170, 0.085, -0.095), 0.0440, 0.0440, 0.004), EXTRA)
    b.add(ellipsoid(M, (0.170, 0.085, -0.095), (0.0440, 0.0360, 0.0440)), EXTRA)
    b.add(ellipsoid(M, (0.170, -0.225, -0.095), (0.0440, 0.0300, 0.0440)), EXTRA)
    b.add(tube(M, (0.170, 0.110, -0.095), (0.170, 0.150, -0.095), 0.0140, 0.0140, 0.003), METAL)
    b.add(tube(M, (0.146, 0.158, -0.095), (0.194, 0.158, -0.095), 0.0150, 0.0150, 0.004), METAL)
    for h in (-0.170, 0.030):
        b.add(tube(M, (0.170, h - 0.012, -0.095), (0.170, h + 0.012, -0.095), 0.0475, 0.0475, 0.003), METAL)
    # Mangueiras dos gargalos até o regulador em cima.
    b.add(capsule(M, (0.146, 0.158, -0.095), (0.085, 0.215, -0.110), 0.0085), COURO)
    b.add(capsule(M, (0.085, 0.215, -0.110), (0.030, 0.200, -0.110), 0.0085), COURO)
    b.add(tube(P, (0, 0.165, -0.110), (0, 0.222, -0.110), 0.0330, 0.0280, 0.006), METAL)
    # Mostrador: moldura e tela, grade de ventilação e os parafusos.
    b.add(box(P, (0, 0.070, -0.182), (0.066, 0.046, 0.012), 0.007), COURO)
    b.add(box(P, (0, 0.070, -0.193), (0.052, 0.033, 0.0035), 0.002), LUZ)
    for i in range(4):
        b.add(box(P, (0, -0.090 - 0.024 * i, -0.181), (0.060, 0.0065, 0.0075), 0.003), COURO)
    for h in (0.115, -0.215):
        b.add(tube(M, (0.088, h, -0.17), (0.088, h, -0.186), 0.0085, 0.0085, 0.002), METAL)
    b.add(tube(P, (0.075, -0.035, -0.172), (0.075, -0.035, -0.196), 0.0165, 0.0145, 0.003), EXTRA2)
    b.add(box(P, (0, -0.235, -0.150), (0.080, 0.018, 0.040), 0.006), METAL)
    return b.done()


def paint(P, N, mat, ao, curv):
    c, r, m = pintar(P, N, mat, ao, curv, {
        PANO: ('tinta', (0.270, 0.150, 0.014), (0.560, 0.345, 0.045), {'ferrugem': 0.42}), PANO2: ('pano', (0.024, 0.026, 0.028), (0.075, 0.080, 0.084), {}),
        COURO: ('borracha', (0.012, 0.012, 0.013), (0.055, 0.055, 0.057), {}), METAL: ('ferro', (0.14, 0.14, 0.14), (0.38, 0.38, 0.37), {'ferrugem': 0.45}),
        CORDA: ('pano', (0.1, 0.1, 0.1), (0.2, 0.2, 0.2), {}), EXTRA: ('tinta', (0.170, 0.180, 0.175), (0.400, 0.410, 0.395), {'ferrugem': 0.55}),
        EXTRA2: ('plastico', (0.260, 0.020, 0.014), (0.560, 0.050, 0.030), {}), LUZ: ('vidro', (0.010, 0.050, 0.046), (0.016, 0.080, 0.072), {'sujeira': 0})}, poeira=0.28, barro=0)
    x, y = P[:, 0], P[:, 1]
    # Faixa zebrada de perigo na base do casco.
    zebra = (mat == PANO) & (y < -0.185) & (N[:, 2] < -0.3)
    c[zebra & (((x + y) * 26) % 1 < 0.5)] *= v(0.06, 0.07, 0.10)
    # Tela: barras do nível e a linha do pulso.
    lit = (mat == LUZ) & (N[:, 2] < -0.5)
    bars = (np.abs(((x + 0.045) / 0.012) % 1 - 0.5) < 0.30) & (y < 0.050 + 0.030 * noise(np.stack([np.floor((x + 0.045) / 0.012) * 1.7, x * 0, x * 0], 1).astype(F), 1.0, 3)) & (np.abs(x) < 0.044)
    line = np.abs(y - 0.085 - 0.010 * np.sin(x * 190) * np.exp(-(x * 45) ** 2)) < 0.0022
    c[lit & (bars | line)] = v(0.16, 1.0, 0.74)
    return c, r, m
