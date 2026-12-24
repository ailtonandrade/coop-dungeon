"""Sedã velho abandonado: tinta queimada de sol, ferrugem subindo de baixo, para-brisa estourado,
uma roda a menos (apoiado num bloco) e um pneu murcho. Frente para +Z, chão em y = 0."""
import numpy as np
from formas import *

LO, HI = (-0.98, -0.02, -2.15), (0.98, 1.5, 2.15)
GRID, TRIS, SIZE, TEXEL = 0.016, 7500, 2048, 0.02
TOM = 0.55
FINE, EDGE, AO_STEPS = 0.0025, 0.012, (0.02, 0.06, 0.14, 0.32)
PAINT, STEEL, BLACK, GLASS, TIRE, SEAT, LAMP, TAIL, CABIN, BLOCK = range(10)
FRONT, REAR, HUB = 1.22, -1.20, 0.30


def _cabin(P, shrink):
    k = shrink
    return loft(P, [(0.84 - k * 6, 0, -0.38, 0.745 - k, 1.20 - k), (0.98, 0, -0.39, 0.725 - k, 1.06 - k), (1.16, 0, -0.41, 0.675 - k, 0.87 - k),
                    (1.33, 0, -0.43, 0.615 - k, 0.70 - k), (1.41 - k, 0, -0.43, 0.555 - k, 0.60 - k)], axis=1, r=0.09, cap=0.03)


