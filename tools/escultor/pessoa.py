"""Catador da cidade baixa: jaqueta de lona surrada com capuz caído, camiseta, cachecol de trapo,
calça cargo remendada, cinto com bolsa, luva sem dedo e coturno. Braços abertos (pose de ligação do
esqueleto), frente +Z. O corpo e a cabeça são dois modelos (a cabeça tem textura só dela)."""
import numpy as np
from formas import *
from ossos import FINGERS, THUMB, SHOULDER, ELBOW, WRIST

JACKET, SHIRT, PANTS, LEATHER, SOLE, SKIN, GLOVE, SCARF, METAL, WRAP, HAIR, EYE, LIP = range(13)


def _folds(P, scale, seed):
    """Dobras de pano: cristas moles."""
    n = noise(P + (noise(P, 6, seed + 1)[:, None] - 0.5) * 0.10, scale, seed)
    return 1 - np.abs(2 * n - 1)


def pernas(b, P, detail):
    """Calça e coturno. Devolve a forma da cintura (para o cinto)."""
    M = mirror(P)
    x, y, z = M.T
    side = P[:, 0]
    # Calça.
    knee = smooth(0.13, 0.0, np.abs(y - 0.53))
    hem = smooth(0.34, 0.20, y)
    waist = loft(P, [(0.80, 0, 0.030, 0.150, 0.108), (0.90, 0, 0.028, 0.168, 0.118), (0.98, 0, 0.036, 0.158, 0.108), (1.04, 0, 0.040, 0.146, 0.100)], axis=1, r=0.092, cap=0.01)
    thigh = capsule(M, (0.090, 0.88, 0.036), (0.1206, 0.55, 0.080), 0.094, 0.068)
    shin = smin(capsule(M, (0.1206, 0.55, 0.076), (0.1206, 0.235, 0.050), 0.067, 0.062), ellipsoid(M, (0.122, 0.40, 0.040), (0.060, 0.11, 0.062)), 0.03)
    pants = smin(smin(waist, thigh, 0.035), shin, 0.03)
    pants = np.maximum(pants, 0.205 - y)
    pants = pants - 0.011 * _folds(P, (9, 24, 9), 3) * (0.35 + 0.65 * np.maximum(knee, hem)) - 0.004 * _folds(P, (13, 6, 13), 8)
    if detail:
        pants = pants + 0.0028 * smooth(0.0035, 0.001, np.abs(z - 0.045 - 0.03 * (0.96 - y))) * (x > 0.10)
        pants = pants - (noise(P, 420, 1) - 0.5) * 0.0009
        patch = np.maximum(np.abs(x - 0.118) - 0.050, np.abs(y - 0.555) - 0.065)
        patch = np.where((side < 0) & (z > 0.08), patch, 1.0)
        pants = pants - 0.0032 * smooth(0.0, -0.003, patch) + 0.0007 * smooth(0.002, 0.0, np.abs(patch + 0.007)) * (np.abs(((x + y) * 70) % 1 - 0.5) < 0.3)
    b.add(pants.astype(F), PANTS)
    pocket = box(rot(M, (0.196, 0.685, 0.058), 'z', 4), (0, 0, 0), (0.022, 0.080, 0.062), 0.014)
    flap = box(rot(M, (0.200, 0.752, 0.058), 'z', 4), (0, 0, 0), (0.023, 0.022, 0.066), 0.010)
    b.add(smin(pocket, flap, 0.003).astype(F), PANTS, 0.010)
    # Coturno.
    boot = loft(M, [(-0.042, 0.1206, 0.060, 0.026, 0.044), (-0.015, 0.1206, 0.066, 0.038, 0.056), (0.050, 0.1215, 0.066, 0.043, 0.054), (0.110, 0.125, 0.052, 0.047, 0.042),
                    (0.170, 0.128, 0.042, 0.050, 0.034), (0.215, 0.127, 0.038, 0.042, 0.029), (0.238, 0.125, 0.034, 0.024, 0.019)], r=0.030, cap=0.014)
    shaft = loft(M, [(0.06, 0.1206, 0.030, 0.043, 0.058), (0.13, 0.1206, 0.030, 0.044, 0.054), (0.20, 0.1206, 0.044, 0.053, 0.060), (0.262, 0.1206, 0.046, 0.060, 0.066)], axis=1, r=0.042, cap=0.008)
    boot = smin(boot, shaft, 0.030)
    boot = smax(boot, -capsule(M, (0.1206, 0.25, 0.046), (0.1206, 0.35, 0.046), 0.050, 0.056), 0.004)
    if detail:
        lace = np.minimum(np.abs(y - 0.105 - np.round((y - 0.105) / 0.021) * 0.021), 1) - 0.0032
        lace = np.where((y > 0.085) & (y < 0.245) & (z > 0.066) & (np.abs(x - 0.1215) < 0.030), lace, 1.0)
        boot = boot - 0.0045 * smooth(0.0015, -0.0015, lace)
        boot = boot + 0.0022 * smooth(0.003, 0.001, np.abs(z - 0.140 + 0.35 * np.abs(x - 0.127))) * (y > 0.03)
        boot = boot - (_folds(P, (28, 46, 28), 5) - 0.5) * 0.003 * smooth(0.06, 0.11, y)
    b.add(boot.astype(F), LEATHER)
    sole = loft(M, [(-0.050, 0.1206, 0.013, 0.030, 0.017), (-0.015, 0.1206, 0.013, 0.044, 0.017), (0.050, 0.122, 0.014, 0.045, 0.016), (0.170, 0.128, 0.014, 0.055, 0.016), (0.225, 0.127, 0.016, 0.043, 0.015), (0.248, 0.125, 0.018, 0.026, 0.012)], r=0.012, cap=0.010)
    if detail:
        sole = sole + 0.004 * (np.abs((z * 55) % 1 - 0.5) < 0.16) * (y < 0.016)
    b.add(sole.astype(F), SOLE)
    return waist


