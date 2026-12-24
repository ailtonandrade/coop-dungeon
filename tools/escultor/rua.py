"""Rua de 8 x 8 m, perfil dos cruzamentos do mapa: asfalto entre x = -3 e 3, meio-fio e calçada de
pedra portuguesa nos lados, chão em y = 0. Emenda sem costura com qualquer vizinha.
tipo: reta, rachada, buraco, t (cruzamento em T, calçada inteira só em +X)."""
import numpy as np
from formas import *

LO, HI = (-4.0, -0.30, -4.0), (4.0, 0.22, 4.0)
ENCAIXE = (0, 2)
TOM = 0.62
GRID, TRIS, SIZE, TEXEL = 0.032, 1500, 2048, 0.03
FINE, EDGE, AO_STEPS = 0.003, 0.02, (0.01, 0.03, 0.07, 0.16)
ASPHALT, TAR, GRAVEL, CONCRETE, STONE, BED, IRON, SAND, WHITE = range(9)
CURB, TOP = 3.0, 0.105
FLAT = v(1, 0, 1)
# Linhas da malha: uma a cada meio metro e as quinas do meio-fio.
_EVERY = np.arange(-4, 4.01, 0.5)
_CURB = np.array([2.68, 2.985, 3.02, 3.13])
CHAO = (np.concatenate([_EVERY, _CURB, -_CURB]), np.concatenate([_EVERY, _CURB, -_CURB]))


def _inner(P):
    """1 no meio da peça, 0 nas emendas em Z e X: remendo e buraco não cortam na borda."""
    return smooth(4.0, 3.2, np.abs(P[:, 2])) * smooth(4.02, 3.6, np.abs(P[:, 0]))


def _curb(P, tipo):
    """Distância até a face do meio-fio (negativa = calçada)."""
    x, z = P[:, 0], P[:, 2]
    if tipo != 't':
        return CURB - np.abs(x)
    corner = np.maximum(x + CURB, CURB - np.abs(z))
    return np.minimum(CURB - x, corner)


def _hole(P, tipo):
    x, z = P[:, 0], P[:, 2]
    warp = (noise(P, 3.1, 4) - 0.5) * 0.55
    spots = {'reta': [(1.5, 1.9, 0.30, 0.36)], 'rachada': [(-1.3, 0.8, 0.55, 0.75), (1.7, -2.2, 0.36, 0.42)],
             'buraco': [(0.4, 0.2, 1.35, 1.7), (-1.9, 2.4, 0.45, 0.5), (2.1, -2.6, 0.4, 0.35)], 't': [(0.9, 1.2, 0.40, 0.5)]}[tipo]
    out = np.full(len(P), -9.0, F)
    for cx, cz, rx, rz in spots:
        out = np.maximum(out, 1 - np.hypot((x - cx + warp) / rx, (z - cz + warp * 0.6) / rz))
    return out


def _drift(P, tipo):
    """Areia que o vento junta na sarjeta: espessura (m), negativa onde não há."""
    flat, k = P * FLAT, _inner(P)
    pile = noise(flat, (1.1, 1, 0.9), 12) * k + 0.36 * (1 - k)
    return 0.040 * smooth(0.95, 0.0, _curb(P, tipo)) * smooth(0.38, 0.82, pile + (noise(flat, 9, 3) - 0.5) * 0.16) - 0.010


def _lines(P, tipo):
    x, z = P[:, 0], P[:, 2]
    if tipo != 't':
        return (np.abs(x) < 0.06) & (np.abs((z % 2.0) - 1.0) < 0.5)
    bars = lambda a, b: (np.abs(np.abs(a) - 3.45) < 0.42) & (np.abs(b) < 2.75) & (np.abs((b % 0.8) - 0.4) < 0.2)
    return bars(z, x) | (bars(x, z) & (x < 0))


