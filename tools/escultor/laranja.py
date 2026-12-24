"""Alvenaria de morro: tijolo furado à vista, massa escorrida, pilar e viga de concreto. Repete a cada 8 x 3 m."""
from fachadas.base import *

HIGH = 3.0
L, T = 8.0 / 28, 3.0 / 15


def bloco(x, y):
    row = np.floor(y / T)
    q = x / L + 0.5 * (row % 2)
    col = np.floor(q)
    d = np.minimum(np.minimum(q - col, 1 - (q - col)) * L, np.minimum(y / T - row, 1 - (y / T - row)) * T)
    name = np.modf(np.abs(np.sin((col % 28) * 12.9898 + (row % 15) * 78.233) * 43758.547))[0]
    return d, name


def muro(b, P, detail):
    x, y, z = P.T
    d, name = bloco(x, y)
    R = volta(P)
    sloppy = 0.014 + 0.020 * noise(R, 5, 3)
    joint = smooth(sloppy, sloppy * 0.5, d)
    brick = z + 0.012 * (name - 0.5) - 0.010 * joint * noise(R, 9, 6)
    if detail:
        groove = np.abs((((y / T) % 1) * 7) % 1 - 0.5)
        brick = brick + 0.0035 * smooth(0.18, 0.05, groove) * (1 - joint) + (fbm(R, 30, 3, 9) - 0.5) * 0.006
    b.add(brick.astype(F), BRICK)
    b.m = np.where((b.m == BRICK) & (joint > 0.5), MORTAR, b.m).astype(np.int8)
    for at in (0.0, 4.0, 8.0):
        b.add((box(P, (at, 1.5, 0), (0.12, 3, 0.022), 0.006) + (fbm(R, 11, 4, 13) - 0.5) * 0.018).astype(F), TRIM)
    b.add((box(P, (4, 2.86, 0), (9, 0.15, 0.028), 0.006) + (fbm(R, 11, 4, 14) - 0.5) * 0.018).astype(F), TRIM)


def pinta(P, N, mat, ao, curv):
    color, rough, metal = pintura(P, N, mat, ao, curv)
    _, name = bloco(P[:, 0], P[:, 1])
    tone = mix(v(0.190, 0.072, 0.034), v(0.390, 0.165, 0.080), np.clip(name * 0.75 + 0.35 * (fbm(volta(P), 3, 4, 8) - 0.3), 0, 1))
    burnt = v(0.105, 0.052, 0.034)
    tone = np.where((name > 0.88)[:, None], mix(tone, burnt, 0.55), tone)
    drip = smooth(0.50, 0.70, fbm(volta(P, 0.06), 5, 4, 31))
    tone = tone * (0.5 + 0.5 * ao)[:, None] * (1 - 0.45 * drip)[:, None]
    color = np.where((mat == BRICK)[:, None], tone, color)
    # Uma demão de cal que alguém começou e não acabou.
    lime = smooth(0.545, 0.60, fbm(volta(P), 0.9, 4, 44)) * ((mat == BRICK) | (mat == MORTAR))
    return mix(color, v(0.255, 0.290, 0.262) * (0.7 + 0.6 * fbm(volta(P), 14, 3, 5))[:, None], lime * 0.75), rough, metal
