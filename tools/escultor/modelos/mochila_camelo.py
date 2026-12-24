"""Mochilão de camelô: armação de cano soldado, sacão de lona, manta em cima, panela, lampião e tralha."""
import numpy as np
from mochila import *

LO, HI = (-0.33, -0.42, -0.40), (0.33, 0.40, 0.03)
GRID, TRIS, SIZE, TEXEL = 0.0050, 6000, 1024, 0.0024
FINE, EDGE, AO_STEPS = 0.0011, 0.005, (0.006, 0.015, 0.035, 0.07)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    M = mirror(P)
    painel(b, P, 0.12, -0.26, 0.150)
    # Armação de cano: dois montantes, travessas e a prateleira de baixo.
    b.add(capsule(M, (0.168, -0.375, -0.040), (0.168, 0.300, -0.040), 0.0105), METAL)
    b.add(capsule(M, (0.168, 0.300, -0.040), (0.120, 0.345, -0.040), 0.0105), METAL)
    b.add(capsule(P, (-0.120, 0.345, -0.040), (0.120, 0.345, -0.040), 0.0105), METAL)
    for h in (-0.375, -0.10, 0.16):
        b.add(capsule(P, (-0.168, h, -0.040), (0.168, h, -0.040), 0.0090), METAL)
    b.add(capsule(M, (0.168, -0.375, -0.040), (0.168, -0.375, -0.235), 0.0100), METAL)
    b.add(capsule(P, (-0.168, -0.375, -0.235), (0.168, -0.375, -0.235), 0.0100), METAL)
    # Sacão estufado e o saco menor em baixo.
    b.add(saco(P, (0, 0.010, -0.150), (0.172, 0.180, 0.098), 0.060, 0.030, 4, detail), PANO, 0.006)
    b.add(saco(P, (0, -0.275, -0.145), (0.165, 0.082, 0.085), 0.050, 0.020, 9, detail), PANO2, 0.006)
    lid = saco(P, (0, 0.190, -0.150), (0.180, 0.034, 0.108), 0.032, 0.010, 11, detail)
    lip = box(P, (0, 0.125, -0.268), (0.165, 0.070, 0.007), 0.006)
    b.add(smin(lid, lip, 0.024), PANO2)
    bolso(b, M, (0.210, 0.000, -0.135), (0.030, 0.095, 0.060), PANO2, 0.28, tira=False)
    # Correias compridas por cima de tudo.
    b.add(box(M, (0.092, 0.075, -0.279), (0.0135, 0.120, 0.0045), 0.002), COURO)
    b.add(box(M, (0.092, 0.020, -0.285), (0.022, 0.017, 0.006), 0.003), METAL)
    b.add(box(M, (0.092, -0.275, -0.254), (0.0135, 0.085, 0.0045), 0.002), COURO)
    # Frigideira presa atrás: fundo virado para fora, cabo para baixo.
    pan = np.asarray((0.0, -0.050, -0.292), F)
    b.add(tube(P, pan + v(0, 0, 0.018), pan + v(0, 0, -0.012), 0.100, 0.086, 0.005), EXTRA2)
    b.add(ring(P, pan + v(0, 0, 0.016), 'z', 0.099, 0.0055), EXTRA2)
    b.add(ring(P, pan + v(0, 0, -0.012), 'z', 0.058, 0.0030), EXTRA2)
    b.add(capsule(P, (0.030, -0.140, -0.290), (0.062, -0.285, -0.262), 0.0105, 0.0120), COURO)
    # Lampião pendurado de um lado, garrafão do outro.
    c = np.asarray((0.236, -0.168, -0.130), F)
    b.add(tube(P, c + v(0, -0.062, 0), c + v(0, -0.036, 0), 0.038, 0.034, 0.005), METAL)
    b.add(tube(P, c + v(0, 0.034, 0), c + v(0, 0.056, 0), 0.034, 0.016, 0.005), METAL)
    b.add(ellipsoid(P, c, (0.029, 0.042, 0.029)), LUZ)
    for a in range(4):
        dx, dz = 0.035 * np.cos(a * np.pi / 2 + 0.78), 0.035 * np.sin(a * np.pi / 2 + 0.78)
        b.add(capsule(P, c + v(dx, -0.045, dz), c + v(dx, 0.042, dz), 0.0035), METAL)
    b.add(smax(ring(P, c + v(0, 0.056, 0), 'z', 0.034, 0.0040), -(P[:, 1] - c[1] - 0.050), 0.002), METAL)
    b.add(tube(P, (-0.232, -0.250, -0.130), (-0.232, -0.120, -0.130), 0.044, 0.044, 0.016), EXTRA)
    b.add(tube(P, (-0.232, -0.120, -0.130), (-0.232, -0.075, -0.130), 0.030, 0.016, 0.004), EXTRA)
    b.add(tube(P, (-0.232, -0.080, -0.130), (-0.232, -0.055, -0.130), 0.020, 0.020, 0.004), COURO)
    b.add(ring(P, (-0.232, -0.185, -0.130), 'y', 0.046, 0.0060), CORDA)
    rolo(b, P, 0.290, -0.140, 0.064, 0.225, CORDA, detail, (0.092,))
    return b.done()


def paint(P, N, mat, ao, curv):
    c, r, m = pintar(P, N, mat, ao, curv, {
        PANO: ('pano', (0.048, 0.060, 0.030), (0.140, 0.165, 0.088), {}), PANO2: ('pano', (0.036, 0.044, 0.026), (0.105, 0.120, 0.070), {}),
        COURO: ('plastico', (0.028, 0.015, 0.009), (0.110, 0.060, 0.032), {'sujeira': 0.5}), METAL: ('ferro', (0.13, 0.12, 0.11), (0.36, 0.34, 0.31), {'ferrugem': 0.75}),
        CORDA: ('pano', (0.105, 0.040, 0.024), (0.270, 0.115, 0.070), {}), EXTRA: ('plastico', (0.040, 0.095, 0.120), (0.095, 0.200, 0.240), {'sujeira': 0.6}),
        EXTRA2: ('ferro', (0.022, 0.022, 0.023), (0.085, 0.083, 0.080), {'ferrugem': 0.35}), LUZ: ('vidro', (0.60, 0.33, 0.09), (1.0, 0.62, 0.22), {'sujeira': 0.1})}, poeira=0.35, barro=0)
    # Listras da manta.
    s = mat == CORDA
    stripe = ((P[:, 0] * 22) % 1 < 0.28) & (P[:, 1] > 0.2)
    c[s & stripe] = c[s & stripe] * v(1.9, 2.4, 2.2)
    return c, r, m