def shape(P, detail):
    # Amassados largos entortam a lataria inteira.
    Q = P.copy()
    bend = (noise(P, 1.7, 3) - 0.5) * 0.035
    Q[:, 1] += bend
    hit = smooth(0.55, 0.0, np.linalg.norm(P - v(0.75, 0.62, 1.75), axis=1))
    Q[:, 0] += hit * 0.13
    Q[:, 2] += hit * 0.12
    M = mirror(Q)
    x, y, z = Q.T
    b = Build(P)
    body = loft(Q, [(-2.02, 0, 0.60, 0.70, 0.215, 0.07), (-1.92, 0, 0.605, 0.775, 0.275, 0.09), (-1.45, 0, 0.605, 0.80, 0.295, 0.10),
                    (-0.6, 0, 0.60, 0.815, 0.305, 0.10), (0.6, 0, 0.60, 0.815, 0.300, 0.10), (1.3, 0, 0.585, 0.795, 0.280, 0.10),
                    (1.80, 0, 0.565, 0.765, 0.245, 0.09), (1.95, 0, 0.555, 0.70, 0.20, 0.07)], r=0.09, cap=0.04)
    # Vinco lateral e queda do capô para as beiradas.
    body = body - 0.012 * smooth(0.035, 0.0, np.abs(y - 0.70)) * (np.abs(x) > 0.6)
    body = smin(body, _cabin(Q, 0.0), 0.035)
    if detail:
        seam = np.full(len(P), 1.0, F)
        side = np.abs(x) > 0.62
        for at in (0.60, -0.34, -1.10):
            lean = at + (0.10 * smooth(0.6, 0.35, y) if at == -1.10 else 0.0)
            seam = np.where(side & (y > 0.38) & (y < 0.97), np.minimum(seam, np.abs(z - lean)), seam)
        seam = np.where(side & (z < 0.60) & (z > -1.10), np.minimum(seam, np.abs(y - 0.385)), seam)
        hood = (y > 0.72) & (z > 0.80)
        seam = np.where(hood, np.minimum(seam, np.minimum(np.abs(np.abs(x) - 0.64), np.abs(z - 0.86))), seam)
        trunk = (y > 0.72) & (z < -1.60)
        seam = np.where(trunk, np.minimum(seam, np.minimum(np.abs(np.abs(x) - 0.62), np.abs(z + 1.63))), seam)
        body = body + 0.010 * smooth(0.007, 0.003, seam)
        body = body + (fbm(P, 9, 3, 21) - 0.5) * 0.010 + 0.004 * smooth(0.62, 0.75, fbm(P, 38, 4, 5))
    b.add(body.astype(F), PAINT)
    # Oco: cabine, janelas e caixas de roda.
    inside = smin(_cabin(Q, 0.045), box(Q, (0, 0.68, -0.38), (0.715, 0.26, 1.02), 0.06), 0.05)
    b.cut(inside, 0.01, CABIN)
    for pane in ([(0.965, 0.50), (0.965, -0.30), (1.295, -0.30), (1.295, 0.14)], [(0.965, -0.39), (0.965, -1.20), (1.06, -1.14), (1.295, -0.94), (1.295, -0.39)]):
        b.cut(prism(M, 'x', pane, 0.40, 1.2, 0.03), 0.006)
    b.cut(prism(Q, 'z', [(-0.645, 0.935), (0.645, 0.935), (0.545, 1.315), (-0.545, 1.315)], 0.02, 1.2, 0.04), 0.006)
    b.cut(prism(Q, 'z', [(-0.63, 0.965), (0.63, 0.965), (0.54, 1.30), (-0.54, 1.30)], -2.0, -0.90, 0.04), 0.006)
    for at in (FRONT, REAR):
        b.cut(tube(M, (0.50, HUB + 0.02, at), (1.2, HUB + 0.02, at), 0.365), 0.012, STEEL)
        b.add(np.maximum(ring(M, (0.795, HUB + 0.02, at), 'x', 0.375, 0.016), 0.30 - y).astype(F), PAINT, 0.012)
    # Vidro que sobrou: traseiro e uma janela, sujos.
    shell = np.abs(_cabin(Q, 0.030)) - 0.021
    b.add(np.maximum(shell, prism(Q, 'z', [(-0.68, 0.92), (0.68, 0.92), (0.58, 1.33), (-0.58, 1.33)], -2.0, -0.92)).astype(F), GLASS)
    b.add(np.maximum(prism(Q, 'x', [(0.94, -0.36), (0.94, -1.25), (1.32, -0.92), (1.32, -0.36)], -1.0, -0.4), shell).astype(F), GLASS)
    # Bancos, painel e volante.
    for sx in (-0.34, 0.34):
        b.add(box(Q, (sx, 0.56, -0.10), (0.24, 0.085, 0.25), 0.05), SEAT)
        b.add(box(rot(Q, (sx, 0.86, -0.38), 'x', -14), (0, 0, 0), (0.235, 0.32, 0.065), 0.05), SEAT, 0.03)
    b.add(box(Q, (0, 0.56, -0.95), (0.62, 0.10, 0.25), 0.05), SEAT)
    b.add(box(rot(Q, (0, 0.83, -1.20), 'x', -18), (0, 0, 0), (0.60, 0.25, 0.07), 0.05), SEAT, 0.03)
    b.add(box(Q, (0, 0.83, 0.56), (0.68, 0.10, 0.13), 0.05), BLACK)
    b.add(ring(rot(Q, (0.34, 0.90, 0.36), 'x', 62), (0, 0, 0), 'y', 0.175, 0.015), BLACK)
    b.add(capsule(Q, (0.34, 0.90, 0.36), (0.34, 0.82, 0.52), 0.022), BLACK)
    # Para-choques, grade, faróis, lanternas, retrovisor e maçanetas.
    b.add(loft(Q, [(-0.80, 0.50, 1.86, 0.058, 0.05), (-0.60, 0.50, 1.965, 0.062, 0.05), (0, 0.50, 1.995, 0.064, 0.05), (0.60, 0.50, 1.965, 0.062, 0.05), (0.80, 0.50, 1.86, 0.058, 0.05)], axis=0, r=0.03, cap=0.02), BLACK)
    tilt = rot(Q, (0, 0.50, -2.02), 'z', -5)
    b.add(loft(tilt, [(-0.80, 0, 0.12, 0.060, 0.05), (-0.60, 0, 0.0, 0.064, 0.05), (0.60, 0, 0.0, 0.064, 0.05), (0.80, 0, 0.12, 0.060, 0.05)], axis=0, r=0.03, cap=0.02), BLACK)
    b.cut(box(Q, (0, 0.665, 1.97), (0.68, 0.075, 0.055), 0.015), 0.004, BLACK)
    slat = np.abs(((y - 0.59) / 0.030) % 1 - 0.5) * 0.030 - 0.006
    b.add(np.maximum(slat, box(Q, (0, 0.665, 1.935), (0.36, 0.075, 0.018))).astype(F), BLACK)
    b.add(box(Q, (0.53, 0.665, 1.93), (0.135, 0.066, 0.045), 0.02), LAMP)
    b.add(box(Q, (-0.53, 0.665, 1.905), (0.135, 0.066, 0.02), 0.015), STEEL)
    b.add(box(M, (0.60, 0.69, -1.985), (0.135, 0.070, 0.045), 0.015), TAIL)
    b.add(box(Q, (0, 0.675, -2.02), (0.20, 0.055, 0.012), 0.004), STEEL)
    b.add(box(Q, (0.86, 1.00, 0.47), (0.075, 0.055, 0.035), 0.02), BLACK)
    b.add(capsule(Q, (0.70, 0.95, 0.46), (0.83, 0.985, 0.47), 0.016), BLACK)
    for at in (-0.20, -0.98):
        b.add(box(M, (0.822, 0.80, at), (0.014, 0.013, 0.062), 0.008), BLACK)
    # Rodas: três, uma murcha; na falta da quarta, cubo de freio e bloco.
    for sx, at, flat in ((1, REAR, 0.0), (-1, REAR, 0.045), (-1, FRONT, 0.0)):
        c = HUB - flat * 0.8
        W = P.copy()
        if flat:
            W[:, 0] -= sx * 0.03 * smooth(0.12, 0.0, P[:, 1])
        tire = tube(W, (sx * 0.625, c, at), (sx * 0.805, c, at), 0.302, r=0.045)
        if detail:
            angle = np.arctan2(P[:, 1] - c, P[:, 2] - at)
            radius = np.hypot(P[:, 1] - c, P[:, 2] - at)
            zig = np.abs(((angle * 34 / np.pi) + np.sign(P[:, 0] - sx * 0.715) * 0.25) % 1 - 0.5)
            grooves = np.minimum(np.abs(np.abs(P[:, 0] - sx * 0.715) - 0.030) - 0.005, 0.0)
            tire = tire + (radius > 0.285) * (0.008 * smooth(0.12, 0.05, zig) - grooves * 1.6)
        tire = np.maximum(tire, 0.002 - P[:, 1])
        b.add(tire.astype(F), TIRE)
        b.cut(tube(P, (sx * 0.755, c, at), (sx * 0.9, c, at), 0.188, 0.20), 0.008, STEEL)
        dish = tube(P, (sx * 0.70, c, at), (sx * 0.765, c, at), 0.19, 0.185, 0.01)
        turn = (np.arctan2(P[:, 1] - c, P[:, 2] - at) * 8 / (2 * np.pi)) % 1 - 0.5
        ray = np.hypot(P[:, 1] - c, P[:, 2] - at)
        hole = np.hypot(turn * 2 * np.pi / 8 * ray, ray - 0.135) - 0.024
        dish = np.maximum(dish, -np.maximum(hole, 0.735 - np.abs(P[:, 0])))
        b.add(dish.astype(F), STEEL)
        b.add(tube(P, (sx * 0.74, c, at), (sx * 0.80, c, at), 0.055, 0.045, 0.012), STEEL, 0.02)
    b.add(tube(P, (0.60, HUB + 0.03, FRONT), (0.70, HUB + 0.03, FRONT), 0.14, r=0.01), STEEL)
    b.add(tube(P, (0.68, HUB + 0.03, FRONT), (0.76, HUB + 0.03, FRONT), 0.045, r=0.01), STEEL)
    block = box(rot(P, (0.52, 0.10, 0.88), 'y', 9), (0, 0, 0), (0.10, 0.10, 0.20), 0.008)
    block = smin(block, box(rot(P, (0.53, 0.255, 0.88), 'y', -7), (0, 0, 0), (0.10, 0.06, 0.20), 0.008), 0.0)
    if detail:
        block = block + (fbm(P, 45, 3, 31) - 0.5) * 0.008
    b.add(block.astype(F), BLOCK)
    b.add(tube(Q, (-0.62, HUB + 0.02, REAR), (0.62, HUB + 0.02, REAR), 0.035), STEEL)
    b.add(tube(Q, (-0.42, 0.27, -1.9), (-0.42, 0.27, 0.6), 0.028), STEEL)
    return b.done()


