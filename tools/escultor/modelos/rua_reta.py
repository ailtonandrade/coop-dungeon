"""Pedaço de rua de 8 x 8 m que emenda ao longo de Z: meia pista de asfalto rachado (faixa amarela
em x = -4, o meio da rua), sarjeta com areia, meio-fio e calçada de pedra portuguesa faltando pedra."""
import numpy as np
from formas import *

LO, HI = (-4.0, -0.22, -4.0), (4.0, 0.24, 4.0)
ENCAIXE = (0, 2)
TOM = 0.55
GRID, TRIS, SIZE, TEXEL = 0.032, 1500, 2048, 0.03
FINE, EDGE, AO_STEPS = 0.003, 0.02, (0.01, 0.03, 0.07, 0.16)
ASPHALT, TAR, GRAVEL, CONCRETE, STONE, BED, IRON, SAND, YELLOW = range(9)
CURB = 1.95


def _inner(z):
    """1 no meio da peça, 0 nas emendas: remendo e buraco não cortam na borda."""
    return smooth(4.0, 3.2, np.abs(z))


def _hole(P):
    x, z = P[:, 0], P[:, 2]
    warp = (noise(P, 3.1, 4) - 0.5) * 0.55
    a = 1 - np.hypot((x + 1.35 + warp) / 0.62, (z - 1.1 + warp * 0.6) / 0.85)
    b = 1 - np.hypot((x - 0.55 + warp) / 0.34, (z + 2.3 - warp) / 0.42)
    return np.maximum(a, b)


def _drift(P):
    """Areia que o vento junta na sarjeta: espessura (m), negativa onde não há."""
    flat = P * v(1, 0, 1)
    pile = noise(flat, (2.0, 1, 0.9), 12) * _inner(P[:, 2]) + 0.36 * (1 - _inner(P[:, 2]))
    return 0.045 * smooth(0.95, CURB, P[:, 0]) * smooth(0.36, 0.80, pile + (noise(flat, 9, 3) - 0.5) * 0.16) - 0.010


