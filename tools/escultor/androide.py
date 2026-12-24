"""Androide de segurança da Sinapse: carcaça branca encardida e lascada por cima de um corpo preto de
junta e pistão, canhão de laser no antebraço direito. Corpo e cabeça no esqueleto do jogo (ver pessoa.py):
braços abertos, frente +Z. A luz vermelha é posta pelo jogo (enemies/enemy_look.gd)."""
import numpy as np
from corrompido import cabo
from formas import *
from letreiro import aplica, fonte, simbolo, tela
from materiais import AREIA, pintar
from pessoa import maos

SHELL, FRAME, JOINT, STEEL, CABLE, STRIPE, LENS, SOLE = range(1, 9)


def _chapa(d, lines, detail, deep=0.0030):
    """Vincos entre os painéis da carcaça."""
    return d + deep * smooth(0.0030, 0.0008, lines) if detail else d


def corpo(P, detail):
    M = mirror(P)
    x, y, z = M.T
    side = P[:, 0]
    b = Build(P)
    # Corpo preto por baixo: sanfona na barriga, coluna, quadril.
    core = loft(P, [(0.92, 0, 0.036, 0.112, 0.082), (1.04, 0, 0.040, 0.098, 0.074), (1.14, 0, 0.042, 0.104, 0.080), (1.30, 0, 0.044, 0.130, 0.096), (1.44, 0, 0.036, 0.120, 0.074), (1.515, 0, 0.030, 0.056, 0.054)], axis=1, r=0.060, cap=0.01)
    core = core + 0.0060 * (np.abs((y / 0.026) % 1 - 0.5) * 2) * smooth(1.20, 1.17, y) * smooth(0.99, 1.01, y)
    b.add(core.astype(F), JOINT)
    for px, pz in ((0.074, 0.112), (0.092, 0.004)):
        b.add(capsule(M, (px * 0.86, 1.00, pz), (px, 1.22, pz + 0.004), 0.0062).astype(F), STEEL)
        b.add(tube(M, (px * 0.86, 1.005, pz), (px * 0.92, 1.095, pz + 0.002), 0.0115, 0.0115, 0.002).astype(F), FRAME)
    # Peito: caixa chanfrada, quilha no meio, cava do braço.
    chest = loft(P, [(1.185, 0, 0.044, 0.122, 0.092, 0.040), (1.225, 0, 0.046, 0.150, 0.112, 0.046), (1.32, 0, 0.050, 0.172, 0.128, 0.050), (1.41, 0, 0.044, 0.166, 0.114, 0.048), (1.478, 0, 0.036, 0.104, 0.084, 0.040)], axis=1, r=0.045, cap=0.012)
    lines = np.minimum(np.abs(x - 0.066 - 0.55 * np.maximum(1.30 - y, 0)) + 9.0 * (z < 0.05), np.abs(y - 1.292 - 0.35 * np.maximum(x - 0.066, 0)) + 9.0 * ((x < 0.066) & (z > 0.05)))
    chest = _chapa(chest, lines, detail)
    chest = smax(chest, -np.maximum(np.hypot(y - 1.428, z - 0.057) - 0.066, 0.136 - x), 0.004)
    # Pedaço que falta: do lado direito, com fio aparecendo.
    bite = sphere(P, (-0.128, 1.205, 0.120), 0.066) + 0.034 * (noise(P, (30, 30, 30), 5) - 0.5)
    b.add(smax(chest, -bite, 0.0015).astype(F), SHELL)
    b.add(cabo(P, [(-0.060, 1.250, 0.128), (-0.090, 1.205, 0.140), (-0.118, 1.180, 0.122), (-0.128, 1.225, 0.092)], 0.0055).astype(F), CABLE)
    b.add(cabo(P, [(-0.070, 1.262, 0.132), (-0.112, 1.238, 0.130), (-0.128, 1.190, 0.098), (-0.100, 1.150, 0.092)], 0.0045).astype(F), STRIPE)
    # Fresta de luz no peito e respiro.
    b.cut(tube(P, (0, 1.352, 0.150), (0, 1.352, 0.24), 0.0185, 0.0185).astype(F), 0.002, FRAME)
    b.add(ring(P, (0, 1.352, 0.178), 'z', 0.0205, 0.0038).astype(F), STEEL)
    for k in range(4):
        b.cut(box(M, (0.118, 1.222 + k * 0.014, 0.150), (0.026, 0.0035, 0.060), 0.002).astype(F), 0.001, FRAME)
    # Mochila de força nas costas, com aletas.
    pack = box(P, (0, 1.335, -0.098), (0.086, 0.110, 0.034), 0.016)
    pack = _chapa(pack, np.abs(y - 1.392), detail)
    b.add(pack.astype(F), SHELL)
    fins = np.maximum(box(P, (0, 1.318, -0.126), (0.056, 0.056, 0.012), 0.003), (np.abs((y / 0.0165) % 1 - 0.5) - 0.27) * 0.0165)
    b.add(fins.astype(F), FRAME)
    for px in (0.034, -0.034):
        b.add(cabo(P, [(px, 1.232, -0.100), (px * 1.5, 1.150, -0.090), (px * 1.2, 1.060, -0.050)], 0.0095).astype(F), CABLE)
    # Gola e quadril.
    collar = np.maximum(np.abs(np.hypot(side, z - 0.034) - 0.080) - 0.010, np.abs(y - 1.487 - 0.10 * (0.03 - z)) - 0.017)
    b.add(collar.astype(F), FRAME)
    hips = loft(P, [(0.862, 0, 0.040, 0.060, 0.082, 0.03), (0.915, 0, 0.038, 0.124, 0.104, 0.04), (0.985, 0, 0.038, 0.146, 0.106, 0.045), (1.018, 0, 0.040, 0.132, 0.096, 0.04)], axis=1, r=0.04, cap=0.008)
    b.add(_chapa(hips, np.abs(x - 0.062) + 9.0 * (np.abs(z - 0.04) < 0.05), detail).astype(F), SHELL)
    b.add(tube(M, (0.110, 0.915, 0.043), (0.186, 0.915, 0.043), 0.046, 0.040, 0.006).astype(F), FRAME)
    # Braço: ombro redondo, junta e luva de carcaça.
    b.add(sphere(M, (0.158, 1.432, 0.058), 0.050).astype(F), FRAME)
    b.add(capsule(M, (0.158, 1.4321, 0.058), (0.334, 1.4321, 0.056), 0.034, 0.030).astype(F), JOINT)
    cap = box(rot(M, (0.186, 1.464, 0.058), 'z', -14), (0, 0, 0), (0.062, 0.040, 0.074), 0.030)
    cap = np.maximum(cap, 1.424 - y)
    b.add(_chapa(cap, np.abs(x - 0.214), detail).astype(F), SHELL)
    b.add(_chapa(loft(M, [(0.232, 1.4325, 0.057, 0.045, 0.048), (0.300, 1.4325, 0.056, 0.040, 0.043)], axis=0, r=0.020, cap=0.005), np.abs(z - 0.057) + 9.0 * (y < 1.44), detail).astype(F), SHELL)
    b.add(tube(M, (0.334, 1.4321, 0.012), (0.334, 1.4321, 0.100), 0.0360, 0.0360, 0.005).astype(F), FRAME)
    b.add(tube(M, (0.334, 1.4321, 0.007), (0.334, 1.4321, 0.105), 0.0150, 0.0150, 0.002).astype(F), STEEL)
    maos(b, P, detail)
    hand = (y > 1.30) & (x > 0.36)
    b.m = np.where(hand, np.where(x > 0.700, JOINT, FRAME), b.m).astype(np.int8)
    if detail:
        knuckle = np.minimum(np.abs(x - 0.748), np.abs(x - 0.782)) + 9.0 * ~hand
        b.d = (b.d + 0.0020 * smooth(0.0030, 0.0010, knuckle)).astype(F)
    fore = loft(M, [(0.374, 1.4321, 0.0600, 0.046, 0.050), (0.430, 1.4321, 0.0670, 0.052, 0.056), (0.520, 1.4321, 0.0790, 0.040, 0.045), (0.546, 1.4321, 0.0830, 0.034, 0.040)], axis=0, r=0.022, cap=0.006)
    fore = _chapa(fore, np.minimum(np.abs(x - 0.415), np.abs(z - 0.045 - 0.2 * (x - 0.4)) + 9.0 * (x < 0.415)), detail)
    b.add(fore.astype(F), SHELL)
    b.add(box(M, (0.640, 1.4570, 0.082), (0.034, 0.0060, 0.030), 0.005).astype(F), SHELL)
    # Canhão de laser em cima do antebraço direito.
    gun = box(P, (-0.455, 1.500, 0.071), (0.070, 0.022, 0.024), 0.007)
    b.add(gun.astype(F), FRAME)
    barrel = tube(P, (-0.500, 1.504, 0.076), (-0.632, 1.504, 0.092), 0.0145, 0.0130, 0.002)
    barrel = barrel + 0.003 * (np.abs((side / 0.016) % 1 - 0.5) < 0.22) * (side > -0.600)
    barrel = smax(barrel, -tube(P, (-0.618, 1.504, 0.0905), (-0.66, 1.504, 0.0955), 0.0085), 0.001)
    b.add(barrel.astype(F), STEEL)
    b.add(cabo(P, [(-0.395, 1.505, 0.064), (-0.355, 1.515, 0.060), (-0.300, 1.492, 0.052), (-0.250, 1.480, 0.040)], 0.0065).astype(F), CABLE)
    # Perna.
    b.add(capsule(M, (0.112, 0.90, 0.043), (0.1206, 0.55, 0.078), 0.056, 0.044).astype(F), JOINT)
    thigh = loft(M, [(0.610, 0.1215, 0.076, 0.054, 0.058), (0.70, 0.1200, 0.066, 0.066, 0.072), (0.80, 0.1180, 0.056, 0.072, 0.080), (0.880, 0.1180, 0.046, 0.066, 0.076)], axis=1, r=0.034, cap=0.010)
    thigh = _chapa(thigh, np.minimum(np.abs(x - 0.146 + 0.10 * (0.8 - y)) + 9.0 * (z < 0.05), np.abs(y - 0.668)), detail)
    b.add(np.maximum(thigh, y - 0.885 - 0.40 * (x - 0.118)).astype(F), SHELL)
    b.add(tube(M, (0.062, 0.538, 0.078), (0.179, 0.538, 0.078), 0.043, 0.043, 0.006).astype(F), FRAME)
    b.add(tube(M, (0.056, 0.538, 0.078), (0.185, 0.538, 0.078), 0.018, 0.018, 0.003).astype(F), STEEL)
    kneecap = box(rot(M, (0.1206, 0.548, 0.122), 'x', 8), (0, 0, 0), (0.038, 0.050, 0.016), 0.012)
    b.add(kneecap.astype(F), SHELL)
    b.add(capsule(M, (0.1206, 0.53, 0.076), (0.1206, 0.12, 0.048), 0.038, 0.030).astype(F), JOINT)
    shin = loft(M, [(0.150, 0.1206, 0.056, 0.040, 0.042), (0.24, 0.1206, 0.054, 0.050, 0.056), (0.38, 0.1206, 0.056, 0.060, 0.070), (0.475, 0.1206, 0.070, 0.050, 0.054)], axis=1, r=0.030, cap=0.008)
    shin = np.maximum(shin, 0.012 - z + 0.03 * smooth(0.36, 0.46, y))
    shin = _chapa(shin, np.minimum(np.abs(y - 0.255 - 0.30 * (z - 0.06)), np.abs(x - 0.1206) + 9.0 * ((y > 0.43) | (y < 0.27))), detail)
    b.add(shin.astype(F), SHELL)
    b.add(capsule(M, (0.1206, 0.46, 0.000), (0.1206, 0.13, 0.002), 0.0068).astype(F), STEEL)
    b.add(tube(M, (0.1206, 0.445, 0.000), (0.1206, 0.290, 0.001), 0.0135, 0.0135, 0.003).astype(F), FRAME)
    # Pé de duas peças.
    foot = loft(M, [(-0.036, 0.1206, 0.056, 0.028, 0.034), (0.010, 0.1206, 0.066, 0.042, 0.046), (0.070, 0.1215, 0.064, 0.046, 0.044), (0.140, 0.125, 0.046, 0.049, 0.028), (0.215, 0.127, 0.038, 0.044, 0.020), (0.238, 0.126, 0.034, 0.032, 0.014)], r=0.018, cap=0.010)
    b.add(_chapa(foot, np.minimum(np.abs(z - 0.146), np.abs(z - 0.020)), detail, 0.0045).astype(F), SHELL)
    b.add(tube(M, (0.072, 0.098, 0.050), (0.169, 0.098, 0.050), 0.026, 0.026, 0.004).astype(F), FRAME)
    sole = loft(M, [(-0.050, 0.1206, 0.012, 0.030, 0.016), (0.050, 0.122, 0.012, 0.050, 0.016), (0.172, 0.128, 0.012, 0.055, 0.016), (0.248, 0.126, 0.014, 0.036, 0.012)], r=0.010, cap=0.008)
    if detail:
        sole = sole + 0.005 * (np.abs((z * 42) % 1 - 0.5) < 0.16) * (y < 0.018)
    b.add(sole.astype(F), SOLE)
    return b.done()