def shape(P, detail, tipo):
    x, y, z = P.T
    flat, inner = P * FLAT, _inner(P)
    to_curb = _curb(P, tipo)
    road = 0.018 + (noise(flat, 0.9, 2) - 0.5) * 0.030 * inner
    hole = _hole(flat, tipo)
    deep = 0.20 if tipo == 'buraco' else 0.075
    road = road - deep * smooth(0.0, 0.42 if tipo == 'buraco' else 0.28, hole)
    m = np.where(hole > 0.07, GRAVEL, ASPHALT)
    patch = np.minimum(0.52 - np.abs(x + 1.5 + 0.04 * np.sin(z * 9)), 0.95 - np.abs(z + 2.0 + 0.05 * np.sin(x * 11)))
    m = np.where((patch > 0) & (m == ASPHALT), TAR, m)
    road = road + 0.010 * smooth(0.0, 0.05, patch)
    m = np.where(_lines(P, tipo) & (m == ASPHALT), WHITE, m)
    tired = {'reta': 0.0, 't': 0.0, 'rachada': 0.55, 'buraco': 0.8}[tipo]
    if detail:
        grain = emenda(flat, 64, 2, 0)
        road = road + (grain - 0.5) * np.where(m == TAR, 0.003, 0.007)
        warp = (emenda(flat, 8, 3, 1) - 0.5) * 0.35
        crack, _ = pedras(x + warp, z + warp * 0.8, 0.875, 3)
        fine, _ = pedras(x + warp * 0.35, z - warp * 0.35, 6, 9)
        wear = smooth(0.62 - tired * 0.35, 0.72 - tired * 0.35, noise(flat, 0.7, 8)) * inner + smooth(-0.55, 0.05, hole) * (hole < 0.12)
        gap = np.maximum(smooth(0.011, 0.002, crack + (grain - 0.5) * 0.006), smooth(0.006, 0.001, fine) * np.clip(wear, 0, 1))
        road = road - 0.014 * gap * (m != TAR)
        gravel, _ = pedras(x, z, 24, 5)
        road = np.where(m == GRAVEL, road + np.minimum(gravel, 0.012) * 1.1, road)
    gutter = to_curb < 0.32
    road = np.where(gutter, 0.010 - 0.014 * smooth(0.32, 0.0, to_curb), road)
    m = np.where(gutter, CONCRETE, m)
    drift = _drift(P, tipo)
    m = np.where(drift > np.where(gutter, 0.0, 0.004), SAND, m)
    road = road + np.maximum(drift, 0)
    b = Build(P)
    b.add((y - road).astype(F), ASPHALT)
    b.m = m.astype(np.int8)
    # Meio-fio em blocos de 1 m.
    along = z if tipo != 't' else np.where((x < 0) & (np.abs(z) - CURB < x + 4.0) & (np.abs(z) - CURB < 0.25), x, z)
    block = np.floor(along) + np.sign(x) * 2
    sink = (0.010 * ((block * 7) % 3) + 0.030 * (block == 1)) * inner
    curb = smax(np.abs(to_curb + 0.07) - 0.072, y - TOP - 0.004 + sink, 0.020)
    if detail:
        curb = curb + 0.012 * smooth(0.012, 0.003, np.abs(along - np.round(along))) + (emenda(P, 16, 4, 2) - 0.5) * 0.010
    broken = 0.10 - np.linalg.norm(P - v(CURB, 0.11, 1.45), axis=1) + (noise(P, 14, 3) - 0.5) * 0.10
    b.add(smax(curb, broken, 0.01).astype(F), CONCRETE)
    if tipo in ('reta', 'rachada'):
        b.cut(box(P, (CURB + 0.02, 0.01, -2.0), (0.28, 0.055, 0.42), 0.02), 0.01, CONCRETE)
    # Calçada.
    walk = TOP + (noise(flat, 0.8, 5) - 0.5) * 0.030 * inner
    lost = noise(flat, 1.35, 7) * inner + (noise(flat, 7, 9) - 0.5) * 0.12
    bare = smooth(0.62 - tired * 0.12, 0.635 - tired * 0.12, lost)
    walk = walk - 0.028 * bare
    wm = np.where(bare > 0.5, BED, STONE)
    if detail:
        joint, number = pedras(x, z, 16, 21)
        walk = walk + (number - 0.5) * 0.007 * (wm == STONE) - 0.010 * smooth(0.007, 0.001, joint) * (wm == STONE)
        walk = walk + (emenda(flat, 32, 3, 3) - 0.5) * np.where(wm == BED, 0.020, 0.004)
    side = np.maximum(y - walk, to_curb + 0.135)
    first = b.d.copy()
    b.add(side.astype(F), STONE)
    b.m = np.where(side < first, wm, b.m).astype(np.int8)
    b.d = np.maximum(b.d, -0.28 - y).astype(F)
    return b.done()