def shape(P, detail):
    x, y, z = P.T
    inner = _inner(z)
    crown = 0.035 * smooth(1.6, -4.0, x)
    road = crown + (noise(P * v(1, 0, 1), 0.9, 2) - 0.5) * 0.045 * inner
    hole = _hole(P * v(1, 0, 1))
    road = road - 0.085 * smooth(0.0, 0.28, hole)
    m = np.where(hole > 0.10, GRAVEL, ASPHALT)
    patch = np.minimum(0.52 - np.abs(x + 2.6 + 0.04 * np.sin(z * 9)), 0.95 - np.abs(z + 1.7 + 0.05 * np.sin(x * 11)))
    m = np.where(patch > 0, TAR, m)
    road = road + 0.012 * smooth(0.0, 0.05, patch)
    line = np.abs(np.abs(x + 3.86) - 0.0) < 0.055
    m = np.where(line & (m == ASPHALT), YELLOW, m)
    if detail:
        flat = P * v(1, 0, 1)
        grain = emenda(flat, 64, 2, 0)
        road = road + (grain - 0.5) * np.where(m == TAR, 0.003, 0.007)
        warp = (emenda(flat, 8, 3, 1) - 0.5) * 0.35
        crack, _ = pedras(x + warp, z + warp * 0.8, 0.875, 3)
        fine, _ = pedras(x + warp * 0.35, z - warp * 0.35, 6, 9)
        tired = smooth(0.50, 0.62, noise(flat, 0.7, 8)) * inner + smooth(-0.55, 0.05, hole) * (hole < 0.12)
        gap = np.maximum(smooth(0.011, 0.002, crack + (grain - 0.5) * 0.006), smooth(0.006, 0.001, fine) * np.clip(tired, 0, 1))
        road = road - 0.014 * gap * (m != TAR)
        gravel, _ = pedras(x, z, 24, 5)
        road = np.where(m == GRAVEL, road + np.minimum(gravel, 0.012) * 1.1, road)
    # Sarjeta de concreto e areia acumulada nela.
    gutter = x > 1.55
    road = np.where(gutter, 0.004 - 0.02 * smooth(1.55, CURB, x), road)
    m = np.where(gutter, CONCRETE, m)
    drift = _drift(P)
    m = np.where(drift > np.where(gutter, 0.0, 0.004), SAND, m)
    road = road + np.maximum(drift, 0) * 1.0
    d = (y - road)
    b = Build(P)
    b.add(np.maximum(d, x - CURB - 0.05).astype(F), ASPHALT)
    b.m = m.astype(np.int8)
    # Meio-fio em blocos de 1 m, um deles afundado e quebrado.
    block = np.floor(z)
    sink = 0.05 * (block == 1) + 0.012 * ((block * 7) % 3)
    seam = np.abs(((z + 0.5) % 1) - 0.5)
    seam = np.abs(z - np.round(z))
    curb = smax(np.abs(x - CURB - 0.075) - 0.078, y - 0.150 + sink, 0.022)
    if detail:
        curb = curb + 0.012 * smooth(0.012, 0.003, seam) + (emenda(P, 16, 4, 2) - 0.5) * 0.010
    broken = 0.10 - np.linalg.norm(P - v(CURB, 0.15, 1.95), axis=1) + (noise(P, 14, 3) - 0.5) * 0.10
    b.add(smax(curb, broken, 0.01).astype(F), CONCRETE)
    # Boca de lobo: vão no meio-fio com grade.
    b.cut(box(P, (CURB + 0.02, 0.03, -2.0), (0.30, 0.068, 0.42), 0.02), 0.01, CONCRETE)
    # Calçada.
    walk = 0.142 + (noise(P * v(1, 0, 1), 0.8, 5) - 0.5) * 0.06 * inner
    root = smooth(0.95, 0.0, np.hypot(x - 3.25, z - 0.4)) * 0.045
    lost = noise(P * v(1, 0, 1), 1.35, 7) * inner + (noise(P * v(1, 0, 1), 7, 9) - 0.5) * 0.12
    bare = smooth(0.645, 0.66, lost)
    walk = walk + root - 0.035 * bare
    wm = np.where(bare > 0.5, BED, STONE)
    if detail:
        joint, number = pedras(x, z, 16, 21)
        lift = (number - 0.5) * 0.007 * (wm == STONE)
        walk = walk + lift - 0.010 * smooth(0.007, 0.001, joint) * (wm == STONE)
        walk = walk + (emenda(P * v(1, 0, 1), 32, 3, 3) - 0.5) * np.where(wm == BED, 0.020, 0.004)
    side = np.maximum(y - walk, CURB + 0.14 - x)
    first = b.d.copy()
    b.add(side.astype(F), STONE)
    b.m = np.where((side < first), wm, b.m).astype(np.int8)
    b.d = np.maximum(b.d, -0.20 - y).astype(F)
    return b.done()


