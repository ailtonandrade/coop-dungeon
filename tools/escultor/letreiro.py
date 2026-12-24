"""Letra e símbolo pintados numa face: desenha uma vez em imagem e busca a cor por posição."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from formas import F, fbm, mix, smooth, v

FONT = str(Path(__file__).resolve().parents[2] / 'ui' / 'fonts' / 'ChakraPetch-Bold.ttf')


def fonte(size):
    return ImageFont.truetype(FONT, size)


def simbolo(draw, x, y, r, color, back):
    """Marca da Sinapse: um olho dentro de um hexágono, com três terminações de neurônio."""
    hexa = lambda k: [(x + k * np.cos(a), y + k * np.sin(a)) for a in np.arange(6) * np.pi / 3 + np.pi / 6]
    for i in (0, 2, 4):
        a = i * np.pi / 3 + np.pi / 6
        end = (x + r * 1.45 * np.cos(a), y + r * 1.45 * np.sin(a))
        draw.line([(x + r * 0.9 * np.cos(a), y + r * 0.9 * np.sin(a)), end], color, int(r * 0.14))
        draw.ellipse([end[0] - r * 0.17, end[1] - r * 0.17, end[0] + r * 0.17, end[1] + r * 0.17], color)
    draw.polygon(hexa(r), color)
    draw.polygon(hexa(r * 0.82), back)
    draw.ellipse([x - r * 0.62, y - r * 0.36, x + r * 0.62, y + r * 0.36], color)
    draw.ellipse([x - r * 0.25, y - r * 0.25, x + r * 0.25, y + r * 0.25], back)


def tela(wide, high, back, paint):
    """paint(draw) desenha numa imagem wide x high; cores em 0..255 de tela. Devolve cores de luz."""
    img = Image.new('RGB', (wide, high), back)
    paint(ImageDraw.Draw(img))
    return (np.asarray(img, F) / 255) ** 2.2


def aplica(color, face, u, t, where, P, gasto=0.3, seed=8):
    """u, t = 0..1 na face (t para cima). gasto = quanto a tinta já caiu."""
    h, w = face.shape[:2]
    ink = face[np.clip(((1 - t) * h).astype(int), 0, h - 1), np.clip((u * w).astype(int), 0, w - 1)]
    worn = fbm(P, 5, 5, seed)
    keep = smooth(gasto + 0.10, gasto + 0.18, worn) * where
    fade = (0.55 + 0.6 * fbm(P, 2, 3, seed + 1))[:, None]
    return mix(color, mix(ink * fade, v(0.22, 0.19, 0.15), 0.22), keep * 0.94)
