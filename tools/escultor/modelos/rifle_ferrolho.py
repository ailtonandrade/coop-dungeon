"""Rifle de caça de ferrolho, madeira gasta e aço oxidado, com luneta e fita de pano no guarda-mão.
Cano para +Z, cima +Y, origem no alto do cabo (o mesmo encaixe das outras armas)."""
import numpy as np
from formas import *

LO, HI = (-0.075, -0.15, -0.43), (0.06, 0.115, 0.70)
GRID, TRIS, SIZE, TEXEL = 0.0022, 3200, 1024, 0.002
TOM = 0.6
FINE, EDGE, AO_STEPS = 0.0004, 0.0025, (0.004, 0.01, 0.022, 0.045)
WOOD, STEEL, BLACK, GLASS, CLOTH, RUBBER = range(6)


def shape(P, detail):
    b = Build(P)
    x, y, z = P.T
    # Coronha, punho e guarda-mão numa peça só.
    stock = loft(P, [(-0.385, 0, -0.060, 0.0195, 0.064), (-0.30, 0, -0.050, 0.0205, 0.054), (-0.19, 0, -0.030, 0.0205, 0.041),
                     (-0.10, 0, -0.018, 0.018, 0.024), (-0.03, 0, -0.008, 0.019, 0.021), (0.05, 0, -0.004, 0.0225, 0.0225),
                     (0.17, 0, -0.002, 0.0215, 0.0215), (0.30, 0, 0.004, 0.019, 0.0175), (0.445, 0, 0.010, 0.0155, 0.0135)], r=0.0165, cap=0.006)
    grip = capsule(P, (0, -0.012, -0.03), (0, -0.088, -0.062), 0.0175, 0.0165)
    stock = smin(stock, grip, 0.022)
    if detail:
        checker = np.minimum(np.abs(((y + z) * 420) % 1 - 0.5), np.abs(((y - z) * 420) % 1 - 0.5))
        zone = smooth(0.035, 0.028, np.abs(z + 0.048)) * smooth(-0.022, -0.03, y) * smooth(0.006, 0.010, np.abs(x))
        stock = stock + (0.0009 * smooth(0.2, 0.0, checker) * zone).astype(F)
        stock = stock - (fbm(P, (260, 260, 22), 3, 5) - 0.5) * 0.0011
        dent = smooth(0.72, 0.8, noise(P, 55, 9)) * 0.0011
        stock = stock + dent
    b.add(stock, WOOD)
    b.add(loft(P, [(-0.402, 0, -0.061, 0.0195, 0.064), (-0.386, 0, -0.060, 0.0195, 0.064)], r=0.0165, cap=0.004), RUBBER)
    # Caixa da culatra, cano e ferrolho.
    b.add(tube(P, (0, 0.028, -0.045), (0, 0.028, 0.175), 0.0165, r=0.002), STEEL)
    b.add(box(P, (0, 0.020, 0.065), (0.0165, 0.012, 0.11), 0.003), STEEL)
    b.cut(box(P, (-0.017, 0.036, 0.075), (0.010, 0.010, 0.040), 0.003), 0.001)
    b.add(tube(P, (0, 0.028, 0.02), (0, 0.028, 0.13), 0.0105, r=0.001), STEEL)
    b.add(tube(P, (0, 0.029, 0.17), (0, 0.029, 0.26), 0.0150, 0.0112, 0.002), STEEL, 0.003)
    b.add(tube(P, (0, 0.029, 0.25), (0, 0.029, 0.665), 0.0112, 0.0085, 0.0012), STEEL)
    b.add(tube(P, (0, 0.029, 0.640), (0, 0.029, 0.668), 0.0108, r=0.0015), STEEL)
    b.cut(tube(P, (0, 0.029, 0.650), (0, 0.029, 0.68), 0.0048), 0.0006, BLACK)
    b.add(tube(P, (0, 0.028, -0.075), (0, 0.028, -0.04), 0.0125, r=0.004), STEEL)
    b.add(capsule(P, (-0.012, 0.027, -0.022), (-0.047, 0.004, -0.034), 0.0046, 0.0038), STEEL, 0.004)
    b.add(sphere(P, (-0.052, -0.001, -0.036), 0.0098), STEEL, 0.003)
    # Massa de mira, guarda-mato, gatilho e carregador.
    b.add(box(P, (0, 0.043, 0.630), (0.0026, 0.0085, 0.008), 0.001), STEEL, 0.002)
    guard = np.abs(np.hypot((z - 0.012) * 0.72, y + 0.028) - 0.0265) - 0.0028
    guard = smax(np.maximum(guard, np.abs(x) - 0.0065), y + 0.020, 0.001)
    b.add(guard.astype(F), STEEL)
    b.add(capsule(P, (0, -0.022, 0.012), (0, -0.044, 0.004), 0.0036, 0.0030), STEEL)
    b.add(box(rot(P, (0, -0.032, 0.085), 'x', -4), (0, 0, 0), (0.0115, 0.026, 0.036), 0.003), STEEL)
    # Luneta com torres e anéis.
    y0 = 0.071
    b.add(tube(P, (0, y0, -0.075), (0, y0, 0.225), 0.0127, r=0.001), BLACK)
    b.add(tube(P, (0, y0, -0.125), (0, y0, -0.075), 0.0190, 0.0175, 0.003), BLACK, 0.010)
    b.add(tube(P, (0, y0, 0.185), (0, y0, 0.275), 0.0165, 0.0235, 0.002), BLACK, 0.012)
    b.cut(tube(P, (0, y0, 0.262), (0, y0, 0.285), 0.0208), 0.0008, GLASS)
    b.cut(tube(P, (0, y0, -0.135), (0, y0, -0.116), 0.0155), 0.0008, GLASS)
    b.add(tube(P, (0, y0, 0.065), (0, y0 + 0.025, 0.065), 0.0092, r=0.0015), BLACK, 0.002)
    b.add(tube(P, (0, y0, 0.065), (-0.025, y0, 0.065), 0.0092, r=0.0015), BLACK, 0.002)
    for at in (-0.022, 0.142):
        b.add(tube(P, (0, y0, at - 0.009), (0, y0, at + 0.009), 0.0165, r=0.0015), STEEL)
        b.add(box(P, (0, 0.051, at), (0.0085, 0.010, 0.009), 0.0015), STEEL)
        if detail:
            for side in (-1, 1):
                b.add(tube(P, (side * 0.012, y0, at), (side * 0.0195, y0, at), 0.0035, r=0.0008), STEEL)
    # Fita de pano enrolada no guarda-mão (gambiarra de sobrevivente).
    wrap = loft(P, [(0.268, 0, 0.006, 0.0215, 0.0205), (0.32, 0, 0.007, 0.0212, 0.0200), (0.372, 0, 0.008, 0.0195, 0.0185)], r=0.017, cap=0.003)
    if detail:
        turn = (z * 95 + np.arctan2(y, x) / (2 * np.pi) + 0.25 * noise(P, 40, 2)) % 1
        wrap = wrap - 0.0014 * smooth(0, 0.85, turn) * smooth(1, 0.9, turn) - (noise(P, 900, 4) - 0.5) * 0.0006
        for ringed in (0.032, 0.098):
            b.add(ring(P, (0, 0.028, ringed), 'z', 0.0166, 0.0006), STEEL)
        knurl = np.abs((np.arctan2(y - y0, x) * 36 / (2 * np.pi)) % 1 - 0.5)
        band = smooth(0.012, 0.010, np.abs(z + 0.098))
        b.d = (b.d - 0.0007 * smooth(0.1, 0.3, knurl) * band * (b.m == BLACK)).astype(F)
        b.d = (b.d + 0.0006 * smooth(0.0006, 0.0, np.abs(np.abs(z + 0.060) - 0.004)) * (b.m == STEEL)).astype(F)
    b.add(wrap.astype(F), CLOTH)
    return b.done()