def cabeca(P, detail):
    M = mirror(P)
    x, y, z = M.T
    b = Build(P)
    # Pescoço de sanfona e pistões.
    neck = capsule(P, (0, 1.480, 0.028), (0, 1.67, 0.030), 0.0480, 0.0440)
    b.add((neck + 0.0050 * (np.abs((y / 0.017) % 1 - 0.5) * 2)).astype(F), JOINT)
    b.add(capsule(M, (0.052, 1.488, 0.066), (0.042, 1.640, 0.064), 0.0052).astype(F), STEEL)
    b.add(tube(M, (0.052, 1.490, 0.066), (0.047, 1.565, 0.065), 0.0092, 0.0092, 0.002).astype(F), FRAME)
    b.add(cabo(M, [(0.026, 1.485, -0.024), (0.030, 1.560, -0.024), (0.026, 1.650, -0.026)], 0.0075).astype(F), CABLE)
    # Miolo preto, casco e máscara branca.
    dome = ellipsoid(P, (0, 1.762, 0.034), (0.086, 0.092, 0.112))
    jaw = loft(P, [(1.612, 0, 0.082, 0.030, 0.046), (1.660, 0, 0.066, 0.056, 0.076), (1.72, 0, 0.050, 0.076, 0.098), (1.77, 0, 0.044, 0.080, 0.104)], axis=1, r=0.034, cap=0.010)
    head = smin(dome, jaw, 0.022)
    b.add((head + 0.0070).astype(F), FRAME)
    skull = np.maximum(head, 1.7495 - y + 0.16 * (0.05 - z))
    skull = _chapa(skull, np.minimum(np.abs(y - 1.778 - 0.55 * np.maximum(x - 0.030, 0)) + 9.0 * (z < 0.03), np.abs(z - 0.030) + 9.0 * (y < 1.778)), detail, 0.0022)
    b.add(skull.astype(F), SHELL)
    mask = np.maximum(np.maximum(head - 0.0015, y - 1.7230), 0.036 - z)
    for k in range(3):
        mask = np.maximum(mask, -np.maximum(np.abs(y - 1.6335 - k * 0.0105) - 0.0026, np.maximum(x - 0.034 + 0.006 * k, 0.08 - z)))
    mask = _chapa(mask, np.abs(y - 1.668 - 0.45 * np.maximum(x - 0.022, 0)) + 9.0 * (x < 0.022), detail, 0.0020)
    b.add(mask.astype(F), SHELL)
    # Visor: faixa funda de vidro escuro, de orelha a orelha.
    glass = np.maximum(np.maximum(head + 0.0052, np.abs(y - 1.7385) - 0.030), 0.030 - z)
    b.add(glass.astype(F), LENS)
    # Orelhas: disco de junta; antena curta de um lado.
    b.add(tube(M, (0.066, 1.722, 0.026), (0.094, 1.722, 0.026), 0.0300, 0.0270, 0.004).astype(F), FRAME)
    b.add(tube(M, (0.080, 1.722, 0.026), (0.0985, 1.722, 0.026), 0.0165, 0.0150, 0.003).astype(F), SHELL)
    b.add(ring(M, (0.0945, 1.722, 0.026), 'x', 0.0215, 0.0022).astype(F), STEEL)
    b.add(box(P, (0.092, 1.790, 0.006), (0.0048, 0.058, 0.0090), 0.003).astype(F), FRAME)
    # Lasca no casco, com o miolo aparecendo.
    bite = sphere(P, (-0.062, 1.822, 0.080), 0.030) + 0.020 * (noise(P, 70, 5) - 0.5)
    hit = (b.m == SHELL) & (bite < 0)
    b.d = np.where(hit, np.maximum(b.d, np.minimum(head + 0.0070, -bite)), b.d).astype(F)
    b.m = np.where(hit, FRAME, b.m).astype(np.int8)
    # Tomadas na nuca.
    for dy in (0.0, 0.030):
        b.add(tube(M, (0.018, 1.700 + dy, -0.052), (0.018, 1.700 + dy, -0.078), 0.0095, 0.0085, 0.002).astype(F), STEEL)
    return b.done()


