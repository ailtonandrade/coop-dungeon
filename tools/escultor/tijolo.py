"""Muro de tijolo à vista com reboco caindo: serve para parede, coluna e canto.
O desenho repete a cada 2 m de largura e 3 m de altura: módulo encosta em módulo sem costura."""
import numpy as np
from formas import *
from materiais import pintar

BRICK, MORTAR, PLASTER, TRIM = range(4)
LONG, TALL, JOINT = 2.0 / 9, 3.0 / 38, 0.0055


def fiada(u, y):
    """(distância até a junta, número 0..1 do tijolo). u = metros ao longo da parede."""
    row = np.floor(y / TALL)
    q = u / LONG + 0.5 * (row % 2)
    col = np.floor(q)
    du = np.minimum(q - col, 1 - (q - col)) * LONG
    dy = np.minimum(y / TALL - row, 1 - (y / TALL - row)) * TALL
    name = np.modf(np.abs(np.sin((col % 9) * 12.9898 + (row % 38) * 78.233) * 43758.547))[0]
    return np.minimum(du, dy), name


def _u(P, N_axis_x):
    return np.where(N_axis_x, P[:, 2] + 0.111, P[:, 0])


def parede(P, detail, half, reboco=0.0, seed=0, topo=0.0, base=0.0):
    """Bloco de tijolo de meia largura `half` (x, z), de y=0 a 3. reboco 0..1 = quanto ainda está rebocado.
    topo/base = altura da moldura de cimento em cima/embaixo."""
    b = Build(P)
    x, y, z = P.T
    hx, hz = half
    wall = plain = box(P, (0, 1.5, 0), (hx, 1.5, hz))
    side = np.abs(x) - hx > np.abs(z) - hz
    d, name = fiada(_u(P, side), y)
    lines = np.zeros(len(P), bool)
    if detail:
        joint = smooth(JOINT + 0.004, JOINT - 0.001, d)
        chip = smooth(0.62, 0.78, noise(P, 34, 5)) * smooth(0.03, 0.0, d)
        gone = (name > 0.965) & (y > 0.2) & (y < 2.8)
        wall = wall + 0.008 * joint + 0.010 * chip + 0.004 * name + 0.045 * gone * smooth(JOINT, JOINT + 0.004, d) + (fbm(P, 40, 3, 3) - 0.5) * 0.005
        lines = joint > 0.5
    b.add(wall.astype(F), BRICK)
    b.m = np.where(lines, MORTAR, b.m).astype(np.int8)
    if reboco > 0:
        stay = fbm(P + v(seed * 3.7, 0, 0), (1.5, 1.2, 1.5), 4, 6 + seed) + 0.10 * noise(P, 9, 2) - (1 - reboco) * 0.52 - 0.25 + 0.06 * smooth(0.6, 1.6, y)
        # Liso por cima do tijolo, com barriga, trinca e a beirada quebrada.
        coat = plain - 0.014 + 0.034 * smooth(0.012, -0.012, stay)
        if detail:
            crack = np.abs(noise(P, 2.2, 15) + 0.35 * noise(P, 8, 16) - 0.68)
            coat = coat + (fbm(P, 5, 5, 11) - 0.5) * 0.012 + 0.005 * smooth(0.010, 0.003, crack)
        b.add(np.where(stay > -0.02, coat, plain + 0.02).astype(F), PLASTER)
    for size, lo in ((topo, 3.0 - topo), (base, 0.0)):
        if size > 0:
            mid = lo + size / 2
            cap = box(P, (0, mid, 0), (hx + 0.045, size / 2, hz + 0.045), 0.012)
            cap = np.minimum(cap, box(P, (0, lo + (0.03 if lo > 1 else size - 0.03), 0), (hx + 0.022, 0.055, hz + 0.022), 0.01))
            if detail:
                cap = cap + (fbm(P, 22, 4, 8) - 0.5) * 0.008 + 0.02 * smooth(0.66, 0.8, noise(P, 7, 9)) * smooth(0.05, 0.0, np.abs(np.abs(y - mid) - size / 2))
            b.add(cap.astype(F), TRIM)
    return b.done()


def pintura(P, N, mat, ao, curv):
    side = np.abs(N[:, 0]) > np.abs(N[:, 2])
    color, rough, metal = pintar(P, N, mat, ao, curv, {
        BRICK: ('concreto', (0.115, 0.042, 0.026), (0.270, 0.118, 0.074), {}),
        MORTAR: ('concreto', (0.110, 0.100, 0.088), (0.230, 0.212, 0.186), {}),
        PLASTER: ('concreto', (0.165, 0.180, 0.155), (0.345, 0.355, 0.310), {}),
        TRIM: ('concreto', (0.160, 0.152, 0.138), (0.360, 0.345, 0.312), {})}, poeira=0.3, barro=0.35)
    _, name = fiada(_u(P, side), P[:, 1])
    tone = (0.62 + 0.75 * name)[:, None]
    brick = mat == BRICK
    color[brick] = (color * tone)[brick]
    # Escorrido de água velha descendo do alto.
    drip = smooth(0.55, 0.80, noise(P, (9, 0.5, 9), 12)) * smooth(0.6, 3.0, P[:, 1])
    return mix(color, color * 0.45, drip * 0.55), rough, metal
