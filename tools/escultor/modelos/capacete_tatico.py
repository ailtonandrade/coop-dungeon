"""Capacete tático de operações: recorte alto, trilhos, fone com microfone, visão noturna levantada e luz na nuca."""
import numpy as np
from capacete import *

LO, HI = (-0.18, -0.13, -0.19), (0.18, 0.21, 0.24)
GRID, TRIS, SIZE, TEXEL = 0.0030, 3800, 1024, 0.0011
FINE, EDGE, AO_STEPS = 0.0006, 0.0025, (0.003, 0.008, 0.02, 0.04)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    M = mirror(P)
    a = angulo(P)
    rim = borda(P, 0.012, 0.012, -0.050)
    d = casca(P, 0.022, 1.03)
    if detail:
        # Degrau do reforço e os respiros.
        d = d - 0.0030 * smooth(0.052, 0.049, np.abs(x)) * smooth(0.035, 0.045, y)
    b.add(oco(d, P, rim), CASCO)
    b.add(smax(np.abs(casca(P, 0.021, 1.03)) - 0.0040, np.abs(y - rim) - 0.0040, 0.003), BORRACHA)
    # Fitas de velcro no alto e o emblema.
    for zc in (-0.055, 0.030):
        b.add(smax(np.abs(casca(P, 0.026, 1.03)) - 0.0018, box(P, (0, 0.12, zc), (0.040, 0.06, 0.018), 0.004), 0.001), FITA)
    # Trilhos dos lados.
    b.add(smax(np.abs(casca(P, 0.027, 1.03)) - 0.0050, box(M, (0.13, 0.034, -0.012), (0.05, 0.0100, 0.068), 0.004), 0.002), BORRACHA)
    for i in range(5):
        b.add(box(M, (0.1465 - 0.0006 * i * i, 0.034, -0.055 + 0.022 * i), (0.0035, 0.0120, 0.0045), 0.001), BORRACHA)
    # Fones com almofada, arco e microfone.
    b.add(box(M, (0.122, -0.040, -0.004), (0.012, 0.036, 0.028), 0.012), BORRACHA)
    b.add(box(M, (0.138, -0.040, -0.004), (0.011, 0.031, 0.024), 0.010), CASCO)
    b.add(box(M, (0.148, -0.040, -0.004), (0.004, 0.018, 0.012), 0.004), METAL)
    b.add(capsule(M, (0.140, -0.010, -0.004), (0.139, 0.030, -0.004), 0.0045), METAL)
    b.add(capsule(P, (0.140, -0.062, 0.012), (0.112, -0.092, 0.085), 0.0032), BORRACHA)
    b.add(capsule(P, (0.112, -0.092, 0.085), (0.052, -0.094, 0.128), 0.0032), BORRACHA)
    b.add(capsule(P, (0.056, -0.094, 0.127), (0.030, -0.094, 0.136), 0.0085), BORRACHA)
    # Suporte da testa e os dois tubos de visão noturna, levantados.
    b.add(box(P, (0, 0.052, 0.139), (0.020, 0.024, 0.010), 0.004), METAL)
    b.add(capsule(P, (0, 0.066, 0.146), (0, 0.092, 0.156), 0.0085), METAL)
    b.add(box(P, (0, 0.096, 0.158), (0.044, 0.010, 0.012), 0.005), BORRACHA)
    b.add(tube(M, (0.031, 0.086, 0.156), (0.031, 0.142, 0.176), 0.0185, 0.0215, 0.004), BORRACHA)
    b.add(tube(M, (0.031, 0.138, 0.1745), (0.031, 0.1455, 0.1772), 0.0165, 0.0165, 0.002), VIDRO)
    b.add(ring(M, (0.031, 0.108, 0.164), 'y', 0.0200, 0.0025), METAL)
    # Contrapeso com luz de posição na nuca.
    b.add(box(P, (0, 0.010, -0.150), (0.034, 0.024, 0.012), 0.006), BORRACHA)
    b.add(box(P, (0, 0.018, -0.1625), (0.014, 0.006, 0.0025), 0.001), LUZ2)
    return b.done()


def paint(P, N, mat, ao, curv):
    c, r, m = pintar(P, N, mat, ao, curv, {
        CASCO: ('plastico', (0.080, 0.078, 0.052), (0.200, 0.190, 0.132), {'sujeira': 0.8}), BORRACHA: ('plastico', (0.012, 0.012, 0.013), (0.058, 0.058, 0.060), {}),
        FITA: ('pano', (0.030, 0.032, 0.022), (0.090, 0.092, 0.064), {}), METAL: ('ferro', (0.05, 0.05, 0.05), (0.17, 0.17, 0.17), {'ferrugem': 0.15}),
        VIDRO: ('vidro', (0.010, 0.120, 0.060), (0.030, 0.300, 0.140), {'sujeira': 0}), LUZ2: ('vidro', (0.85, 0.05, 0.02), (1.0, 0.12, 0.05), {'sujeira': 0})}, poeira=0.25, barro=0)
    return c, r, m