def maos(b, P, detail):
    """Antebraço, atadura no braço direito, luva sem dedo e dedos."""
    M = mirror(P)
    x, y, z = M.T
    side = P[:, 0]
    # Antebraço, atadura e mão.
    fore = capsule(M, (0.36, 1.4321, 0.058), (0.57, 1.4321, 0.0855), 0.044, 0.0275)
    fore = smin(fore, ellipsoid(M, (0.415, 1.430, 0.064), (0.075, 0.042, 0.045)), 0.02)
    b.add(fore.astype(F), SKIN)
    band = np.maximum(fore - 0.0045, np.abs(x - 0.500) - 0.045)
    if detail:
        band = band - 0.0022 * np.abs(((x * 75 + np.arctan2(y - 1.432, z - 0.075) * 0.16) % 1) - 0.5) * 2
    b.add(np.where(side < 0, band, 1.0).astype(F), WRAP)
    palm = loft(M, [(0.560, 1.4330, 0.0860, 0.0185, 0.027), (0.600, 1.4335, 0.0875, 0.0175, 0.036), (0.655, 1.4350, 0.0850, 0.0165, 0.045), (0.708, 1.4375, 0.0790, 0.0140, 0.045), (0.724, 1.4385, 0.0790, 0.0110, 0.040)], axis=0, r=0.0140, cap=0.010)
    palm = smin(palm, capsule(M, (0.592, 1.4260, 0.098), THUMB[1], 0.0185, 0.0140), 0.014)
    glove = palm - 0.0025
    fingers = np.full(len(P), 9.0, F)
    sheath = fingers.copy()
    for name, pts in FINGERS.items():
        thick = {'Index': 0.0098, 'Middle': 0.0102, 'Ring': 0.0096, 'Pinky': 0.0084}[name]
        root = (pts[0][0] - 0.03, pts[0][1] - 0.001, pts[0][2])
        one = np.minimum(capsule(M, root, pts[1], thick * 1.10, thick), np.minimum(capsule(M, pts[1], pts[2], thick, thick * 0.94), capsule(M, pts[2], (pts[3][0] - 0.006, pts[3][1], pts[3][2]), thick * 0.94, thick * 0.80)))
        fingers = np.minimum(fingers, one)
        sheath = np.minimum(sheath, np.maximum(capsule(M, root, pts[1], thick * 1.10, thick) - 0.0026, x - pts[1][0] + 0.012))
    thumb = np.minimum(capsule(M, THUMB[1], THUMB[2], 0.0130, 0.0115), capsule(M, THUMB[2], (0.689, 1.4012, 0.1768), 0.0112, 0.0092))
    fingers = smin(fingers, thumb, 0.002)
    if detail:
        for pts in list(FINGERS.values()):
            nail = np.linalg.norm((M - np.array([pts[3][0] - 0.007, pts[3][1] + 0.0078, pts[3][2]], F)) / v(1.0, 0.9, 0.85), axis=1) - 0.0052
            fingers = fingers + 0.0010 * smooth(0.0012, 0.0002, np.abs(nail))
        for pts in FINGERS.values():
            for joint in pts[1:3]:
                near = np.linalg.norm(M - np.asarray(joint, F), axis=1)
                fingers = fingers + 0.0007 * smooth(0.0014, 0.0004, np.abs(x - joint[0])) * (near < 0.014)
    b.add(fingers.astype(F), SKIN)
    b.add(smin(glove, sheath, 0.004).astype(F), GLOVE)
    b.add((np.maximum(np.abs(fore - 0.004) - 0.0045, np.abs(x - 0.567) - 0.013)).astype(F), GLOVE, 0.004)


