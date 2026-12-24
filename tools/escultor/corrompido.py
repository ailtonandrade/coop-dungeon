"""O Corrompido: gente que tinha chip e o Ruído fundiu com sucata. Pele cinza e veia preta em volta do
metal, camisa em farrapo, antebraço e canela de máquina, cabo da nuca à espinha. Um corpo e duas cabeças
(ver pessoa.py): braços abertos, frente +Z. O brilho vermelho é posto pelo jogo (enemies/enemy_look.gd)."""
import numpy as np
from formas import *
from materiais import AREIA, pintar
from pessoa import EYE as EYE_MAT
from pessoa import GLOVE, HAIR, LEATHER, METAL, PANTS, SHIRT, SKIN, SOLE, WRAP, _folds, cabeca, maos, pernas
from pessoa import paint as _paint
from saqueador import _torso

IRON, MECH, CABLE, COPPER, LENS, SHELL, RAG = range(13, 20)
# Costas do tronco (z) por altura: por onde a espinha de metal desce.
BACK = (v(0.98, 1.06, 1.18, 1.30, 1.39, 1.46, 1.52), v(-0.060, -0.055, -0.061, -0.072, -0.068, -0.049, -0.034))
PORT = (0.082, 1.330, 0.166)
EYE = (0.0315, 1.7262, 0.1150)
CHIP = (0.055, 1.800, 0.070)


def cabo(P, points, r, steps=6):
    """Cabo grosso passando pelos pontos."""
    K = np.asarray(points, F)
    t = np.arange(len(K)).astype(F)
    u = np.linspace(0, len(K) - 1, (len(K) - 1) * steps + 1).astype(F)
    line = np.stack([curve(u, t, K[:, i]) for i in range(3)], 1)
    d = np.full(len(P), 9.0, F)
    for a, c in zip(line[:-1], line[1:]):
        d = np.minimum(d, capsule(P, a, c, r))
    return d