def _marca():
    def draw(d):
        d.text((330, 128), 'SINAPSE', (22, 24, 26), font=fonte(118), anchor='mm')
        d.text((330, 226), 'SEGURANÇA · 07', (150, 42, 20), font=fonte(54), anchor='mm')
    return tela(660, 280, (214, 214, 208), draw)


def _selo():
    def draw(d):
        simbolo(d, 150, 150, 88, (22, 24, 26), (214, 214, 208))
    return tela(300, 300, (214, 214, 208), draw)


def paint(P, N, mat, ao, curv):
    table = {
        SHELL: ('plastico', (0.360, 0.355, 0.335), (0.560, 0.550, 0.520), {'sujeira': 0.8}),
        FRAME: ('ferro', (0.028, 0.029, 0.031), (0.110, 0.110, 0.110), {'ferrugem': 0.18}),
        JOINT: ('borracha', (0.010, 0.010, 0.011), (0.045, 0.044, 0.043), {'sujeira': 0.6}),
        STEEL: ('ferro', (0.200, 0.200, 0.200), (0.430, 0.425, 0.410), {'ferrugem': 0.25}),
        CABLE: ('borracha', (0.010, 0.010, 0.011), (0.045, 0.042, 0.040), {'sujeira': 0.5}),
        STRIPE: ('plastico', (0.300, 0.060, 0.020), (0.480, 0.110, 0.035), {}),
        LENS: ('vidro', (0.012, 0.003, 0.003), (0.040, 0.006, 0.005), {'sujeira': 0.1}),
        SOLE: ('borracha', (0.018, 0.017, 0.016), (0.070, 0.066, 0.060), {}),
    }
    color, rough, metal = pintar(P, N, mat, ao, curv, table, 0.45, 0.30)
    x, y, z = P.T
    ax = np.abs(x)
    shell = mat == SHELL
    body = y.min() < 1.3
    front = shell & (N[:, 2] > 0.35)
    # Faixa de aviso no ombro direito, no antebraço e na canela.
    fine = fbm(P, 45 if body else 90, 4, 12)
    band = ((x < 0) & (np.abs(ax - 0.236) < 0.011) & (y > 1.40)) | ((x < 0) & (np.abs(ax - 0.500) < 0.010) & (y > 1.3)) | ((x > 0) & (np.abs(y - 0.225) < 0.013) & (y < 0.5))
    paintd = band & shell & (fine > 0.40)
    color[paintd] = (v(0.42, 0.085, 0.025) * (0.6 + 0.6 * fine)[:, None])[paintd]
    if body:
        color = np.where(front[:, None], aplica(color, _marca(), (x + 0.060) / 0.120, (y - 1.268) / 0.051, front & (ax < 0.060) & (np.abs(y - 1.2935) < 0.0255), P, 0.22), color)
        back = shell & (N[:, 2] < -0.35) & (z < -0.09)
        color = np.where(back[:, None], aplica(color, _selo(), (0.030 - x) / 0.060, (y - 1.396) / 0.044, back & (ax < 0.030) & (np.abs(y - 1.418) < 0.022), P, 0.22), color)
    # Lascas: a quina da carcaça mostra o cinza de baixo; risco e sujeira escorrida.
    grain = fbm(P, 26 if body else 60, 4, 21)
    chip = smooth(0.70, 0.76, 0.55 * np.clip(curv, 0, 1) + 0.80 * grain)
    scratch = smooth(0.74, 0.80, noise(rot(P, (0, 1, 0), 'z', 31), (160, 7, 60), 14)) * smooth(0.45, 0.65, grain)
    wear = np.maximum(chip, scratch * 0.7) * shell
    color = mix(color, v(0.070, 0.066, 0.060) * (0.6 + 0.9 * fine)[:, None], wear * 0.90)
    rough = np.clip(rough + 0.15 * wear, 0.1, 0.98)
    run = smooth(0.54, 0.76, noise(P, (46, 3.2, 46), 9)) * smooth(0.35, 0.60, fbm(P, 9, 4, 17)) * shell
    color = mix(color, color * v(0.46, 0.37, 0.27), run * 0.75)
    seam = shell * np.clip((1 - ao) * 1.3, 0, 1)
    color = mix(color, v(0.045, 0.036, 0.026), seam * 0.55)
    road = np.clip(0.42 * smooth(0.42, 0.02, y) * (0.4 + 1.2 * fbm(P, 22, 4, 31)), 0, 0.55)
    return mix(color, AREIA * 0.95, road), np.clip(rough + 0.25 * road, 0.1, 0.98), metal * (1 - 0.7 * road)