def corpo(P, detail):
    M = mirror(P)
    x, y, z = M.T
    side = P[:, 0]
    b = Build(P)
    waist = pernas(b, P, detail)
    # Tronco: camiseta por baixo, jaqueta aberta por cima.
    torso = loft(P, [(0.96, 0, 0.038, 0.144, 0.098), (1.06, 0, 0.042, 0.138, 0.096), (1.18, 0, 0.044, 0.150, 0.104), (1.30, 0, 0.046, 0.168, 0.116),
                     (1.39, 0, 0.042, 0.168, 0.108), (1.46, 0, 0.034, 0.120, 0.082), (1.515, 0, 0.030, 0.070, 0.066)], axis=1, r=0.090, cap=0.01)
    torso = smin(torso, capsule(M, (0.035, 1.500, 0.024), (0.150, 1.446, 0.050), 0.044, 0.050), 0.035)
    chest = ellipsoid(M, (0.070, 1.335, 0.110), (0.080, 0.062, 0.046))
    torso = smin(torso, chest, 0.03)
    shirt = torso - 0.004 * _folds(P, (13, 11, 13), 12) * smooth(1.35, 1.10, y)
    b.add(shirt.astype(F), SHIRT)
    sleeve = capsule(M, (0.140, 1.426, 0.056), (0.335, 1.4321, 0.0555), 0.071, 0.057)
    sleeve = smin(sleeve, tube(M, (0.320, 1.4321, 0.0555), (0.405, 1.4321, 0.064), 0.057, 0.055, 0.01), 0.02)
    flare = smooth(1.02, 0.86, y)
    jacket = torso - 0.021 - 0.014 * flare
    skirt = loft(P, [(0.845, 0, 0.034, 0.192, 0.142), (0.92, 0, 0.034, 0.188, 0.136), (1.02, 0, 0.040, 0.170, 0.122), (1.10, 0, 0.042, 0.162, 0.118)], axis=1, r=0.105, cap=0.004)
    jacket = smin(np.maximum(jacket, 0.96 - y), skirt, 0.02)
    jacket = smin(jacket, sleeve, 0.040)
    bend = smooth(0.10, 0.0, np.abs(x - 0.335)) * smooth(1.33, 1.38, y)
    jacket = jacket - 0.012 * _folds(P, (24, 9, 9), 17) * bend - 0.007 * _folds(P, (9, 17, 9), 19) * (1 - bend)
    if detail:
        jacket = jacket - (noise(P, 460, 6) - 0.5) * 0.0010 - (_folds(P, (38, 38, 38), 23) - 0.5) * 0.0022
        seam = np.minimum(np.abs(x - 0.168 + 0.02 * np.sin(y * 9)), 1.0) * 1.0
        jacket = jacket + 0.0028 * smooth(0.0035, 0.001, np.where(y > 1.36, seam, 1.0))
        yoke = np.abs(y - 1.395 + 0.25 * np.abs(z - 0.04))
        jacket = jacket + 0.0025 * smooth(0.0035, 0.001, np.where((x < 0.165), yoke, 1.0))
    # Abertura da frente e oco por dentro (deixa ver a camiseta).
    hollow = np.maximum(jacket + 0.015, 0.0 * y - 1.0)
    front = np.maximum(np.abs(P[:, 0] + 0.012 * np.sin(y * 7)) - (0.020 + 0.085 * smooth(1.14, 1.47, y) + 0.055 * smooth(1.02, 0.85, y)), 0.045 - z)
    jacket = smax(jacket, -np.maximum(front, -0.2), 0.006)
    jacket = np.where(y < 0.96, np.maximum(jacket, -hollow), jacket)
    b.add(jacket.astype(F), JACKET)
    # Aba da frente, bolsos do peito, barra da manga dobrada.
    b.add(box(rot(M, (0.108, 1.275, 0.166), 'y', 22), (0, 0, 0), (0.042, 0.050, 0.014), 0.010).astype(F), JACKET, 0.008)
    b.add(box(rot(M, (0.108, 1.318, 0.170), 'y', 22), (0, 0, 0), (0.045, 0.015, 0.014), 0.007).astype(F), JACKET, 0.002)
    cuff = np.maximum(np.abs(capsule(M, (0.30, 1.4321, 0.0545), (0.50, 1.4321, 0.078), 0.056, 0.052) - 0.004) - 0.010, np.abs(x - 0.404) - 0.026)
    b.add((cuff - 0.004 * _folds(P, (12, 30, 30), 29)).astype(F), JACKET, 0.008)
    # Capuz caído nas costas e cachecol de trapo.
    hood = ellipsoid(P, (0, 1.452, -0.070), (0.122, 0.072, 0.056))
    hood = smin(hood, capsule(M, (0.055, 1.500, -0.045), (0.098, 1.475, 0.050), 0.034, 0.024), 0.03)
    hood = smax(hood, -ellipsoid(P, (0, 1.520, -0.052), (0.080, 0.042, 0.036)), 0.014)
    b.add((hood - 0.009 * _folds(P, (12, 20, 12), 31)).astype(F), JACKET, 0.012)
    neck = np.hypot(P[:, 0] / 1.05, (z - 0.036) / 1.0)
    scarf = np.hypot(neck - 0.078, (y - 1.505 - 0.10 * (0.04 - z) * 0.6) * 0.72) - 0.027
    twist = np.arctan2(z - 0.036, P[:, 0]) * 3 + y * 60
    scarf = scarf - 0.007 * np.sin(twist) - 0.007 * _folds(P, (16, 30, 16), 37)
    tail = box(rot(P, (0.050, 1.385, 0.170), 'z', 9), (0, 0, 0), (0.036, 0.105, 0.010), 0.008) - 0.006 * _folds(P, (34, 5, 10), 41)
    b.add(smin(scarf, tail, 0.03).astype(F), SCARF)
    # Cinto, fivela, bolsa e alça atravessada.
    belt = np.maximum(np.abs(waist - 0.006) - 0.006, np.abs(y - 0.985) - 0.021)
    b.add(belt.astype(F), LEATHER)
    b.add(box(P, (0, 0.985, 0.158), (0.028, 0.024, 0.008), 0.005).astype(F), METAL)
    pouch = box(rot(P, (-0.196, 0.915, 0.075), 'z', -5), (0, 0, 0), (0.034, 0.066, 0.066), 0.018)
    lid = box(rot(P, (-0.198, 0.957, 0.075), 'z', -5), (0, 0, 0), (0.038, 0.030, 0.070), 0.012)
    b.add(smin(pouch, lid, 0.003).astype(F), LEATHER)
    across = np.abs((P[:, 0] * 0.74 + (y - 1.24) * 0.67)) - 0.021
    strap = np.maximum(np.maximum(np.abs(jacket - 0.006) - 0.0055, across), np.maximum(np.maximum(0.97 - y, y - 1.475), np.abs(side) - 0.175))
    b.add(strap.astype(F), LEATHER)
    maos(b, P, detail)
    return b.done()