def corpo(P, detail):
    M = mirror(P)
    x, y, z = M.T
    side = P[:, 0]
    b = Build(P)
    waist = pernas(b, P, detail)
    # Rasgos na calça e a canela direita trocada por máquina.
    torn = noise(P, (17, 11, 17), 51) + 0.35 * smooth(0.16, 0.0, np.abs(y - 0.55)) * (z > 0.07)
    hole = (b.m == PANTS) & (torn > 0.83) & (y < 0.90)
    b.d = np.where(hole, b.d + 0.0045, b.d).astype(F)
    b.m = np.where(hole, SKIN, b.m).astype(np.int8)
    rip = 0.455 + 0.050 * noise(P, (34, 1, 34), 13)
    gone = np.maximum(np.maximum(side + 0.02, y - rip), 0.262 - y)
    b.cut(gone.astype(F), 0.003)
    bone = capsule(P, (-0.1206, 0.52, 0.076), (-0.1206, 0.15, 0.048), 0.022, 0.018)
    bone = smin(bone, tube(P, (-0.1206, 0.475, 0.074), (-0.1206, 0.425, 0.070), 0.040, 0.036, 0.006), 0.006)
    b.add(bone.astype(F), MECH)
    for px, pz, r in ((-0.090, 0.040, 0.009), (-0.151, 0.040, 0.009), (-0.1206, 0.100, 0.007)):
        b.add(capsule(P, (px, 0.47, pz + 0.012), (px, 0.25, pz), r * 0.62).astype(F), METAL)
        b.add(tube(P, (px, 0.45, pz + 0.011), (px, 0.355, pz + 0.006), r * 1.25, r * 1.25, 0.002).astype(F), IRON)
    b.add(cabo(P, [(-0.165, 0.50, 0.060), (-0.178, 0.40, 0.035), (-0.150, 0.30, 0.004), (-0.125, 0.235, 0.010)], 0.0065).astype(F), CABLE)
    # Tronco magro: costela marcada, barriga funda, clavícula.
    torso = _torso(P, M) + 0.013
    torso = torso + 0.012 * smooth(1.18, 1.12, y) * smooth(1.00, 1.06, y) * (z > 0.04)
    rib = np.sin((y + 0.42 * x + 0.10 * np.abs(z - 0.04)) * 168)
    torso = torso - 0.0042 * rib * smooth(1.10, 1.15, y) * smooth(1.36, 1.29, y) * smooth(0.018, 0.045, x)
    torso = smin(torso, capsule(M, (0.022, 1.470, 0.092), (0.135, 1.468, 0.066), 0.0095, 0.0085), 0.012)
    b.add(torso.astype(F), SKIN)
    arm = capsule(M, (0.145, 1.432, 0.058), (0.3344, 1.4321, 0.056), 0.050, 0.035)
    arm = smin(arm, ellipsoid(M, (0.170, 1.438, 0.058), (0.060, 0.050, 0.052)), 0.02)
    arm = smin(arm, ellipsoid(M, (0.250, 1.436, 0.070), (0.060, 0.030, 0.032)), 0.02)
    b.add(arm.astype(F), SKIN, 0.014)
    # Camisa que sobrou: um ombro só, buraco e barra em tira.
    cloth = smin(_torso(P, M), capsule(M, (0.13, 1.440, 0.056), (0.235, 1.4321, 0.056), 0.066, 0.064), 0.03) - 0.010
    cloth = cloth - 0.012 * _folds(P, (10, 7, 10), 19) - 0.010 * smooth(1.10, 0.93, y)
    shirt = np.maximum(np.abs(cloth) - 0.0040, x - 0.225 - 0.02 * noise(P, (1, 40, 40), 3))
    hem = 0.900 + 0.150 * noise(P, (24, 1, 24), 7)
    shirt = np.maximum(shirt, hem - y)
    tear = side * 0.72 + (y - 1.24) * 0.70 - 0.035 + 0.075 * (noise(P, 26, 23) - 0.5)
    shirt = np.maximum(shirt, np.where(z > 0.02, tear, side * 0.5 + (y - 1.40) * 0.86))
    shirt = np.maximum(shirt, (noise(P, (15, 10, 15), 61) - 0.70) * 0.10)
    if detail:
        shirt = shirt - (noise(P, 460, 6) - 0.5) * 0.0010
    b.add(shirt.astype(F), RAG)
    # Chapa parafusada no peito esquerdo, com a tomada de onde saem os cabos.
    over = np.minimum(torso, arm)
    q = rot(P, (0.092, 1.350, 0.10), 'z', -12)
    edge = np.maximum(np.abs(q[:, 0]) - 0.070, np.abs(q[:, 1]) - 0.080) + 0.014 * (noise(P, (22, 22, 22), 5) - 0.5)
    plate = smax(np.maximum(np.abs(over - 0.007) - 0.0050, 0.05 - z), edge, 0.004)
    if detail:
        plate = plate + 0.0020 * (fbm(P, 30, 3, 8) - 0.5)
        plate = plate + 0.0022 * smooth(0.0025, 0.0006, np.abs(q[:, 1] + 0.036))
    b.add(plate.astype(F), IRON)
    for u, w in ((-0.056, -0.066), (0.056, -0.066), (-0.056, 0.066), (0.056, 0.066)):
        b.add(np.maximum(np.hypot(q[:, 0] - u, q[:, 1] - w) - 0.0065, np.maximum(np.abs(over - 0.013) - 0.0050, 0.05 - z)).astype(F), METAL)
    hub = tube(P, (PORT[0], PORT[1], PORT[2] - 0.045), (PORT[0] + 0.006, PORT[1], PORT[2] + 0.018), 0.034, 0.029, 0.004)
    hub = smax(hub, -tube(P, (PORT[0], PORT[1], PORT[2] + 0.004), (PORT[0] + 0.01, PORT[1], PORT[2] + 0.06), 0.019), 0.002)
    b.add(hub.astype(F), MECH)
    b.add(ring(P, (PORT[0] + 0.005, PORT[1], PORT[2] + 0.014), 'z', 0.0265, 0.0040).astype(F), COPPER)
    for pts, r in (([(0.082, 1.362, 0.150), (0.100, 1.425, 0.140), (0.095, 1.487, 0.085), (0.070, 1.500, 0.015), (0.020, 1.470, -0.060)], 0.0095),
                   ([(0.060, 1.352, 0.156), (0.050, 1.420, 0.150), (0.040, 1.485, 0.105), (0.046, 1.530, 0.055)], 0.0075),
                   ([(0.110, 1.312, 0.144), (0.158, 1.300, 0.105), (0.178, 1.340, 0.040), (0.145, 1.340, -0.045), (0.020, 1.300, -0.082)], 0.0085),
                   ([(0.066, 1.302, 0.150), (0.030, 1.220, 0.158), (0.070, 1.110, 0.150), (0.150, 1.040, 0.085)], 0.0075)):
        b.add(cabo(P, pts, r).astype(F), CABLE)
    # Espinha de metal por fora das costas.
    for k, at in enumerate(np.arange(1.03, 1.50, 0.052)):
        deep = float(np.interp(at, *BACK)) + 0.004
        one = box(P, (0, at, deep), (0.021, 0.017, 0.017), 0.006)
        one = smin(one, capsule(M, (0.012, at, deep + 0.004), (0.050, at - 0.010, deep + 0.012), 0.0075, 0.0045), 0.006)
        one = smin(one, capsule(P, (0, at, deep - 0.010), (0, at - 0.014, deep - 0.034), 0.0070, 0.0035), 0.006)
        b.add(one.astype(F), IRON if k % 3 else MECH)
    b.add(cabo(M, [(0.030, 1.03, -0.062), (0.034, 1.18, -0.070), (0.036, 1.30, -0.084), (0.034, 1.42, -0.070), (0.026, 1.50, -0.045)], 0.0062).astype(F), CABLE)
    maos(b, P, detail)
    # Mão direita de gente (sem luva); do cotovelo esquerdo para a frente, só máquina.
    far = (y > 1.30) & (x > 0.36)
    b.m = np.where(far & (side < 0) & (b.m == GLOVE), SKIN, b.m).astype(np.int8)
    b.m = np.where(far & (side > 0) & np.isin(b.m, (GLOVE, SKIN, WRAP)), MECH, b.m).astype(np.int8)
    b.add(tube(P, (0.334, 1.4321, 0.020), (0.334, 1.4321, 0.094), 0.041, 0.041, 0.006).astype(F), IRON)
    b.add(tube(P, (0.334, 1.4321, 0.012), (0.334, 1.4321, 0.102), 0.016, 0.016, 0.003).astype(F), COPPER)
    stump = np.maximum(np.abs(capsule(P, (0.24, 1.434, 0.057), (0.33, 1.432, 0.056), 0.046, 0.041)) - 0.005, np.maximum(0.268 - side, side - 0.316))
    b.add(stump.astype(F), IRON)
    fore = loft(P, [(0.375, 1.4400, 0.0620, 0.040, 0.046), (0.44, 1.4400, 0.0690, 0.044, 0.050), (0.53, 1.4380, 0.0800, 0.032, 0.040)], axis=0, r=0.018, cap=0.005)
    fore = np.maximum(fore, 1.428 + 0.018 * noise(P, (30, 1, 30), 9) - y)
    if detail:
        fore = fore + 0.0026 * smooth(0.0030, 0.0008, np.minimum(np.abs(side - 0.440), np.abs(z - 0.068) + (side > 0.44)))
    b.add(fore.astype(F), IRON)
    for dz in (-0.024, 0.026):
        b.add(capsule(P, (0.345, 1.402, 0.058 + dz), (0.560, 1.412, 0.084 + dz * 0.7), 0.0052).astype(F), METAL)
        b.add(tube(P, (0.360, 1.4026, 0.0595 + dz), (0.460, 1.407, 0.072 + dz), 0.0100, 0.0100, 0.002).astype(F), MECH)
    b.add(cabo(P, [(0.290, 1.468, 0.080), (0.340, 1.492, 0.094), (0.400, 1.482, 0.100), (0.450, 1.452, 0.110)], 0.0065).astype(F), CABLE)
    # Cinto de corda.
    rope = np.hypot(waist - 0.006, y - 0.985 - 0.012 * np.sin(side * 9)) - 0.0095
    b.add((rope - 0.0025 * np.sin(np.arctan2(z - 0.04, side) * 46 + y * 260)).astype(F), LEATHER)
    return b.done()