def paint(P, N, mat, ao, curv):
    n = len(P)
    color, rough, metal = np.zeros((n, 3), F), np.full(n, 0.6, F), np.zeros(n, F)
    grime = np.clip(1 - ao, 0, 1) * 0.75 + (fbm(P, 45, 4, 1) - 0.5) * 0.5
    wear = smooth(0.15, 0.7, curv + (fbm(P, 90, 4, 2) - 0.5) * 0.9)
    scratch = smooth(0.80, 0.9, noise(P, (500, 60, 35), 6)) * smooth(0.5, 0.75, noise(P, 28, 8))

    def put(m, c, r, k):
        s = mat == m
        color[s], rough[s], metal[s] = c[s], np.broadcast_to(r, n)[s], np.broadcast_to(k, n)[s]
    flow = P.copy()
    flow[:, 0] += (noise(P, 11, 3) - 0.5) * 0.03
    flow[:, 1] += (noise(P, 9, 4) - 0.5) * 0.035
    rings = 0.5 + 0.5 * np.sin((flow[:, 1] * 1.0 + flow[:, 0] * 0.6) * 900)
    fiber = fbm(P, (420, 420, 16), 4, 7)
    wood = mix(v(0.115, 0.050, 0.022), v(0.30, 0.150, 0.066), np.clip(rings * 0.45 + fiber * 0.75 - 0.1, 0, 1))
    wood = mix(wood, v(0.42, 0.29, 0.17), wear * 0.75)
    wood = mix(wood, v(0.035, 0.022, 0.015), np.clip(grime * 0.9, 0, 0.75))
    put(WOOD, wood, 0.48 + 0.3 * wear + 0.15 * fiber, 0.0)
    rust = smooth(0.56, 0.72, fbm(P, 60, 5, 11) + (1 - ao) * 0.22)
    steel = mix(v(0.050, 0.053, 0.060), v(0.46, 0.45, 0.43), np.clip(wear * 0.85 + scratch * 0.5, 0, 1))
    steel = mix(steel, mix(v(0.17, 0.065, 0.025), v(0.33, 0.15, 0.06), noise(P, 300, 12)), rust * 0.9)
    put(STEEL, steel, np.clip(0.36 + 0.45 * rust + 0.15 * fbm(P, 120, 3, 13), 0, 1), 0.95 - 0.9 * rust)
    black = mix(v(0.022, 0.023, 0.025), v(0.30, 0.30, 0.30), np.clip(wear * 0.8 + scratch * 0.35, 0, 1))
    put(BLACK, mix(black, v(0.12, 0.10, 0.075), np.clip(grime, 0, 0.5)), 0.55, wear * 0.8)
    put(GLASS, np.broadcast_to(v(0.020, 0.035, 0.055), (n, 3)), 0.06, 0.6)
    cloth = mix(v(0.25, 0.225, 0.165), v(0.36, 0.33, 0.25), noise(P, 800, 14))
    cloth = mix(cloth, v(0.075, 0.058, 0.040), np.clip(grime * 1.1 + 0.15 * noise(P, 25, 15), 0, 0.85))
    put(CLOTH, cloth, 0.95, 0.0)
    put(RUBBER, mix(v(0.028, 0.026, 0.024), v(0.10, 0.09, 0.08), np.clip(wear * 0.6 + grime * 0.3, 0, 1)), 0.88, 0.0)
    return color, rough, metal