def paint(P, N, mat, ao, curv, tipo):
    n = len(P)
    x, y, z = P.T
    flat, inner = P * FLAT, _inner(P)
    to_curb = _curb(P, tipo)
    color, rough = np.zeros((n, 3), F), np.full(n, 0.9, F)
    grain, mid = emenda(flat, 64, 2, 0), emenda(flat, 8, 4, 5)
    wide = noise(flat, 0.6, 6) * inner + 0.5 * (1 - inner)
    dust = np.clip(0.30 + 0.75 * (wide - 0.35) + 0.45 * (mid - 0.5) + 0.6 * (1 - ao), 0, 1)
    sand = mix(v(0.175, 0.138, 0.098), v(0.30, 0.240, 0.172), grain * 0.6 + mid * 0.4)
    heap = smooth(-0.009, 0.006, _drift(P, tipo) + (grain - 0.5) * 0.006)

    def put(m, c, r):
        s = mat == m
        color[s], rough[s] = np.broadcast_to(c, (n, 3))[s], np.broadcast_to(r, n)[s]
    asphalt = mix(v(0.075, 0.073, 0.072), v(0.215, 0.205, 0.19), np.clip(grain * 0.9 + (mid - 0.5) * 0.7 - 0.1, 0, 1))
    if tipo != 't':
        track = sum(np.exp(-((x - at) / 0.30) ** 2) for at in (-2.2, -0.75, 0.75, 2.2))
        asphalt = asphalt * (1.05 - 0.20 * track * mid)[:, None]
    oil = smooth(0.70, 0.80, noise(flat, 1.6, 15) * inner)
    asphalt = mix(asphalt, v(0.035, 0.033, 0.032), oil * 0.7)
    warp = (emenda(flat, 8, 3, 1) - 0.5) * 0.35
    crack, _ = pedras(x + warp, z + warp * 0.8, 0.875, 3)
    asphalt = mix(asphalt, v(0.026, 0.024, 0.022), smooth(0.014, 0.003, crack) * 0.8)
    near = smooth(1.5, 0.3, to_curb)
    dirty = mix(asphalt, sand, np.clip(dust * (0.20 + 0.35 * near) + heap * 0.85, 0, 0.95))
    put(ASPHALT, dirty, 0.88 - 0.35 * oil)
    worn = smooth(0.42, 0.60, mid * 0.55 + grain * 0.5)
    put(WHITE, mix(mix(v(0.42, 0.41, 0.385), v(0.66, 0.65, 0.615), grain), dirty, np.clip(worn * 0.9 + 0.12, 0, 1)), 0.8)
    put(TAR, mix(mix(v(0.045, 0.043, 0.042), v(0.10, 0.097, 0.092), grain), sand, dust * 0.3), 0.8)
    _, pebble = pedras(x, z, 24, 5)
    earth = mix(v(0.15, 0.125, 0.10), v(0.34, 0.30, 0.25), pebble)
    put(GRAVEL, mix(earth, sand * 0.7, 0.45 + 0.4 * (1 - ao)) * (0.55 + 0.45 * ao)[:, None], 0.95)
    concrete = mix(v(0.235, 0.222, 0.20), v(0.42, 0.40, 0.365), np.clip(mid * 0.9 + (grain - 0.5) * 0.4 + 0.25 * np.clip(curv, 0, 1), 0, 1))
    streak = smooth(0.55, 0.75, noise(P, (3, 0.6, 9), 4)) * inner
    put(CONCRETE, mix(mix(concrete, v(0.10, 0.09, 0.075), np.clip(streak * 0.45 + (1 - ao) * 0.7, 0, 0.85)), sand, np.clip(dust * 0.35 + heap * 0.8, 0, 0.95)), 0.92)
    # Pedra portuguesa: a onda preta fecha a cada 4 m.
    joint, number = pedras(x, z, 16, 21)
    dark = np.abs(np.abs(x) - 3.58 - 0.16 * np.sin(z * np.pi / 2)) - 0.13 + (number - 0.5) * 0.06 < 0
    white, black = mix(v(0.225, 0.208, 0.180), v(0.40, 0.375, 0.330), number), mix(v(0.055, 0.054, 0.056), v(0.135, 0.13, 0.128), number)
    stone = np.where(dark[:, None], black, white) * (0.82 + 0.3 * grain)[:, None]
    stone = mix(stone, v(0.13, 0.10, 0.070), smooth(0.008, 0.002, joint) * 0.85)
    put(STONE, mix(stone, sand * 0.75, np.clip(dust * 0.55, 0, 0.6)), 0.78 + 0.15 * dust)
    put(BED, mix(sand * 0.42, sand * 0.85, np.clip(mid * 0.7 + grain * 0.5 - 0.1, 0, 1)), 0.97)
    put(SAND, sand, 0.98)
    return color, rough, np.zeros(n, F)