def _rosto(P, detail, pelo):
    """Rosto chupado: bochecha funda, osso saltado."""
    b = Build(P)
    b.d, b.m = cabeca(P, detail, pelo)
    M = mirror(P)
    dent = ellipsoid(M, (0.066, 1.664, 0.098), (0.020, 0.026, 0.030))
    b.d = smax(b.d, -dent, 0.012).astype(F)
    skull = ellipsoid(P, (0, 1.752, 0.034), (0.0765, 0.090, 0.098))
    form = smin(skull, ellipsoid(P, (0, 1.690, 0.066), (0.0620, 0.085, 0.072)), 0.035)
    form = smin(form, capsule(M, (0.0475, 1.672, 0.038), (0.0145, 1.624, 0.110), 0.0150, 0.0155), 0.035)
    return b, skull, form


def _cabos_da_nuca(b, P):
    for px, top, r in ((-0.030, 1.765, 0.0070), (0.004, 1.790, 0.0085), (0.038, 1.760, 0.0070)):
        b.add(cabo(P, [(px, top, -0.052), (px * 1.3, top - 0.050, -0.092), (px * 1.1, top - 0.150, -0.078), (px * 0.7, 1.530, -0.036), (px * 0.6, 1.485, -0.034)], r).astype(F), CABLE)
        b.add(tube(P, (px, top + 0.004, -0.040), (px * 1.05, top - 0.012, -0.072), r * 1.55, r * 1.45, 0.002).astype(F), MECH)


