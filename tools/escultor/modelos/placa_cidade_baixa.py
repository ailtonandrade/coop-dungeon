"""Pórtico de estrada: treliça enferrujada com a placa da Cidade Baixa pendurada na ponta."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from formas import *
from materiais import pintar

LO, HI = (-5.70, -0.03, -0.62), (0.62, 5.50, 0.62)
GRID, TRIS, SIZE, TEXEL = 0.022, 7500, 2048, 0.03
FINE, EDGE, AO_STEPS = 0.003, 0.014, (0.02, 0.06, 0.15, 0.35)
STEEL, SIGN, CONCRETE, BACK = range(4)
CX, CY, WIDE, HIGH = -4.45, 4.62, 1.10, 0.66


def _face():
    """Desenho da placa: 0 = fundo, 1 = letra e moldura."""
    img = Image.new('L', (880, 528), 0)
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle((14, 14, 865, 513), 40, outline=255, width=12)
    path = str(Path(__file__).resolve().parents[3] / 'ui' / 'fonts' / 'ChakraPetch-Bold.ttf')
    for text, size, at in (('CIDADE', 150, 145), ('BAIXA', 150, 285), ('FERRO-VELHO  2 km', 66, 420)):
        draw.text((440, at), text, 255, ImageFont.truetype(path, size), anchor='mm')
    return np.asarray(img, F) / 255


FACE = _face()


def _truss(P, along, start, end, half, step):
    """Treliça quadrada: quatro cantos, travessas e diagonais."""
    k = 'xyz'.index(along)
    o = [i for i in range(3) if i != k]
    t, a, c = P[:, k], np.abs(P[:, o[0]]), np.abs(P[:, o[1]])
    d = np.hypot(a - half, c - half) - 0.034
    cell = ((t - start) / step) % 1
    face_a, face_c = np.abs(a - half), np.abs(c - half)
    flip = np.where(np.floor((t - start) / step) % 2 == 0, 1.0, -1.0)
    for face, other, signed in ((face_a, c, P[:, o[1]]), (face_c, a, P[:, o[0]])):
        rung = np.hypot(np.minimum(cell, 1 - cell) * step, face) - 0.020
        slant = np.hypot((signed - flip * (cell * 2 - 1) * half) * step / np.hypot(step, 2 * half), face) - 0.017
        d = np.minimum(d, np.maximum(np.minimum(rung, slant), other - half))
    return np.maximum(d, np.maximum(min(start, end) - t, t - max(start, end)))


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    Q = P.copy()
    b.add(_truss(Q, 'y', 0.10, 5.30, 0.24, 0.65).astype(F), STEEL)
    R = P - v(0, 4.98, 0)
    R[:, 1] += 0.0016 * x * x
    b.add(_truss(R, 'x', 0.24, -5.45, 0.24, 0.63).astype(F), STEEL)
    b.add(box(P, (0, 0.06, 0), (0.42, 0.09, 0.42), 0.02), CONCRETE)
    b.add(box(P, (0, 0.165, 0), (0.32, 0.015, 0.32), 0.004), STEEL)
    for i in (-1, 1):
        for j in (-1, 1):
            b.add(tube(P, (0.27 * i, 0.16, 0.27 * j), (0.27 * i, 0.22, 0.27 * j), 0.024, r=0.004), STEEL)
    S = rot(P, (CX, CY, 0.30), 'z', -3)
    bend = 0.10 * smooth(0.5, 0.0, np.linalg.norm(S[:, :2] - v(-WIDE, -HIGH), axis=1))
    S[:, 2] += bend
    plate = box(S, (0, 0, 0), (WIDE, HIGH, 0.016), 0.012)
    if detail:
        for px, py in ((0.62, 0.25), (-0.31, -0.42), (-0.78, 0.30)):
            plate = np.maximum(plate, -(np.hypot(S[:, 0] - px, S[:, 1] - py) - 0.017))
        plate = plate + (noise(P, 5, 3) - 0.5) * 0.008
    b.add(np.where(S[:, 2] > 0, plate, plate).astype(F), SIGN)
    b.m = np.where((b.m == SIGN) & (S[:, 2] < 0.002), BACK, b.m).astype(np.int8)
    for h in (-0.36, 0.36):
        b.add(box(S, (0, h, -0.036), (WIDE - 0.10, 0.026, 0.018), 0.004), STEEL)
    return b.done()


def paint(P, N, mat, ao, curv):
    color, rough, metal = pintar(P, N, mat, ao, curv, {
        STEEL: ('tinta', (0.150, 0.145, 0.130), (0.270, 0.260, 0.235), {'ferrugem': 1.15}),
        SIGN: ('tinta', (0.018, 0.085, 0.050), (0.040, 0.150, 0.090), {'ferrugem': 0.72}),
        BACK: ('ferro', (0.13, 0.125, 0.12), (0.27, 0.26, 0.25), {'ferrugem': 0.6}),
        CONCRETE: ('concreto', (0.15, 0.143, 0.132), (0.33, 0.315, 0.29), {})}, barro=0.4)
    S = rot(P, (CX, CY, 0.30), 'z', -3)
    u = np.clip((S[:, 0] + WIDE) / (2 * WIDE) * 879, 0, 879).astype(int)
    w = np.clip((HIGH - S[:, 1]) / (2 * HIGH) * 527, 0, 527).astype(int)
    ink = FACE[w, u] * (mat == SIGN) * smooth(0.22, 0.32, fbm(P, 9, 4, 8)) * (color[:, 0] < 0.10)
    return mix(color, v(0.50, 0.49, 0.44), ink * 0.92), rough, metal
