"""Partes que todo veículo abandonado usa: roda, eixo e a pintura velha."""
import numpy as np
from formas import *
from materiais import pintar

PAINT, STEEL, BLACK, GLASS, TIRE, SEAT, LAMP, TAIL, CABIN, SECOND, WOOD = range(11)


def roda(b, P, sx, x, at, radius, width, detail, flat=0.0, holes=8):
    """Roda em pé: sx = lado (+1/-1), x = meio da banda, at = z do eixo, flat = quanto murchou (m)."""
    y = P[:, 1]
    c = radius - flat
    W = P.copy()
    if flat:
        W[:, 0] -= sx * flat * 0.6 * smooth(0.14, 0.0, y)
    ang, ray = np.arctan2(y - c, P[:, 2] - at), np.hypot(y - c, P[:, 2] - at)
    tire = tube(W, (sx * (x - width / 2), c, at), (sx * (x + width / 2), c, at), radius, r=0.045)
    if detail:
        zig = np.abs(((ang * 30 / np.pi) + np.sign(P[:, 0] - sx * x) * 0.25) % 1 - 0.5)
        tire = tire + (ray > radius - 0.02) * (0.009 * smooth(0.12, 0.05, zig) + 0.008 * smooth(0.008, 0.004, np.abs(np.abs(P[:, 0] - sx * x) - width * 0.17)))
        tire = tire + 0.003 * smooth(0.004, 0.001, np.abs(ray - radius * 0.80))
    b.add(np.maximum(tire, 0.002 - y).astype(F), TIRE)
    rim = radius * 0.62
    b.cut(tube(P, (sx * (x + width * 0.22), c, at), (sx * (x + width), c, at), rim, rim * 1.06), 0.008, STEEL)
    dish = tube(P, (sx * (x - 0.02), c, at), (sx * (x + width * 0.27), c, at), rim, rim * 0.98, 0.01)
    turn = (ang * holes / (2 * np.pi)) % 1 - 0.5
    hole = np.hypot(turn * 2 * np.pi / holes * ray, ray - rim * 0.72) - rim * 0.13
    dish = np.maximum(dish, -np.maximum(hole, x + width * 0.10 - sx * P[:, 0]))
    b.add(dish.astype(F), STEEL)
    b.add(tube(P, (sx * (x + width * 0.15), c, at), (sx * (x + width * 0.46), c, at), rim * 0.30, rim * 0.24, 0.012), STEEL, 0.02)


def frestas(x, y, z, lines):
    """Distância até a fresta mais próxima. lines: (condição, distância)."""
    out = np.full(len(x), 1.0, F)
    for where, d in lines:
        out = np.where(where, np.minimum(out, d), out)
    return out


def pintura(P, N, mat, ao, curv, color, second, rust=0.75):
    return pintar(P, N, mat, ao, curv, {
        PAINT: ('tinta', *color, {'ferrugem': rust}), SECOND: ('tinta', *second, {'ferrugem': rust}),
        STEEL: ('ferro', (0.09, 0.085, 0.08), (0.20, 0.19, 0.18), {'ferrugem': 0.95}),
        BLACK: ('plastico', (0.022, 0.021, 0.020), (0.075, 0.071, 0.066), {}),
        GLASS: ('vidro', (0.012, 0.016, 0.017), (0.045, 0.052, 0.050), {'sujeira': 1.0}),
        TIRE: ('borracha', (0.017, 0.0165, 0.016), (0.062, 0.058, 0.054), {}),
        SEAT: ('pano', (0.050, 0.038, 0.029), (0.125, 0.098, 0.072), {}),
        LAMP: ('vidro', (0.30, 0.29, 0.25), (0.50, 0.49, 0.43), {'sujeira': 0.7}),
        TAIL: ('vidro', (0.110, 0.012, 0.008), (0.230, 0.030, 0.020), {'sujeira': 0.7}),
        CABIN: ('plastico', (0.030, 0.027, 0.024), (0.085, 0.074, 0.062), {}),
        WOOD: ('madeira', (0.100, 0.060, 0.034), (0.30, 0.205, 0.125), {'fibra': 'z', 'tabua': 0.16})}, poeira=0.45, barro=0.62)