def paint(P, N, mat, ao, curv):
    n = len(P)
    x, y, z = P.T
    color, rough, metal = np.zeros((n, 3), F), np.full(n, 0.7, F), np.zeros(n, F)

    def put(m, c, r, k=0.0):
        s = mat == m
        color[s], rough[s], metal[s] = np.broadcast_to(c, (n, 3))[s], np.broadcast_to(r, n)[s], np.broadcast_to(k, n)[s]
    big = fbm(P, 2.6, 5, 1)
    small = fbm(P, 21, 5, 2)
    dust = np.clip(N[:, 1], 0, 1) * smooth(0.30, 0.70, big + 0.12)
    sand = v(0.40, 0.31, 0.21)
    sun_up = smooth(0.4, 0.8, N[:, 1])
    # Ferrugem: nasce embaixo, nos cantos e nas quinas, e escorre.
    drip = noise(P, (26, 1.6, 26), 9)
    seed = 0.62 * smooth(0.62, 0.30, y) + 0.45 * (1 - ao) + 0.35 * np.clip(curv, 0, 1) + 0.28 * smooth(0.62, 0.8, drip)
    rust = smooth(0.66, 0.84, seed * 0.80 + small * 0.34 + big * 0.42)
    rust = np.maximum(rust, smooth(0.60, 0.64, big + (small - 0.5) * 0.22) * smooth(0.4, 0.8, N[:, 1]))
    deep = mix(v(0.105, 0.038, 0.018), v(0.36, 0.155, 0.055), fbm(P, 55, 4, 11))
    halo = np.maximum(smooth(0.46, 0.68, seed * 0.80 + small * 0.34 + big * 0.42), 0.8 * smooth(0.54, 0.62, big) * sun_up) * (1 - rust)
    sun = smooth(0.2, 1.0, N[:, 1])
    coat = mix(v(0.125, 0.205, 0.215), v(0.33, 0.39, 0.375), np.clip(sun * 0.75 + (small - 0.5) * 0.7 + 0.15, 0, 1))
    primer = smooth(0.66, 0.70, fbm(P, 7, 5, 14) + 0.12 * np.clip(curv, 0, 1))
    coat = mix(coat, v(0.40, 0.37, 0.33), primer * 0.8)
    coat = mix(coat, v(0.30, 0.17, 0.09), halo * 0.55)
    coat = mix(coat, deep, rust)
    coat = mix(coat, sand, dust * 0.55)
    mud = smooth(0.52, 0.28, y + (small - 0.5) * 0.25)
    coat = mix(coat, v(0.19, 0.14, 0.095), mud * 0.75)
    put(PAINT, mix(coat, coat * 0.35, (1 - ao) * 0.6), np.clip(0.42 + 0.35 * sun + 0.4 * rust + 0.3 * dust + 0.3 * mud, 0, 0.97), 0.0)
    put(STEEL, mix(mix(v(0.20, 0.19, 0.18), deep, smooth(0.38, 0.58, small + 0.1)), sand * 0.6, dust * 0.5), 0.8, 0.35 * smooth(0.6, 0.4, small))
    plastic = mix(v(0.045, 0.044, 0.043), v(0.155, 0.15, 0.14), np.clip(sun * 0.8 + small * 0.4 - 0.1, 0, 1))
    put(BLACK, mix(plastic, sand, dust * 0.6), 0.8)
    put(GLASS, mix(v(0.035, 0.045, 0.045), sand * 0.75, np.clip(0.25 + 0.7 * smooth(0.35, 0.7, big * 0.6 + small * 0.4), 0, 0.85)), 0.28 + 0.5 * big, 0.0)
    put(TIRE, mix(mix(v(0.032, 0.031, 0.030), v(0.085, 0.08, 0.074), small), sand * 0.6, np.clip(0.55 * smooth(0.5, 0.0, y) * big * 1.6, 0, 0.7)), 0.93)
    foam = smooth(0.60, 0.64, fbm(P, 9, 4, 17))
    seat = mix(mix(v(0.105, 0.085, 0.070), v(0.19, 0.155, 0.12), noise(P, 160, 4)), v(0.48, 0.38, 0.20), foam * 0.8)
    put(SEAT, mix(seat, sand * 0.8, dust * 0.5), 0.92)
    put(LAMP, mix(v(0.55, 0.55, 0.50), sand * 0.7, 0.35 + 0.3 * small), 0.25)
    put(TAIL, mix(v(0.33, 0.030, 0.022), sand * 0.5, 0.25 + 0.3 * small), 0.35)
    put(CABIN, mix(mix(v(0.075, 0.068, 0.060), v(0.16, 0.14, 0.115), small), sand * 0.7, dust * 0.6), 0.9)
    put(BLOCK, mix(v(0.25, 0.24, 0.225), v(0.44, 0.42, 0.39), small) * (0.55 + 0.45 * ao)[:, None], 0.95)
    return color, rough, metal