def paint(P, N, mat, ao, curv):
    n = len(P)
    x, y, z = P.T
    flat = P * v(1, 0, 1)
    color, rough = np.zeros((n, 3), F), np.full(n, 0.9, F)
    grain = emenda(flat, 64, 2, 0)
    mid = emenda(flat, 8, 4, 5)
    wide = noise(flat, 0.6, 6) * _inner(z) + 0.5 * (1 - _inner(z))
    dust = np.clip(0.30 + 0.75 * (wide - 0.35) + 0.45 * (mid - 0.5) + 0.6 * (1 - ao), 0, 1)
    sand = mix(v(0.175, 0.138, 0.098), v(0.30, 0.240, 0.172), grain * 0.6 + mid * 0.4)
    heap = smooth(-0.009, 0.006, _drift(P) + (grain - 0.5) * 0.006)

    def put(m, c, r):
        s = mat == m
        color[s], rough[s] = np.broadcast_to(c, (n, 3))[s], np.broadcast_to(r, n)[s]
    asphalt = mix(v(0.075, 0.073, 0.072), v(0.215, 0.205, 0.19), np.clip(grain * 0.9 + (mid - 0.5) * 0.7 - 0.1, 0, 1))
    track = np.exp(-((x + 2.9) / 0.35) ** 2) + np.exp(-((x + 0.9) / 0.35) ** 2)
    asphalt = asphalt * (1.05 - 0.22 * track * mid)[:, None]
    oil = smooth(0.70, 0.80, noise(flat, 1.6, 15) * _inner(z))
    asphalt = mix(asphalt, v(0.035, 0.033, 0.032), oil * 0.7)
    edge = smooth(0.2, 1.55, x)
    crack, _ = pedras(x + (emenda(flat, 8, 3, 1) - 0.5) * 0.35, z + (emenda(flat, 8, 3, 1) - 0.5) * 0.28, 0.875, 3)
    asphalt = mix(asphalt, v(0.026, 0.024, 0.022), smooth(0.014, 0.003, crack) * 0.8)
    dirty = mix(asphalt, sand, np.clip(dust * (0.22 + 0.40 * edge) + heap * 0.85, 0, 0.95))
    put(ASPHALT, dirty, 0.88 - 0.35 * oil)
    worn = smooth(0.42, 0.60, mid * 0.55 + grain * 0.5)
    put(YELLOW, mix(mix(v(0.47, 0.32, 0.075), v(0.55, 0.42, 0.17), grain), dirty, np.clip(worn + 0.25, 0, 1)), 0.8)
    put(TAR, mix(mix(v(0.045, 0.043, 0.042), v(0.10, 0.097, 0.092), grain), sand, dust * 0.3), 0.8)
    _, pebble = pedras(x, z, 24, 5)
    put(GRAVEL, mix(mix(v(0.15, 0.125, 0.10), v(0.34, 0.30, 0.25), pebble), sand * 0.7, 0.45 + 0.4 * (1 - ao)), 0.95)
    concrete = mix(v(0.235, 0.222, 0.20), v(0.42, 0.40, 0.365), np.clip(mid * 0.9 + (grain - 0.5) * 0.4 + 0.25 * np.clip(curv, 0, 1), 0, 1))
    streak = smooth(0.55, 0.75, noise(P, (3, 0.6, 9), 4)) * _inner(z)
    put(CONCRETE, mix(mix(concrete, v(0.10, 0.09, 0.075), np.clip(streak * 0.45 + (1 - ao) * 0.7, 0, 0.85)), sand, np.clip(dust * 0.35 + heap * 0.8, 0, 0.95)), 0.92)
    # Pedra portuguesa: ondas pretas no branco (a onda fecha a cada 4 m), encardidas.
    joint, number = pedras(x, z, 16, 21)
    wave = np.abs(x - 3.05 - 0.30 * np.sin(z * np.pi / 2)) - 0.26 + (number - 0.5) * 0.07
    dark = wave < 0
    white = mix(v(0.225, 0.208, 0.180), v(0.40, 0.375, 0.330), number)
    black = mix(v(0.055, 0.054, 0.056), v(0.135, 0.13, 0.128), number)
    stone = np.where(dark[:, None], black, white) * (0.82 + 0.3 * grain)[:, None]
    gap = smooth(0.008, 0.002, joint)
    stone = mix(stone, v(0.13, 0.10, 0.070), gap * 0.85)
    put(STONE, mix(stone, sand * 0.75, np.clip(dust * 0.55, 0, 0.6)), 0.78 + 0.15 * dust)
    put(BED, mix(sand * 0.42, sand * 0.85, np.clip(mid * 0.7 + grain * 0.5 - 0.1, 0, 1)), 0.97)
    put(SAND, sand, 0.98)
    return color, rough, np.zeros(n, F)