def cabeca(P, detail, pelo=True):
    M = mirror(P)
    x, y, z = M.T
    b = Build(P)
    skull = ellipsoid(P, (0, 1.752, 0.034), (0.0765, 0.090, 0.098))
    face = ellipsoid(P, (0, 1.690, 0.066), (0.0620, 0.085, 0.072))
    head = smin(skull, face, 0.035)
    jaw = capsule(M, (0.0475, 1.672, 0.038), (0.0145, 1.624, 0.110), 0.0150, 0.0155)
    head = smin(head, jaw, 0.035)
    head = smin(head, sphere(P, (0, 1.6185, 0.117), 0.0175), 0.024)
    head = smin(head, ellipsoid(M, (0.047, 1.701, 0.100), (0.021, 0.013, 0.022)), 0.022)
    head = smin(head, capsule(M, (0.010, 1.7430, 0.1285), (0.043, 1.7445, 0.1120), 0.0085, 0.0075), 0.016)
    head = smax(head, -ellipsoid(M, (0.0320, 1.7265, 0.1420), (0.0195, 0.0130, 0.0195)), 0.014)
    # Olho com pálpebras.
    c = (0.0315, 1.7262, 0.1125)
    ball = sphere(M, c, 0.0132)
    lid = np.abs(sphere(M, c, 0.0144)) - 0.0014
    u, w = (x - c[0]) / 0.0142, y - c[1]
    top = 0.0054 * np.sqrt(np.clip(1 - np.clip(u + 0.10, -1, 1) ** 2, 0, 1)) + 0.0006 * u
    low = -0.0044 * np.sqrt(np.clip(1 - np.clip(u - 0.08, -1, 1) ** 2, 0, 1)) + 0.0006 * u
    opening = np.maximum(np.maximum(w - top, low - w), 0.115 - z)
    head = smin(head, smax(lid, -opening, 0.0009), 0.0045)
    head = smax(head, -np.maximum(opening, sphere(M, c, 0.0175)), 0.0010)
    # Nariz, boca e orelha.
    nose = capsule(P, (0, 1.7340, 0.1270), (0, 1.6905, 0.1520), 0.0062, 0.0088)
    nose = smin(nose, sphere(P, (0, 1.6890, 0.1530), 0.0095), 0.006)
    nose = smin(nose, ellipsoid(M, (0.0118, 1.6862, 0.1405), (0.0070, 0.0066, 0.0095)), 0.006)
    head = smin(head, nose, 0.0105)
    head = smax(head, -ellipsoid(M, (0.0062, 1.6805, 0.1470), (0.0034, 0.0040, 0.0055)), 0.0020)
    head = smin(head, ellipsoid(P, (0, 1.6560, 0.1170), (0.031, 0.020, 0.0215)), 0.016)
    curve_y = 1.6555 + 0.0018 * smooth(0.0, 0.010, x) - 0.0022 * smooth(0.012, 0.026, x)
    head = smin(head, ellipsoid(P, (0, 1.6603, 0.1330), (0.0190, 0.0036, 0.0066)), 0.0050)
    head = smin(head, ellipsoid(P, (0, 1.6500, 0.1315), (0.0160, 0.0046, 0.0068)), 0.0050)
    head = head + 0.0040 * smooth(0.0020, 0.0, np.abs(y - curve_y)) * smooth(0.0235, 0.018, x) * (z > 0.11)
    ear = ellipsoid(rot(M, (0.0790, 1.7160, 0.0260), 'x', -12), (0, 0, 0), (0.0085, 0.0300, 0.0185))
    ear = smax(ear, -ellipsoid(rot(M, (0.0870, 1.7185, 0.0290), 'x', -12), (0, 0, 0), (0.0070, 0.0215, 0.0115)), 0.004)
    head = smin(head, ear, 0.006)
    neck = capsule(P, (0, 1.47, 0.026), (0, 1.66, 0.030), 0.0535, 0.0480)
    neck = smin(neck, capsule(M, (0.050, 1.675, 0.015), (0.018, 1.500, 0.070), 0.0125, 0.0125), 0.016)
    neck = smin(neck, ellipsoid(P, (0, 1.583, 0.083), (0.0110, 0.0150, 0.0110)), 0.012)
    head = smin(head, neck, 0.018)
    head = np.maximum(head, 1.475 - y)
    if detail:
        pores = (noise(P, 1100, 3) - 0.5) * 0.00045 + (fbm(P, 150, 3, 5) - 0.5) * 0.0009
        head = head + pores
        for k, at in enumerate((1.7680, 1.7790, 1.7900)):
            head = head + 0.0004 * smooth(0.0024, 0.0002, np.abs(y - at - 0.0025 * np.sin(x * 55 + k * 2))) * smooth(0.050, 0.030, x) * (z > 0.09)
        head = head + 0.0007 * smooth(0.0034, 0.0003, np.abs((x - 0.0215) - (1.688 - y) * 0.42)) * smooth(1.6920, 1.6840, y) * smooth(1.6500, 1.6600, y) * (z > 0.10)
        crow = np.abs(np.sin((y - 1.726) * 520 + (x - 0.05) * 90))
        head = head + 0.0003 * smooth(0.45, 0.05, crow) * smooth(0.049, 0.053, x) * smooth(0.066, 0.059, x) * smooth(0.016, 0.006, np.abs(y - 1.727))
        scar = np.maximum(np.abs((P[:, 0] + 0.045) * 0.92 - (y - 1.690) * 0.35) - 0.0010, np.abs(y - 1.693) - 0.022)
        head = head + 0.0011 * smooth(0.0016, 0.0, scar) * (z > 0.08)
    b.add(head.astype(F), SKIN)
    b.m = np.where((b.m == SKIN) & (((x / 0.0205) ** 2 + ((y - 1.6552) / 0.0076) ** 2) < 1) & (z > 0.118), LIP, b.m).astype(np.int8)
    b.add(ball.astype(F), EYE)
    # Cabelo curto bagunçado e barba por fazer cheia: volume em mechas.
    tufts = noise(P + (noise(P, 28, 9)[:, None] - 0.5) * 0.03, (75, 24, 75), 11)
    line = 1.786 - 0.62 * np.maximum(0.092 - z, 0) - 0.010 * smooth(0.02, 0.05, x) + 0.010 * smooth(0.045, 0.062, x) + (noise(P, 90, 2) - 0.5) * 0.010
    line = np.where(z < 0.045, 1.757 - 0.95 * (0.045 - z) - 0.018, line)
    line = np.maximum(line, 1.622 + 0.3 * np.maximum(z, 0))
    cover = smooth(-0.004, 0.020, y - line)
    side_burn = smooth(0.010, 0.004, np.abs(z - 0.050)) * smooth(0.060, 0.068, x) * smooth(1.69, 1.70, y)
    lock = 1 - np.abs(2 * noise(P + (noise(P, 22, 19)[:, None] - 0.5) * 0.05, (48, 16, 48), 27) - 1)
    thick = (0.0022 + 0.0085 * smooth(1.745, 1.825, y) + 0.0070 * (tufts - 0.4) * smooth(1.70, 1.76, y) + 0.0075 * lock * smooth(1.74, 1.79, y)) * cover
    hair = np.where(cover + side_burn > 0.02, skull - np.maximum(thick, 0.0022 * side_burn), np.maximum(skull, 0.02))
    hair = np.where(cover + side_burn > 0.02, hair, np.maximum(skull, 0.02))
    chin = smooth(1.704, 1.655, y + (noise(P, 70, 41) - 0.5) * 0.022 - 0.26 * np.maximum(0.095 - z, 0) + 0.16 * np.maximum(x - 0.035, 0)) * smooth(0.022, 0.050, z - 0.35 * np.maximum(1.66 - y, 0)) * smooth(1.592, 1.612, y + 0.10 * (z - 0.10))
    mouth = smooth(1.0, 1.35, np.hypot(x / 0.0205, (y - 1.6550) / 0.0078))
    lip_top = smooth(0.0300, 0.0225, x) * smooth(1.6785, 1.6735, y) * smooth(1.6570, 1.6620, y)
    beard_area = np.clip(np.maximum(chin * smooth(1.6700, 1.6600, y + 0.25 * np.maximum(0.027 - x, 0)), np.maximum(lip_top, chin * smooth(0.030, 0.040, x))) * mouth, 0, 1) * (z > 0.03)
    beard = np.where(beard_area > 0.05, head - (0.0008 + 0.0052 * noise(P, (130, 46, 130), 13) + 0.0030 * smooth(0.035, 0.0, x) * smooth(1.655, 1.625, y)) * beard_area, np.maximum(head, 0.02))
    brow_y = 1.7440 + 0.0055 * smooth(0.012, 0.034, x) - 0.0045 * smooth(0.034, 0.050, x)
    brow = np.where((np.abs(y - brow_y) < 0.0040 * smooth(0.052, 0.030, x) * smooth(0.006, 0.016, x) + 0.0012 * (noise(P, (400, 60, 60), 33) - 0.3)) & (x > 0.010) & (x < 0.050) & (z > 0.09), head - 0.0022 * noise(P, (260, 90, 90), 15), np.maximum(head, 0.02))
    if detail:
        strands = (noise(P, (900, 110, 900), 17) - 0.5) * 0.0024
        hair, beard, brow = hair + strands, beard + strands * 0.8, brow + strands * 0.5
    if pelo:
        b.add(hair.astype(F), HAIR)
        b.add(beard.astype(F), HAIR)
    b.add(brow.astype(F), HAIR)
    return b.done()