def _queixo(b, P, form, detail):
    """Mandíbula de chapa do lado direito, com parafuso."""
    x, y, z = P.T
    region = np.maximum(np.maximum(y - 1.672 + 0.30 * (z - 0.06), 1.590 - y), x + 0.012 + 0.006 * np.sin(y * 160))
    jaw = smax(np.maximum(np.abs(form - 0.004) - 0.0036, 0.012 - z), region, 0.002)
    if detail:
        jaw = jaw + 0.0014 * smooth(0.0016, 0.0004, np.abs(z - 0.070 - 0.2 * (y - 1.64)))
    b.add(jaw.astype(F), IRON)
    for cy, cz in ((1.655, 0.040), (1.632, 0.092), (1.615, 0.060)):
        b.add(np.maximum(np.hypot(y - cy, z - cz) - 0.0042, np.maximum(np.abs(form - 0.008) - 0.0035, x + 0.01)).astype(F), METAL)


def cabeca_chip(P, detail):
    """Careca, o chip queimado saindo do crânio e um olho trocado por lente."""
    b, skull, form = _rosto(P, detail, False)
    x, y, z = P.T
    _queixo(b, P, form, detail)
    q = P - v(*CHIP)
    wide = np.maximum(np.abs(q[:, 1]) - 0.026, np.abs(q[:, 2] + 0.018) - 0.034) + 0.007 * (noise(P, 60, 5) - 0.5)
    base = smax(np.maximum(np.abs(skull - 0.003) - 0.0042, 0.015 - x), wide, 0.002)
    if detail:
        trace = np.minimum(np.abs((q[:, 2] * 110) % 1 - 0.5), np.abs((q[:, 1] * 95) % 1 - 0.5) + 0.12)
        base = base - 0.0013 * smooth(0.16, 0.08, trace)
    b.add(base.astype(F), COPPER)
    die = np.maximum(np.abs(skull - 0.008) - 0.0055, np.maximum(np.abs(q[:, 1]) - 0.0130, np.maximum(np.abs(q[:, 2] + 0.010) - 0.0150, 0.015 - x)))
    b.add(die.astype(F), MECH)
    for k in range(5):
        a = -0.6 + k * 0.75
        c = np.array([0.050 + 0.004 * np.sin(k), 1.800 + 0.036 * np.sin(a), 0.052 + 0.044 * np.cos(a)])
        n = (c - np.array([0, 1.752, 0.034])) / v(0.0765, 0.09, 0.098) ** 2
        n /= np.linalg.norm(n)
        c = np.array([0, 1.752, 0.034]) + (c - np.array([0, 1.752, 0.034])) / np.linalg.norm((c - np.array([0, 1.752, 0.034])) / v(0.0765, 0.09, 0.098))
        b.add(capsule(P, c - n * 0.004, c + n * 0.007, 0.0034, 0.0026).astype(F), METAL)
    # Olho esquerdo: anel de metal e lente funda.
    cup = tube(P, (EYE[0], EYE[1], EYE[2] - 0.020), (EYE[0] + 0.001, EYE[1], EYE[2] + 0.022), 0.0205, 0.0180, 0.002)
    cup = smax(cup, -tube(P, (EYE[0], EYE[1], EYE[2] + 0.010), (EYE[0], EYE[1], EYE[2] + 0.05), 0.0128), 0.001)
    b.add(cup.astype(F), MECH)
    b.add(ring(P, (EYE[0] + 0.001, EYE[1], EYE[2] + 0.021), 'z', 0.0158, 0.0024).astype(F), METAL)
    b.add(cabo(P, [(0.048, 1.728, 0.115), (0.074, 1.742, 0.090), (0.080, 1.775, 0.070), (0.068, 1.800, 0.052)], 0.0042).astype(F), CABLE)
    _cabos_da_nuca(b, P)
    return b.done()


