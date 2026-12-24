"""Mochilas que o boneco veste. Todas no espaço das COSTAS: x = 0 no meio da coluna, y = 0 na altura
do osso do peito, -z para trás; z = 0 é o plano que encosta nas costas. As alças NÃO vão no modelo:
o jogo faz sob medida em volta de cada corpo (items/wearing/backpack.gd).
Medidas do corpo: tools/bench/medir_corpo.gd."""
import numpy as np
from formas import *
from materiais import pintar

PANO, PANO2, COURO, METAL, CORDA, EXTRA, EXTRA2, LUZ, SELO = range(9)


def saco(P, c, half, r, bulge=0.02, seed=0, detail=False):
    """Corpo de pano cheio: caixa estufada, com dobras."""
    Q = P - np.asarray(c, F)
    n = np.clip(Q / np.asarray(half, F), -1, 1)
    puff = bulge * (1 - n[:, 1] ** 2) * (1 - n[:, 0] ** 2 * 0.6)
    d = box(P, c, half, r) - puff
    if detail:
        w = P + (noise(P, 11, seed + 1)[:, None] - 0.5) * 0.06
        fold = 1 - np.abs(2 * noise(w, (13, 26, 13), seed + 2) - 1)
        d = d - 0.0065 * fold ** 3 + (noise(P, 9, seed) - 0.5) * 0.010
    return d.astype(F)


def bolso(b, P, c, half, mat=PANO2, tampa=0.35, tira=True):
    """Bolso com tampa e presilha."""
    b.add(saco(P, c, half, 0.016, 0.006), mat, 0.004)
    top = (c[0], c[1] + half[1] * (1 - tampa), c[2])
    b.add(box(P, top, (half[0] + 0.006, half[1] * tampa + 0.006, half[2] + 0.007), 0.012), mat)
    if tira:
        b.add(box(P, (c[0], c[1] + half[1] * 0.15, c[2] - half[2] - 0.009), (0.010, half[1] * 0.75, 0.005), 0.002), COURO)
        b.add(box(P, (c[0], c[1] - half[1] * 0.1, c[2] - half[2] - 0.013), (0.014, 0.010, 0.005), 0.002), METAL)


def rolo(b, P, y, z, r, half, mat, detail, tiras=(0.10,)):
    """Colchonete ou manta enrolada, deitada, com as tiras que prendem."""
    ang = np.arctan2(P[:, 1] - y, P[:, 2] - z)
    radius = np.hypot(P[:, 1] - y, P[:, 2] - z)
    d = tube(P, (-half, y, z), (half, y, z), r, r, 0.012)
    if detail:
        # Caracol na ponta e o rolo meio frouxo.
        spiral = np.abs(((radius / 0.016 - ang / (2 * np.pi)) % 1) - 0.5)
        ends = smooth(half - 0.012, half - 0.002, np.abs(P[:, 0]))
        d = d + 0.005 * smooth(0.30, 0.48, spiral) * ends + (noise(P, 14, 5) - 0.5) * 0.006
    b.add(d, mat)
    for x in tiras:
        for s in (-1, 1):
            b.add(ring(P, (s * x, y, z), 'x', r + 0.002, 0.0065), COURO)


def painel(b, P, top, bottom, half):
    """Costas acolchoadas: duas almofadas compridas e o reforço da lombar."""
    M = mirror(P)
    b.add(box(M, (half * 0.52, (top + bottom) / 2, -0.012), (half * 0.34, (top - bottom) / 2, 0.012), 0.011), PANO2)
    b.add(box(P, (0, bottom + 0.045, -0.010), (half * 0.9, 0.040, 0.014), 0.012), PANO2)
    # Alça de mão em cima.
    b.add(smax(ring(P, (0, top + 0.01, -0.035), 'z', 0.038, 0.0075), -(P[:, 1] - top), 0.004), COURO)
