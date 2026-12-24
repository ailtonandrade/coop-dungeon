"""Máquina de ração da Sinapse: gabinete com vitrine quebrada, pacotes e garrafas ainda dentro."""
import numpy as np
from formas import *
from materiais import pintar
from letreiro import aplica, fonte, simbolo, tela

LO, HI = (-0.62, -0.02, -0.52), (0.62, 2.08, 0.66)
GRID, TRIS, SIZE, TEXEL = 0.013, 2600, 1024, 0.012
FINE, EDGE, AO_STEPS = 0.0016, 0.008, (0.012, 0.04, 0.10, 0.22)
BODY, STEEL, BLACK, PACK, BOTTLE, GLASS = range(6)


def _desenho(d):
    d.rectangle((0, 0, 560, 1000), (30, 104, 104))
    simbolo(d, 92, 66, 46, (228, 226, 206), (30, 104, 104))
    d.text((330, 66), 'VIDA PLENA', (228, 226, 206), fonte(62), anchor='mm')
    d.text((210, 762), 'RACIÓN 7', (228, 226, 206), fonte(66), anchor='mm')
    d.text((210, 922), 'AGUA PURA · GRATIS', (232, 150, 60), fonte(34), anchor='mm')


DESENHO = tela(560, 1000, (30, 104, 104), _desenho)


def shape(P, detail):
    Q = P.copy()
    Q[:, 2] += smooth(0.4, 0.0, np.linalg.norm(P - v(0.4, 0.5, 0.42), axis=1)) * 0.05
    x, y, z = Q.T
    b = Build(P)
    b.add(box(Q, (0, 1.03, 0), (0.55, 0.97, 0.42), 0.025), BODY)
    b.add(box(Q, (0, 0.045, 0), (0.52, 0.05, 0.39), 0.01), BLACK)
    b.cut(box(Q, (-0.13, 1.16, 0.30), (0.355, 0.56, 0.46), 0.02), 0.004, BLACK)
    for h in (0.72, 0.98, 1.24, 1.50):
        b.add(box(Q, (-0.13, h, 0.12), (0.35, 0.008, 0.24), 0.002), STEEL)
        lx = (x + 0.13 + 0.0875) % 0.175 - 0.0875
        slot = np.floor((x + 0.13 + 0.0875) / 0.175)
        there = noise(np.stack([slot * 1.9, y * 0 + h * 7, y * 0], 1).astype(F), 1.0, 4)
        L = np.stack([lx, y - h, z], 1)
        if h > 1.0:
            item = np.minimum(tube(L, (0, 0.008, 0.10), (0, 0.13, 0.10), 0.036, 0.034, 0.008), tube(L, (0, 0.13, 0.10), (0, 0.185, 0.10), 0.030, 0.012, 0.004))
        else:
            item = box(L, (0, 0.075, 0.08), (0.062, 0.070, 0.028), 0.014) + 0.010 * np.abs(L[:, 1] - 0.075) / 0.07 * (np.abs(lx) / 0.06)
        b.add(np.where((there > 0.45) & (np.abs(slot) < 1.6), item, 1.0).astype(F) * 0.9, BOTTLE if h > 1.0 else PACK)
    broken = np.hypot(x + 0.05, y - 1.25) - 0.36 + (noise(P, 9, 5) - 0.5) * 0.35
    b.add(np.maximum(box(Q, (-0.13, 1.16, 0.405), (0.355, 0.56, 0.004)), -broken).astype(F), GLASS)
    b.cut(box(Q, (-0.13, 0.36, 0.42), (0.27, 0.085, 0.14), 0.015), 0.004, BLACK)
    b.add(box(rot(Q, (-0.13, 0.43, 0.43), 'x', 28), (0, -0.07, 0), (0.262, 0.075, 0.006), 0.003), STEEL)
    b.add(box(Q, (0.385, 1.33, 0.425), (0.105, 0.24, 0.014), 0.008), BLACK)
    for i in range(4):
        for j in range(3):
            b.add(box(Q, (0.325 + j * 0.060, 1.22 + i * 0.056, 0.441), (0.020, 0.018, 0.008), 0.004), STEEL)
    b.add(box(Q, (0.385, 1.50, 0.440), (0.085, 0.034, 0.004), 0.003), GLASS)
    b.add(box(Q, (0.385, 0.98, 0.428), (0.045, 0.060, 0.016), 0.006), STEEL)
    if detail:
        vent = np.maximum(np.abs((y / 0.035) % 1 - 0.5) * 0.035 - 0.008, np.maximum(np.abs(y - 0.42) - 0.16, np.abs(z) - 0.28))
        b.d = (b.d + 0.006 * smooth(0.002, -0.003, vent) * (np.abs(x) > 0.53) + (fbm(P, 22, 3, 5) - 0.5) * 0.004).astype(F)
    return b.done()


def paint(P, N, mat, ao, curv):
    c, r, m = pintar(P, N, mat, ao, curv, {
        BODY: ('tinta', (0.012, 0.095, 0.095), (0.030, 0.165, 0.160), {'ferrugem': 0.62}), STEEL: ('ferro', (0.14, 0.135, 0.13), (0.29, 0.28, 0.27), {'ferrugem': 0.6}),
        BLACK: ('plastico', (0.018, 0.018, 0.018), (0.060, 0.058, 0.055), {}), PACK: ('plastico', (0.300, 0.140, 0.030), (0.480, 0.260, 0.080), {'sujeira': 0.6}),
        BOTTLE: ('plastico', (0.080, 0.190, 0.190), (0.190, 0.330, 0.320), {'sujeira': 0.6}), GLASS: ('vidro', (0.012, 0.016, 0.017), (0.050, 0.060, 0.058), {'sujeira': 0.9})}, barro=0.35)
    front = (mat == BODY) & (P[:, 2] > 0.38) & (N[:, 2] > 0.5)
    return aplica(c, DESENHO, (P[:, 0] + 0.55) / 1.10, (P[:, 1] - 0.06) / 1.94, front, P, 0.16), r, m