def cabeca_visor(P, detail):
    """Óculos de realidade virtual que derreteram no rosto: não saem mais."""
    b, skull, form = _rosto(P, detail, False)
    M = mirror(P)
    x, y, z = M.T
    case = box(P, (0, 1.735, 0.128), (0.080, 0.038, 0.034), 0.016)
    case = smax(case, -box(P, (0, 1.690, 0.150), (0.017, 0.016, 0.05), 0.008), 0.006)
    if detail:
        case = case + 0.0022 * (fbm(P, 38, 3, 8) - 0.5) + 0.0018 * smooth(0.0016, 0.0004, np.abs(z - 0.136))
    slot = box(P, (0, 1.737, 0.164), (0.064, 0.0125, 0.010), 0.005)
    b.add(case.astype(F), SHELL, 0.004)
    b.cut(slot.astype(F), 0.001, LENS)
    # Plástico escorrido pela bochecha.
    for px, down, r in ((0.058, 1.655, 0.0075), (-0.046, 1.668, 0.0065), (-0.066, 1.640, 0.0060)):
        b.add(capsule(P, (px, 1.705, 0.118 - abs(px) * 0.25), (px * 1.02, down, 0.108 - abs(px) * 0.42), r, r * 0.8).astype(F), SHELL, 0.010)
    strap = np.maximum(np.maximum(np.abs(form - 0.012) - 0.0035, np.abs(y - 1.742) - 0.0140), z - 0.105)
    b.add(strap.astype(F), RAG)
    cup = tube(M, (0.072, 1.728, 0.028), (0.096, 1.728, 0.028), 0.0270, 0.0230, 0.004)
    b.add(cup.astype(F), MECH)
    b.add(ring(M, (0.096, 1.728, 0.028), 'x', 0.0150, 0.0030).astype(F), COPPER)
    b.add(capsule(P, (-0.094, 1.745, 0.020), (-0.112, 1.885, -0.010), 0.0036, 0.0020).astype(F), METAL)
    b.add(cabo(P, [(0.070, 1.768, 0.130), (0.090, 1.800, 0.070), (0.060, 1.838, 0.000), (0.020, 1.800, -0.062)], 0.0058).astype(F), CABLE)
    _queixo(b, P, form, detail)
    _cabos_da_nuca(b, P)
    return b.done()


def _perto_do_metal(P):
    """0..1: quanto a pele está encostada na sucata (inflamada e com veia preta)."""
    x, y = P[:, 0], P[:, 1]
    spots = [(sphere(P, (0.095, 1.350, 0.11), 0.095), 0.10), (sphere(P, (0.262, 1.434, 0.057), 0.050), 0.07), (np.abs(x) - 0.03 + 9.0 * (P[:, 2] > -0.02) + 9.0 * (y < 1.0), 0.07),
             (sphere(P, (0.056, 1.800, 0.055), 0.036), 0.05), (sphere(P, EYE, 0.020), 0.035), (sphere(P, (-0.035, 1.640, 0.07), 0.045), 0.03), (sphere(P, (0, 1.735, 0.13), 0.052), 0.045)]
    near = np.zeros(len(P), F)
    for d, reach in spots:
        near = np.maximum(near, smooth(reach, 0.0, d))
    return near


