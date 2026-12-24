"""Mochila de lona do catador: saco de pano encerado, tampa com fivelas, bolsos e colchonete embaixo."""
import numpy as np
from mochila import *

LO, HI = (-0.27, -0.43, -0.30), (0.27, 0.26, 0.03)
GRID, TRIS, SIZE, TEXEL = 0.0050, 4200, 1024, 0.0024
FINE, EDGE, AO_STEPS = 0.0011, 0.005, (0.006, 0.015, 0.035, 0.07)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    M = mirror(P)
    painel(b, P, 0.13, -0.26, 0.145)
    b.add(saco(P, (0, -0.060, -0.105), (0.150, 0.195, 0.078), 0.045, 0.022, 3, detail), PANO, 0.006)
    # Tampa caída por cima, mais larga que o saco.
    lid = saco(P, (0, 0.128, -0.108), (0.158, 0.034, 0.092), 0.032, 0.012, 8, detail)
    lip = box(P, (0, 0.065, -0.206), (0.150, 0.068, 0.007), 0.006)
    b.add(smin(lid, lip, 0.022), PANO2)
    # Bolso da frente e os dois do lado.
    bolso(b, P, (0, -0.130, -0.215), (0.098, 0.072, 0.026), PANO, tira=False)
    bolso(b, M, (0.176, -0.120, -0.100), (0.026, 0.085, 0.052), PANO, 0.30, tira=False)
    # Duas correias que fecham a tampa, com fivela.
    for h in (0,):
        b.add(box(M, (0.070, 0.050, -0.216), (0.0125, 0.105, 0.0045), 0.002), COURO)
        b.add(box(M, (0.070, -0.055, -0.250), (0.0125, 0.060, 0.0045), 0.002), COURO)
        b.add(box(M, (0.070, 0.004, -0.222), (0.021, 0.016, 0.006), 0.003), METAL)
    # Cantil de alumínio amassado de um lado, corda enrolada do outro.
    b.add(tube(P, (0.198, 0.005, -0.10), (0.198, 0.115, -0.10), 0.034, 0.034, 0.012), METAL)
    b.add(tube(P, (0.198, 0.11, -0.10), (0.198, 0.142, -0.10), 0.016, 0.016, 0.004), EXTRA2)
    b.add(ring(P, (0.198, 0.045, -0.10), 'y', 0.035, 0.006), COURO)
    for r in range(4):
        b.add(ring(P, (-0.190 - 0.011 * (r % 2), 0.045, -0.10), 'x', 0.040 + 0.007 * r, 0.0075), CORDA)
    # Remendo costurado.
    b.add(box(rot(P, (-0.050, -0.135, -0.247), 'z', 9), (0, 0, 0), (0.034, 0.028, 0.003), 0.002), EXTRA2)
    rolo(b, P, -0.325, -0.115, 0.066, 0.205, EXTRA, detail)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {
        PANO: ('pano', (0.085, 0.066, 0.036), (0.225, 0.180, 0.105), {}), PANO2: ('pano', (0.062, 0.050, 0.030), (0.165, 0.135, 0.080), {}),
        COURO: ('plastico', (0.030, 0.015, 0.008), (0.120, 0.062, 0.030), {'sujeira': 0.5}), METAL: ('ferro', (0.16, 0.15, 0.14), (0.42, 0.40, 0.37), {'ferrugem': 0.45}),
        CORDA: ('pano', (0.120, 0.085, 0.040), (0.320, 0.240, 0.130), {}), EXTRA: ('pano', (0.030, 0.042, 0.052), (0.085, 0.112, 0.130), {}),
        EXTRA2: ('pano', (0.110, 0.028, 0.018), (0.260, 0.072, 0.045), {})}, poeira=0.35, barro=0)