def paint(P, N, mat, ao, curv):
    n = len(P)
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    color, rough, metal = np.zeros((n, 3), F), np.full(n, 0.9, F), np.zeros(n, F)
    small, wide = fbm(P, 30, 4, 1), fbm(P, 7, 4, 2)
    weave = noise(P, 700, 3)
    worn = smooth(0.10, 0.65, curv + (small - 0.5) * 0.9)
    dirt = np.clip((1 - ao) * 0.85 + (wide - 0.45) * 0.7, 0, 1)
    low = smooth(0.45, 0.05, y)
    dust = v(0.36, 0.275, 0.185)

    def put(m, c, r, k=0.0):
        s = mat == m
        color[s], rough[s], metal[s] = np.broadcast_to(c, (n, 3))[s], np.broadcast_to(r, n)[s], np.broadcast_to(k, n)[s]

    def cloth(a, b_, fade, grime):
        c = mix(np.asarray(a, F), np.asarray(b_, F), np.clip(weave * 0.35 + small * 0.65, 0, 1))
        c = mix(c, np.asarray(fade, F), worn * 0.55)
        c = mix(c, c * 0.32, dirt * 0.75)
        return mix(c, dust, np.clip(grime * (0.4 + 0.8 * wide), 0, 0.8))
    put(JACKET, cloth(v(0.105, 0.112, 0.078), v(0.165, 0.170, 0.118), v(0.31, 0.30, 0.225), 0.10 * smooth(1.0, 0.85, y)), 0.93)
    put(SHIRT, cloth(v(0.23, 0.215, 0.195), v(0.33, 0.31, 0.28), v(0.40, 0.38, 0.35), 0.05), 0.95)
    patch = (P[:, 0] < 0) & (np.abs(x - 0.118) < 0.050) & (np.abs(y - 0.555) < 0.065) & (z > 0.08)
    pants = cloth(v(0.115, 0.098, 0.078), v(0.185, 0.158, 0.122), v(0.32, 0.275, 0.21), 0.18 + 0.75 * low)
    put(PANTS, np.where(patch[:, None], cloth(v(0.075, 0.090, 0.115), v(0.125, 0.145, 0.175), v(0.26, 0.28, 0.30), 0.25), pants), 0.94)
    leather = mix(mix(v(0.060, 0.036, 0.022), v(0.125, 0.075, 0.043), small), v(0.31, 0.21, 0.13), worn * 0.6)
    put(LEATHER, mix(mix(leather, leather * 0.35, dirt * 0.7), dust, np.clip(low * 0.75 * wide * 0.8, 0, 0.45)), 0.62 + 0.25 * low)
    put(SOLE, mix(v(0.035, 0.032, 0.030), dust, 0.35 + 0.3 * wide), 0.95)
    put(GLOVE, mix(mix(v(0.050, 0.045, 0.040), v(0.105, 0.092, 0.078), small), v(0.24, 0.20, 0.16), worn * 0.5), 0.85)
    put(SCARF, cloth(v(0.235, 0.070, 0.045), v(0.345, 0.115, 0.070), v(0.45, 0.26, 0.18), 0.10), 0.96)
    put(METAL, mix(v(0.30, 0.27, 0.22), v(0.20, 0.09, 0.04), smooth(0.45, 0.65, small)), 0.45, 0.8)
    put(WRAP, mix(mix(v(0.40, 0.365, 0.30), v(0.52, 0.48, 0.40), weave), v(0.20, 0.13, 0.085), dirt * 0.8), 0.96)
    # Pele: base, sangue perto da superfície onde é fina, mancha de sol e sujeira.
    skin = mix(v(0.40, 0.232, 0.150), v(0.535, 0.330, 0.222), np.clip(small * 0.7 + 0.15, 0, 1))
    red = np.maximum(smooth(0.016, 0.004, np.abs(np.hypot(x, (y - 1.689) * 1.1) - 0.004)) * (z > 0.135), smooth(0.074, 0.082, x) * (y > 1.6) * (z < 0.06) * (z > 0))
    red = np.maximum(red, 0.55 * smooth(0.024, 0.008, np.hypot(x - 0.044, y - 1.697)) * (z > 0.08))
    red = np.maximum(red, 0.5 * (x > 0.70) * (y < 1.5) * smooth(0.45, 0.65, small))
    skin = mix(skin, v(0.50, 0.195, 0.135), red * 0.42)
    socket = smooth(0.024, 0.010, np.hypot((x - 0.031), (y - 1.722) * 1.25)) * (z > 0.08) * (y > 1.6)
    skin = mix(skin, v(0.245, 0.120, 0.090), socket * 0.50)
    skin = mix(skin, skin * v(0.55, 0.42, 0.36), np.clip((1 - ao) * 0.8, 0, 0.8))
    stubble = smooth(1.716, 1.680, y - 0.26 * np.maximum(0.095 - z, 0)) * smooth(1.565, 1.60, y) * (z > 0.03)
    skin = mix(skin, v(0.155, 0.105, 0.080), stubble * (0.38 + 0.40 * noise(P, 900, 21)) * (y > 1.5))
    scalp = smooth(1.735, 1.770, y + 0.4 * np.maximum(0.09 - z, 0) - 0.03) * (z < 0.10)
    skin = mix(skin, v(0.10, 0.065, 0.045), scalp * 0.7)
    grub = smooth(0.52, 0.72, wide * 0.7 + small * 0.4)
    skin = mix(skin, v(0.175, 0.115, 0.075), grub * 0.42)
    put(SKIN, skin, np.clip(0.52 + 0.25 * grub - 0.10 * red, 0.35, 0.9))
    put(LIP, mix(v(0.330, 0.160, 0.115), v(0.42, 0.225, 0.165), small) * (0.45 + 0.55 * ao)[:, None], 0.45)
    strand = noise(P, (900, 110, 900), 17)
    hair = mix(v(0.022, 0.014, 0.010), v(0.105, 0.064, 0.040), np.clip(strand * 0.9 + 0.2 * np.clip(curv, 0, 1), 0, 1))
    put(HAIR, hair * (0.45 + 0.55 * ao)[:, None], 0.86)
    # Olho: íris castanha e pupila olhando para a frente.
    r = np.hypot(x - 0.0315, y - 1.7262)
    ray = noise(np.stack([np.arctan2(y - 1.7262, x - 0.0315) * 6, r * 0, r * 0], 1).astype(F), 1, 5)
    iris = mix(v(0.105, 0.052, 0.022), v(0.26, 0.145, 0.060), np.clip(ray * 0.7 + (r / 0.0060) ** 2 * 0.4, 0, 1))
    eye = np.where((r < 0.0060)[:, None], iris, mix(v(0.62, 0.575, 0.53), v(0.50, 0.27, 0.22), smooth(0.0085, 0.0125, r) * 0.7))
    eye = np.where((np.abs(r - 0.0060) < 0.0006)[:, None], eye * 0.4, eye)
    eye = np.where((r < 0.0025)[:, None], 0.008, eye)
    put(EYE, eye * np.where(y > 1.7290, 0.6, 1.0)[:, None], 0.12)
    return color, rough, metal
