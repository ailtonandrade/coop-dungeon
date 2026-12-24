"""Calçada quebrada com meio-fio: módulo de 8 m (x) por 2,6 m (z), rua para +Z. Emenda em X."""
import numpy as np
from formas import *

LO, HI = (-4.0, -0.20, -1.3), (4.0, 0.26, 1.3)
ENCAIXE = (0,)
TOM = 0.8
SOMBRA = 0.62
GRID, TRIS, SIZE, TEXEL = 0.032, 700, 2048, 0.03
FINE, EDGE, AO_STEPS = 0.003, 0.02, (0.01, 0.03, 0.07, 0.16)
CHAO = (np.linspace(-4.0, 4.0, 17), np.array([-1.30, -1.10, -0.8, -0.4, 0.0, 0.4, 0.8, 1.04, 1.08, 1.16, 1.20, 1.30]))
SLAB, CURB, DIRT, STONE = range(4)
FLAT = v(1, 0, 1)
TOP, WIDE = 0.135, 1.0


def _parts(P):
    x, z = P[:, 0], P[:, 2]
    flat, inner = P * FLAT, smooth(4.0, 3.2, np.abs(P[:, 0]))
    col, row = np.floor(x / WIDE), np.floor((z + 1.3) / 0.79)
    joint = np.minimum(np.abs(x - np.round(x / WIDE) * WIDE), np.abs((z + 1.3) - np.round((z + 1.3) / 0.79) * 0.79))
    name = np.modf(np.abs(np.sin((col % 8) * 12.9898 + row * 78.233) * 43758.547))[0].astype(F)
    lost = noise(flat, 0.85, 7) * inner + (noise(flat, 5, 9) - 0.5) * 0.16
    return x, z, flat, inner, joint, name, lost


def shape(P, detail):
    y = P[:, 1]
    x, z, flat, inner, joint, name, lost = _parts(P)
    bare = smooth(0.60, 0.63, lost)
    fx, fz = x / WIDE - np.floor(x / WIDE) - 0.5, (z + 1.3) / 0.79 - np.floor((z + 1.3) / 0.79) - 0.5
    tilt = ((name * 7.3) % 1 - 0.5) * fx * 0.050 + ((name * 3.1) % 1 - 0.5) * fz * 0.050
    top = TOP + (tilt + (name - 0.5) * 0.024) * inner
    top = top + 0.05 * smooth(0.66, 0.80, noise(flat, 0.55, 21)) * inner
    m = np.where(bare > 0.5, DIRT, SLAB)
    top = top - 0.050 * bare
    if detail:
        grain = emenda(flat, 64, 2, 0)
        warp = (emenda(flat, 8, 3, 1) - 0.5) * 0.35
        crack, _ = pedras(x + warp, z + warp, 1.5, 3)
        split = smooth(0.012, 0.002, crack) * ((name * 5.7) % 1 > 0.45)
        slab = -0.012 * smooth(0.012, 0.004, joint) - 0.013 * split + (grain - 0.5) * 0.005
        gravel, _ = pedras(x, z, 24, 5)
        top = top + np.where(m == SLAB, slab, np.minimum(gravel, 0.012) * 1.3 + (emenda(flat, 16, 3, 2) - 0.5) * 0.03)
    block = np.floor(x)
    curb = z > 1.06
    chip = smooth(0.66, 0.76, noise(flat, 2.2, 31)) * inner
    edge = TOP + 0.008 - 0.012 * ((block * 5) % 3) * inner - 0.05 * chip * smooth(1.10, 1.20, z)
    if detail:
        edge = edge - 0.012 * smooth(0.012, 0.003, np.abs(x - np.round(x))) - 0.012 * smooth(0.012, 0.003, np.abs(z - 1.065)) + (emenda(flat, 16, 4, 2) - 0.5) * 0.008
    top = np.where(curb, edge, top)
    m = np.where(curb, CURB, m)
    top = np.where(z > 1.19, np.minimum(top, mix(TOP, -0.03, np.clip((z - 1.20) / 0.10, 0, 1))), top)
    top = np.where(z < -1.10, np.minimum(top, mix(TOP, -0.05, np.clip((-1.10 - z) / 0.20, 0, 1))), top)
    m = np.where(z < -1.10 - 0.15 * noise(flat, 3, 4), DIRT, m)
    return (y - top).astype(F), m.astype(np.int8)


def paint(P, N, mat, ao, curv):
    n = len(P)
    x, z, flat, inner, joint, name, lost = _parts(P)
    grain, mid = emenda(flat, 64, 2, 0), emenda(flat, 8, 4, 5)
    wide = noise(flat, 0.6, 6) * inner + 0.5 * (1 - inner)
    sand = mix(v(0.175, 0.138, 0.098), v(0.30, 0.240, 0.172), grain * 0.6 + mid * 0.4)
    slab = mix(v(0.165, 0.155, 0.138), v(0.350, 0.332, 0.300), np.clip(mid * 0.8 + (grain - 0.5) * 0.5 + (name - 0.5) * 0.45 + 0.15, 0, 1))
    stain = smooth(0.60, 0.76, noise(flat, 1.1, 15) * inner)
    slab = mix(slab, v(0.055, 0.050, 0.044), stain * 0.6)
    slab = mix(slab, v(0.060, 0.050, 0.036), smooth(0.022, 0.004, joint) * 0.8)
    slab = mix(slab, sand, np.clip(0.15 + 0.8 * (wide - 0.4) + 0.5 * (mid - 0.5), 0, 0.7))
    curb = mix(v(0.200, 0.188, 0.168), v(0.400, 0.380, 0.345), np.clip(mid * 0.9 + (grain - 0.5) * 0.4 + 0.25 * np.clip(curv, 0, 1), 0, 1))
    curb = mix(curb, v(0.400, 0.255, 0.060), (np.floor(x / 2) % 2 == 0) * smooth(0.44, 0.56, mid) * 0.75)
    earth = mix(sand * 0.45, sand * 0.95, np.clip(mid * 0.7 + grain * 0.5 - 0.1, 0, 1))
    color = np.where((mat == SLAB)[:, None], slab, np.where((mat == CURB)[:, None], curb, earth))
    return color * (0.55 + 0.45 * ao)[:, None], np.full(n, 0.92, F), np.zeros(n, F)