def paint(P, N, mat, ao, curv):
    color, rough, metal = _paint(P, N, np.where(mat > 12, SHIRT, mat).astype(np.int8), ao, curv)
    table = {
        IRON: ('ferro', (0.105, 0.098, 0.090), (0.290, 0.275, 0.255), {'ferrugem': 0.95}),
        MECH: ('ferro', (0.020, 0.020, 0.021), (0.095, 0.092, 0.088), {'ferrugem': 0.40}),
        CABLE: ('borracha', (0.010, 0.010, 0.011), (0.048, 0.044, 0.042), {'sujeira': 0.5}),
        COPPER: ('ferro', (0.210, 0.090, 0.035), (0.430, 0.210, 0.085), {'ferrugem': 0.30}),
        LENS: ('vidro', (0.050, 0.004, 0.003), (0.140, 0.010, 0.006), {'sujeira': 0.2}),
        SHELL: ('plastico', (0.030, 0.030, 0.032), (0.090, 0.088, 0.086), {'sujeira': 0.6}),
        RAG: ('pano', (0.150, 0.140, 0.120), (0.330, 0.310, 0.265), {}),
    }
    c, r, k = pintar(P, N, mat, ao, curv, table, 0.30, 0.0)
    own = mat > 12
    color[own], rough[own], metal[own] = c[own], r[own], k[own]
    x, y, z = P.T
    # Pele sem sangue: cinza esverdeada, roxa no fundo, veia preta saindo do metal.
    grey = color @ v(0.30, 0.55, 0.15)
    pale = mix(color, grey[:, None] * v(1.08, 1.10, 0.96), 0.80) * 0.60
    blotch = smooth(0.50, 0.70, fbm(P, 13, 4, 77))
    pale = mix(pale, pale * v(0.72, 0.58, 0.66), blotch * 0.75)
    near = _perto_do_metal(P)
    warp = P + (np.stack([noise(P, 18, s) for s in (91, 92, 93)], 1) - 0.5) * 0.05
    scale = 34 if (y > 1.55).mean() < 0.6 else 60
    vein = np.minimum(np.abs(noise(warp, scale, 81) - 0.5), np.abs(noise(warp, scale * 1.9, 83) - 0.5) * 1.6)
    pale = mix(pale, v(0.105, 0.030, 0.032), smooth(0.60, 1.0, near) * 0.50)
    pale = mix(pale, v(0.030, 0.018, 0.028), smooth(0.040, 0.012, vein) * (0.16 + 0.75 * smooth(0.0, 0.5, near)))
    s = mat == SKIN
    color[s] = pale[s]
    rough[s] = np.clip(rough[s] - 0.06, 0.35, 0.9)
    color[mat == PANTS] = color[mat == PANTS] * v(0.50, 0.55, 0.66)
    color[mat == LEATHER] = color[mat == LEATHER] * 0.75
    # Olho leitoso, sem cor.
    color[mat == EYE_MAT] = mix(color, v(0.40, 0.36, 0.33), 0.72)[mat == EYE_MAT]
    # Mancha escura escorrida na camisa, embaixo da chapa e na barra.
    stain = smooth(0.40, 0.72, 0.6 * noise(P, (26, 5, 26), 57) + 0.4 * fbm(P, 18, 3, 58) + 0.10 * near)
    rag = mat == RAG
    color[rag] = mix(color, v(0.075, 0.034, 0.024), stain * 0.80)[rag]
    # Queimado em volta do chip e da tomada.
    burn = np.maximum(smooth(0.060, 0.015, sphere(P, CHIP, 0.018)), smooth(0.040, 0.0, sphere(P, PORT, 0.034))) * (mat != LENS)
    color = mix(color, v(0.012, 0.010, 0.010), burn * 0.55 * (0.4 + 0.9 * fbm(P, 60, 3, 7)))
    road = np.clip(0.26 * smooth(0.40, 0.03, y) * (0.45 + 1.1 * fbm(P, 22, 4, 31)), 0, 0.4) * (mat != SOLE)
    return mix(color, AREIA * 0.8, road), np.clip(rough + 0.3 * road, 0.1, 0.98), metal * (1 - 0.7 * road)
