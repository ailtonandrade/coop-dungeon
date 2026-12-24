"""Parede de dentro de loja velha: barra de tinta a óleo embaixo, reboco em cima, tábuas e papel rasgado. 8 x 4 m."""
from fachadas.base import *

HIGH = 4.0


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    parede(b, P, detail, -0.02, 6)
    b.add(box(P, (4, 0.08, 0.02), (9, 0.09, 0.022), 0.005), WOOD)
    b.add(box(P, (4, 1.36, 0.015), (9, 0.035, 0.020), 0.005), WOOD)
    for i, (cx, cy, w, h, t) in enumerate(((1.2, 2.05, 0.30, 0.42, 3), (1.95, 1.95, 0.22, 0.30, -5), (5.4, 2.10, 0.34, 0.24, 2), (6.6, 2.0, 0.24, 0.34, -3))):
        Q = rot(P, (cx, cy, 0.045), 'z', t)
        torn = (noise(P, 11, i) - 0.5) * 0.12
        b.add(np.maximum(box(Q, (0, 0, 0), (w, h, 0.003)), box(Q, (0, 0, 0), (w - 0.03, h - 0.03, 0.02)) + torn).astype(F), CLOTH)
    b.add(((np.hypot(y - 2.9 + 0.05 * np.sin(x * np.pi / 4) ** 2, z - 0.05) - 0.012) * 0.8).astype(F), DARK)
    return b.done()


def paint(P, N, mat, ao, curv):
    color, rough, metal = pintura(P, N, mat, ao, curv, ((0.260, 0.235, 0.180), (0.440, 0.400, 0.310)))
    low = (mat == PLASTER) & (P[:, 1] < 1.36)
    worn = smooth(0.36, 0.55, fbm(volta(P), 5, 5, 8))
    color[low] = mix(color, np.tile(v(0.030, 0.115, 0.105), (len(P), 1)), worn)[low]
    paper = mat == CLOTH
    ink = (P[:, 1] * 14) % 1 > 0.55
    color[paper] = np.where(ink[:, None], v(0.22, 0.05, 0.03), v(0.42, 0.36, 0.25))[paper]
    return color, rough, metal
