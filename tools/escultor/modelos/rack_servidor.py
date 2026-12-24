"""Armário de servidores: gavetas, luzinhas, cabos caindo, uma gaveta puxada para fora."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.46, -0.02, -0.52), (0.46, 2.22, 0.82)
GRID, TRIS, SIZE, TEXEL = 0.013, 2200, 1024, 0.012
FINE, EDGE, AO_STEPS = 0.0016, 0.008, (0.012, 0.04, 0.10, 0.22)
CASE, UNIT, WIRE, GREEN, AMBER, BLUE = range(6)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    b.add(box(P, (0, 1.09, 0), (0.40, 1.08, 0.46), 0.012), CASE)
    b.cut(box(P, (0, 1.10, 0.42), (0.345, 1.00, 0.12), 0.006), 0.003, CASE)
    unit = np.floor((y - 0.12) / 0.14)
    ly = (y - 0.12) - (unit + 0.5) * 0.14
    name = np.modf(np.abs(np.sin(unit * 12.9 + 3.3) * 4375.8))[0]
    there = (unit >= 0) & (unit < 14) & (name > 0.12)
    out = np.where(unit == 5, 0.30, 0.0)
    L = np.stack([x, ly, z - out], 1)
    b.add(np.where(there, box(L, (0, 0, 0.18), (0.335, 0.060, 0.205), 0.006), 1.0).astype(F) * 0.85, UNIT)
    if detail:
        slot = np.maximum(np.abs((x / 0.028) % 1 - 0.5) * 0.028 - 0.007, np.maximum(np.abs(ly) - 0.034, np.abs(x + 0.08) - 0.20))
        b.d = (b.d + 0.008 * smooth(0.002, -0.003, slot) * ((b.m == UNIT) & (name > 0.4))).astype(F)
        for i, kind in enumerate((GREEN, GREEN, AMBER, BLUE)):
            led = np.where(there, box(np.stack([x, ly - 0.022 + 0.044 * (name > 0.6), z - out], 1).astype(F), (0.19 + i * 0.034, 0, 0.386), (0.009, 0.007, 0.006), 0.002), 1.0)
            b.add(led.astype(F), kind)
    for i in range(6):
        s = noise(np.array([[i * 3.7, 0, 0]], F), 1.0, 2)[0]
        top, low = 1.95 - i * 0.24, 1.35 - i * 0.20
        b.add(capsule(P, (0.28 - 0.1 * s, top, 0.41), (0.33 - 0.5 * s, (top + low) / 2, 0.56 + 0.06 * s), 0.011), WIRE)
        b.add(capsule(P, (0.33 - 0.5 * s, (top + low) / 2, 0.56 + 0.06 * s), (0.22 - 0.5 * s, max(low, 0.05), 0.42), 0.011), WIRE, 0.01)
    return b.done()


def paint(P, N, mat, ao, curv):
    lit = lambda c: ('plastico', tuple(a * 0.9 for a in c), c, {'sujeira': 0.0})
    return pintar(P, N, mat, ao, curv, {CASE: ('tinta', (0.022, 0.024, 0.027), (0.062, 0.066, 0.070), {'ferrugem': 0.45}), UNIT: ('ferro', (0.060, 0.062, 0.066), (0.170, 0.172, 0.176), {'ferrugem': 0.35}),
        WIRE: ('plastico', (0.050, 0.012, 0.010), (0.160, 0.050, 0.030), {}), GREEN: lit((0.10, 0.95, 0.30)), AMBER: lit((0.98, 0.45, 0.05)), BLUE: lit((0.10, 0.55, 0.98))}, barro=0.12)
