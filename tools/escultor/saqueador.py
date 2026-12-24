"""Saqueadores da estrada: as gangues que vivem do que sobrou (couro gasto, pano contra a poeira, pneu e
chapa por armadura). Dois corpos e três cabeças que se combinam, no mesmo esqueleto do herói (ver
pessoa.py): braços abertos, frente +Z."""
import numpy as np
from formas import *
from materiais import AREIA, pintar
from pessoa import LEATHER, METAL, SHIRT, SKIN, WRAP, _folds, cabeca, maos, pernas
from pessoa import paint as _paint

CLOTH, SCARF, TYRE, PLATE, SIGN, LENS, FRAME, BRASS, HIDE = range(13, 22)


def _torso(P, M):
    torso = loft(P, [(0.96, 0, 0.038, 0.148, 0.100), (1.06, 0, 0.042, 0.144, 0.099), (1.18, 0, 0.044, 0.156, 0.107), (1.30, 0, 0.046, 0.176, 0.120),
                     (1.39, 0, 0.042, 0.174, 0.112), (1.46, 0, 0.034, 0.124, 0.085), (1.515, 0, 0.030, 0.070, 0.066)], axis=1, r=0.090, cap=0.01)
    torso = smin(torso, capsule(M, (0.035, 1.500, 0.024), (0.150, 1.446, 0.050), 0.046, 0.052), 0.035)
    return smin(torso, ellipsoid(M, (0.072, 1.335, 0.112), (0.084, 0.064, 0.046)), 0.03)


def _belt(b, P, waist, wide=0.026):
    y = P[:, 1]
    b.add((np.maximum(np.abs(waist - 0.009) - 0.008, np.abs(y - 0.985) - wide)).astype(F), LEATHER)
    b.add((ring(P, (0, 0.985, 0.166), 'z', 0.026, 0.0055)).astype(F), METAL)


def _strap(P, over, a, b_, wide=0.020, lift=0.008):
    """Tira de couro que acompanha a superfície `over`, passando pelos pontos a e b (x, y)."""
    d = np.subtract(b_, a) / np.hypot(*np.subtract(b_, a))
    across = np.abs((P[:, 0] - a[0]) * -d[1] + (P[:, 1] - a[1]) * d[0]) - wide
    return np.maximum(np.abs(over - lift) - 0.0055, across)


def corpo_couro(P, detail):
    """O da pancada: colete de couro sem manga, braço de fora, ombreira de pneu e placa de trânsito no peito."""
    M = mirror(P)
    x, y, z = M.T
    side = P[:, 0]
    b = Build(P)
    waist = pernas(b, P, detail)
    torso = _torso(P, M)
    b.add((torso - 0.004 * _folds(P, (13, 11, 13), 12) * smooth(1.35, 1.10, y)).astype(F), SHIRT)
    # Braço de fora, com volume de quem vive de bater.
    arm = capsule(M, (0.150, 1.4321, 0.058), (0.3344, 1.4321, 0.056), 0.060, 0.045)
    arm = smin(arm, ellipsoid(M, (0.170, 1.440, 0.058), (0.072, 0.062, 0.062)), 0.02)
    arm = smin(arm, ellipsoid(M, (0.250, 1.436, 0.072), (0.066, 0.040, 0.042)), 0.02)
    b.add(arm.astype(F), SKIN, 0.004)
    # Colete: aberto na frente, cava larga, barra gasta.
    vest = torso - 0.020 - 0.010 * smooth(1.05, 0.90, y) - 0.005 * _folds(P, (9, 13, 9), 19)
    low = loft(P, [(0.880, 0, 0.034, 0.186, 0.134), (0.96, 0, 0.036, 0.176, 0.126), (1.06, 0, 0.042, 0.168, 0.120)], axis=1, r=0.10, cap=0.004)
    vest = smin(np.maximum(vest, 0.98 - y), low - 0.004 * _folds(P, (14, 6, 14), 23), 0.02)
    vest = np.maximum(vest, 0.895 + 0.030 * noise(P, (30, 1, 30), 7) - y)
    armhole = np.hypot((y - 1.415) / 1.25, z - 0.052) - 0.082
    vest = smax(vest, -np.maximum(armhole, 0.135 - x), 0.006)
    vest = np.maximum(vest, x - 0.200)
    opening = np.maximum(np.abs(side + 0.010 * np.sin(y * 7)) - (0.022 + 0.075 * smooth(1.18, 1.47, y) + 0.030 * smooth(1.0, 0.90, y)), 0.045 - z)
    vest = smax(vest, -opening, 0.005)
    if detail:
        vest = vest - (_folds(P, (46, 46, 46), 5) - 0.5) * 0.0024
        seam = np.minimum(np.abs(np.abs(side) - 0.120 - 0.02 * np.sin(y * 6)), np.abs(y - 1.225 + 0.2 * np.abs(z - 0.04)))
        vest = vest + 0.0024 * smooth(0.0035, 0.001, seam) - 0.0009 * smooth(0.002, 0.0, np.abs(seam - 0.007)) * (np.abs((y * 90 + x * 90) % 1 - 0.5) < 0.3)
    b.add(vest.astype(F), LEATHER)
    # Tiras cruzadas com argola no peito.
    for a, c in (((-0.150, 1.455), (0.120, 1.02)), ((0.150, 1.455), (-0.120, 1.02))):
        b.add(np.maximum(np.maximum(_strap(P, vest, a, c, 0.021, 0.013), np.abs(side) - 0.170), np.maximum(1.0 - y, y - 1.47)).astype(F), HIDE)
    # Placa de trânsito dobrada no peito, presa com rebite.
    sheet = np.abs(ellipsoid(P, (0.058, 1.318, 0.030), (0.158, 0.205, 0.186))) - 0.0040
    q = rot(P, (0.066, 1.325, 0.10), 'z', 14)
    edge = np.maximum(np.abs(q[:, 0]) - 0.074, np.abs(q[:, 1]) - 0.078) + 0.010 * (noise(P, (24, 24, 1), 5) - 0.5)
    plate = smax(np.maximum(sheet, 0.12 - z), edge, 0.004)
    if detail:
        plate = plate + 0.0022 * (fbm(P, 26, 3, 8) - 0.5)
    b.add(plate.astype(F), SIGN)
    for u, w in ((-0.060, -0.064), (0.060, -0.064), (-0.060, 0.064), (0.060, 0.064)):
        at = np.maximum(np.hypot(q[:, 0] - u, q[:, 1] - w) - 0.0062, np.maximum(np.abs(sheet) - 0.0060, 0.10 - z))
        b.add(at.astype(F), METAL, 0.002)
    # Ombreira de pneu no braço esquerdo: três gomos com os sulcos e pregos para fora.
    radial = np.hypot(y - 1.432, z - 0.058)
    turn = np.degrees(np.arctan2(z - 0.058, y - 1.432))
    for k, (start, end, r) in enumerate(((0.112, 0.205, 0.118), (0.186, 0.262, 0.104), (0.246, 0.318, 0.090))):
        lift = r + 0.016 * smooth(end, start, side)
        lame = np.maximum(np.abs(radial - lift) - 0.0105, np.maximum(start - side, side - end))
        lame = np.maximum(lame, (np.abs(turn + 4) - 92) * 0.0016)
        groove = np.minimum(np.abs((turn / 17 + side * 14) % 1 - 0.5) * 0.030, np.abs(side - (start + end) / 2))
        lame = lame + 0.0060 * smooth(0.0040, 0.0010, groove) * (radial > lift)
        b.add(lame.astype(F), TYRE)
        for angle in (-52, -8, 38) if k < 2 else ():
            t = np.radians(angle)
            way = np.array([0.10, np.cos(t), np.sin(t)])
            base = np.array([(start + end) / 2 + 0.012, 1.432 + np.cos(t) * r, 0.058 + np.sin(t) * r])
            b.add(capsule(P, base, base + way * 0.060, 0.0075, 0.0014).astype(F), METAL, 0.002)
    # Chapa de lata amarrada no antebraço direito.
    fore = capsule(M, (0.36, 1.4321, 0.058), (0.57, 1.4321, 0.0855), 0.044, 0.0275)
    guard = np.maximum(np.abs(fore - 0.013) - 0.0035, np.maximum(np.abs(x - 0.445) - 0.070, 1.424 - y))
    b.add(np.where(side < 0, guard, 1.0).astype(F), PLATE)
    for at in (0.400, 0.492):
        band = np.maximum(np.abs(fore - 0.0185) - 0.004, np.abs(x - at) - 0.009)
        b.add(np.where(side < 0, band, 1.0).astype(F), LEATHER)
    _belt(b, P, waist, 0.032)
    # Trapo pendurado no cinto e joelheira de lata.
    rag = box(rot(P, (-0.095, 0.815, 0.158), 'z', -4), (0, 0, 0), (0.060, 0.155, 0.009), 0.007) - 0.010 * _folds(P, (30, 4, 8), 41)
    b.add(np.maximum(rag, 0.690 + 0.05 * noise(P, (40, 1, 1), 9) - y).astype(F), SCARF)
    pouch = box(rot(P, (0.190, 0.925, 0.070), 'z', 5), (0, 0, 0), (0.034, 0.058, 0.060), 0.016)
    b.add(pouch.astype(F), LEATHER)
    knee = np.maximum(np.abs(ellipsoid(M, (0.1206, 0.545, 0.075), (0.082, 0.098, 0.088))) - 0.0045, np.maximum(0.108 - z, np.abs(x - 0.1206) - 0.062))
    b.add(np.where(side > 0, knee, 1.0).astype(F), PLATE)
    b.add(np.where(side > 0, np.maximum(np.abs(np.hypot(x - 0.1206, z - 0.080) - 0.084) - 0.005, np.abs(y - 0.548) - 0.010), 1.0).astype(F), HIDE)
    # Gola de pano.
    neck = np.hypot(side / 1.05, z - 0.036)
    scarf = np.hypot(neck - 0.080, (y - 1.500 - 0.06 * (0.04 - z)) * 0.72) - 0.030
    b.add((scarf - 0.007 * np.sin(np.arctan2(z - 0.036, side) * 3 + y * 60) - 0.008 * _folds(P, (16, 30, 16), 37)).astype(F), SCARF)
    maos(b, P, detail)
    return b.done()


def corpo_casaco(P, detail):
    """O que atira: casaco comprido de lona, manto rasgado nos ombros e bandoleira."""
    M = mirror(P)
    x, y, z = M.T
    side = P[:, 0]
    b = Build(P)
    waist = pernas(b, P, detail)
    torso = _torso(P, M)
    b.add((torso - 0.004 * _folds(P, (13, 11, 13), 12)).astype(F), SHIRT)
    sleeve = capsule(M, (0.140, 1.426, 0.056), (0.335, 1.4321, 0.0555), 0.073, 0.060)
    sleeve = smin(sleeve, tube(M, (0.320, 1.4321, 0.0555), (0.505, 1.4321, 0.076), 0.060, 0.050, 0.01), 0.02)
    coat = torso - 0.023
    # As abas seguem cada perna: abertas na frente e rachadas atrás.
    tail = loft(P, [(0.560, 0, 0.040, 0.250, 0.190), (0.70, 0, 0.040, 0.232, 0.172), (0.86, 0, 0.036, 0.204, 0.150), (1.00, 0, 0.040, 0.176, 0.126), (1.10, 0, 0.042, 0.168, 0.121)], axis=1, r=0.120, cap=0.004)
    tail = tail - 0.016 * _folds(P, (10, 2.2, 10), 27) * smooth(1.02, 0.75, y)
    inner = tail + 0.013
    coat = smin(np.maximum(coat, 0.98 - y), tail, 0.02)
    coat = smin(coat, sleeve, 0.040)
    bend = smooth(0.10, 0.0, np.abs(x - 0.335)) * smooth(1.33, 1.38, y)
    coat = coat - 0.012 * _folds(P, (24, 9, 9), 17) * bend - 0.007 * _folds(P, (9, 17, 9), 19) * (1 - bend)
    front = np.maximum(np.abs(side) - (0.018 + 0.080 * smooth(1.16, 1.47, y) + 0.085 * smooth(1.00, 0.60, y)), 0.045 - z)
    back = np.maximum(np.abs(side) - 0.050 * smooth(0.90, 0.58, y), np.maximum(z - 0.03, y - 0.90))
    coat = smax(smax(coat, -front, 0.006), -back, 0.006)
    coat = np.where(y < 0.975, np.maximum(coat, -inner), coat)
    coat = np.maximum(coat, 0.570 + 0.060 * noise(P, (26, 1, 26), 7) - y)
    if detail:
        coat = coat - (noise(P, 460, 6) - 0.5) * 0.0010 - (_folds(P, (38, 38, 38), 23) - 0.5) * 0.0020
        coat = coat + 0.0026 * smooth(0.0035, 0.001, np.where(y > 1.36, np.abs(x - 0.172), 1.0))
    b.add(coat.astype(F), CLOTH)
    # Manto de pano grosso, rasgado na barra.
    shoulder = smin(torso, capsule(M, (0.09, 1.462, 0.046), (0.215, 1.438, 0.056), 0.064, 0.066), 0.04)
    cape = shoulder - 0.034 - 0.014 * _folds(P, (11, 5, 11), 31) * smooth(1.46, 1.30, y)
    hem = 1.255 + 0.055 * noise(P, (22, 1, 22), 3) - 0.10 * smooth(0.09, 0.0, x) * (z > 0.04) + 0.45 * np.maximum(x - 0.175, 0)
    cape = np.maximum(np.maximum(cape, -(shoulder - 0.020)), np.maximum(hem - y, x - 0.268))
    if detail:
        cape = cape - (noise(P, 330, 6) - 0.5) * 0.0018
    b.add(cape.astype(F), SCARF)
    # Bandoleira com cartuchos por cima do manto.
    over = np.minimum(coat, cape)
    a, c = (0.135, 1.455), (-0.150, 1.035)
    belt = np.maximum(np.maximum(_strap(P, np.minimum(shoulder - 0.030 * smooth(1.18, 1.26, y), coat), a, c, 0.023, 0.012), 0.02 - z), np.maximum(1.01 - y, np.abs(side) - 0.165))
    b.add(belt.astype(F), HIDE)
    u = np.subtract(c, a) / np.hypot(*np.subtract(c, a))
    along, wide = (side - a[0]) * u[0] + (y - a[1]) * u[1], (side - a[0]) * -u[1] + (y - a[1]) * u[0]
    near = np.abs(((along / 0.0215) % 1) - 0.5) * 0.0215
    round_ = np.hypot(near, belt + 0.002) - 0.0078
    shells = np.maximum(np.maximum(round_, np.abs(wide) - 0.030), np.maximum(np.abs(along - 0.25) - 0.17, 0.05 - z))
    b.add(shells.astype(F), BRASS)
    _belt(b, P, waist)
    for at, tilt in ((-0.200, -5), (0.198, 5)):
        b.add(box(rot(P, (at, 0.930, 0.085), 'z', tilt), (0, 0, 0), (0.034, 0.062, 0.058), 0.016).astype(F), LEATHER)
    # Caneleira de pneu e gola alta de trapo.
    shin = np.maximum(np.abs(np.hypot(x - 0.1206, z - 0.052) - 0.084) - 0.007, np.maximum(np.abs(y - 0.365) - 0.085, 0.045 - z))
    groove = np.minimum(np.abs((y * 24 + np.abs(x - 0.1206) * 9) % 1 - 0.5) * 0.040, 1.0)
    b.add((shin + 0.005 * smooth(0.0045, 0.0010, groove)).astype(F), TYRE)
    neck = np.hypot(side / 1.05, z - 0.036)
    scarf = np.hypot(neck - 0.084, (y - 1.512 - 0.06 * (0.04 - z)) * 0.60) - 0.033
    b.add((scarf - 0.007 * np.sin(np.arctan2(z - 0.036, side) * 2 + y * 70) - 0.009 * _folds(P, (16, 30, 16), 37)).astype(F), SCARF)
    maos(b, P, detail)
    return b.done()


# --- Cabeças ----------------------------------------------------------------------------------

def _head(P, detail):
    b = Build(P)
    b.d, b.m = cabeca(P, detail)
    skull = ellipsoid(P, (0, 1.752, 0.034), (0.0765, 0.090, 0.098))
    form = smin(skull, ellipsoid(P, (0, 1.690, 0.066), (0.0620, 0.085, 0.072)), 0.035)
    form = smin(form, capsule(mirror(P), (0.0475, 1.672, 0.038), (0.0145, 1.624, 0.110), 0.0150, 0.0155), 0.035)
    return b, skull, form


def _bald(b, P, form):
    """Some com o cabelo que ficaria por fora do pano."""
    hair = (b.m == 10) & (P[:, 1] > 1.70)
    b.d = np.where(hair, np.maximum(form - 0.004, b.d), b.d).astype(F)


def _veil(b, P, form, detail):
    """Lenço no rosto, do osso do nariz até o pescoço, amarrado atrás."""
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    face = smin(form - 0.013, ellipsoid(P, (0, 1.684, 0.132), (0.026, 0.034, 0.036)), 0.022)
    neck = loft(P, [(1.470, 0, 0.034, 0.088, 0.088), (1.54, 0, 0.034, 0.076, 0.076), (1.615, 0, 0.045, 0.070, 0.078)], axis=1, r=0.07, cap=0.004)
    veil = smin(face, neck, 0.030)
    top = 1.712 - 0.010 * smooth(0.012, 0.045, x) + 0.012 * smooth(0.06, -0.05, z)
    veil = np.maximum(np.maximum(veil, y - top), 1.485 - y)
    warp = noise(P, 14, 5) * 9 + noise(P, 30, 15) * 4
    fold = np.sin((y + 0.40 * (0.05 - z) - 0.30 * np.sqrt(x * x + 0.0004) + 0.25 * P[:, 0]) * 170 + warp)
    veil = veil - 0.0022 * fold * smooth(0.0, -0.02, y - top) - 0.0060 * _folds(P, (18, 30, 18), 9)
    knot = smin(sphere(P, (0, 1.682, -0.072), 0.019), np.maximum(capsule(P, (0.006, 1.675, -0.066), (0.030, 1.560, -0.080), 0.013, 0.030), np.abs(z + 0.071 + 0.12 * (1.64 - y)) - 0.006), 0.008)
    veil = smin(veil, knot - 0.003 * _folds(P, (50, 20, 50), 3), 0.008)
    if detail:
        veil = veil - (noise(P, (900, 900, 900), 4) - 0.5) * 0.0007
    b.add(veil.astype(F), SCARF)


def _goggles(b, P, form, y0, z0, tilt=0.0, lift=0.013):
    """Óculos de solda: dois copos de lata, lente escura e tira de couro."""
    M = mirror(rot(P, (0, y0, z0), 'x', tilt))
    x, y, z = M.T
    cup = tube(M, (0.0335, 0, -0.030), (0.0350, 0, 0.022), 0.0265, 0.0255, 0.003)
    cup = smax(cup, -tube(M, (0.0345, 0, 0.012), (0.0345, 0, 0.060), 0.0205, 0.0205), 0.001)
    rim = ring(M, (0.0349, 0, 0.020), 'z', 0.0236, 0.0034)
    b.add(smin(cup, box(M, (0, 0.002, 0.006), (0.013, 0.0055, 0.006), 0.003), 0.004).astype(F), FRAME)
    b.add(rim.astype(F), METAL, 0.001)
    b.add(np.maximum(sphere(M, (0.0345, 0, -0.026), 0.0400), np.hypot(x - 0.0345, y) - 0.0212).astype(F), LENS)
    level = y0 + 0.10 * (0.09 - P[:, 2]) * 0.3
    band = np.maximum(np.maximum(np.abs(form - lift) - 0.0035, np.abs(P[:, 1] - level) - 0.0125), P[:, 2] - z0 + 0.004)
    b.add(band.astype(F), HIDE)


def cabeca_oculos(P, detail):
    """Lenço, óculos de solda e o cabelo empoeirado de fora."""
    b, _skull, form = _head(P, detail)
    _veil(b, P, form, detail)
    _goggles(b, P, form, 1.7290, 0.130, 0, 0.016)
    return b.done()


def cabeca_turbante(P, detail):
    """Pano enrolado na cabeça toda; só os olhos de fora, e os óculos na testa."""
    b, skull, form = _head(P, detail)
    _bald(b, P, form)
    _veil(b, P, form, detail)
    x, y, z = P.T
    wrap = smin(ellipsoid(P, (0, 1.775, 0.026), (0.104, 0.088, 0.122)), skull - 0.012, 0.02)
    turn = np.arctan2(x, z - 0.03)
    layers = (y + 0.030 * np.sin(turn) + 0.012 * np.sin(turn * 2 + 1)) * 44
    ridge = np.abs((layers % 1) - 0.5) * 2
    wrap = wrap + 0.0075 * smooth(0.55, 1.0, ridge) - 0.0040 * _folds(P, (24, 40, 24), 13)
    brow = 1.760 - 0.30 * np.maximum(0.10 - z, 0) + 0.004 * np.sin(x * 60)
    wrap = np.maximum(wrap, np.maximum(brow, 1.690) - y)
    if detail:
        wrap = wrap - (noise(P, 900, 4) - 0.5) * 0.0007
    b.add(wrap.astype(F), CLOTH)
    loose = box(rot(P, (0.050, 1.660, -0.080), 'z', 6), (0, 0, 0), (0.030, 0.100, 0.008), 0.006) - 0.008 * _folds(P, (40, 8, 10), 19)
    b.add(loose.astype(F), CLOTH, 0.012)
    _goggles(b, P, wrap, 1.802, 0.132, -16, 0.004)
    return b.done()


def cabeca_mascara(P, detail):
    """Touca de couro e máscara de chapa soldada, com fresta nos olhos e pregos na crista."""
    b, skull, form = _head(P, detail)
    _bald(b, P, form)
    M = mirror(P)
    x, y, z = M.T
    hood = smin(form - 0.014, skull - 0.015, 0.01)
    neck = loft(P, [(1.480, 0, 0.030, 0.082, 0.080), (1.56, 0, 0.026, 0.070, 0.070), (1.64, 0, 0.034, 0.070, 0.076)], axis=1, r=0.07, cap=0.004)
    hood = np.maximum(smin(hood, neck, 0.03) - 0.003 * _folds(P, (26, 18, 26), 7), 1.490 - y)
    window = np.maximum(np.hypot(x / 0.056, (y - 1.700) / 0.082) - 1, (0.06 - z) * 12) * 0.05
    hood = smax(hood, -window, 0.004)
    if detail:
        hood = hood - (_folds(P, (70, 70, 70), 5) - 0.5) * 0.0014
        hood = hood + 0.0022 * smooth(0.0030, 0.0008, np.abs(x - 0.0002) + 1.0 * (y < 1.72))
    b.add(hood.astype(F), HIDE)
    # Chapa: quatro pedaços soldados, cada um num ângulo.
    shell = ellipsoid(P, (0, 1.700, 0.052), (0.079, 0.122, 0.118))
    beak = ellipsoid(P, (0, 1.668, 0.120), (0.034, 0.062, 0.056))
    outer = smin(shell, beak, 0.020)
    step = 0.0030 * ((P[:, 0] > 0.004).astype(F) - 0.5) + 0.0035 * ((y > 1.752).astype(F) - 0.5)
    face = np.maximum(np.abs(outer + step) - 0.0036, np.maximum(0.066 - z, np.maximum(1.592 + 0.10 * x - y, y - 1.806 + 0.25 * x)))
    slit = np.maximum(np.abs(y - 1.7265 + 0.10 * (x - 0.03)) - 0.0082, np.abs(x - 0.0345) - 0.0225)
    grill = np.maximum(np.abs(np.abs(P[:, 0]) - np.round(np.abs(P[:, 0]) / 0.0115) * 0.0115) - 0.0025, np.maximum(np.abs(y - 1.6480) - 0.0200, x - 0.029))
    face = np.maximum(face, -np.minimum(slit, grill))
    b.add(face.astype(F), PLATE)
    weld = np.minimum(np.abs(P[:, 0] - 0.004) + 1.0 * (np.abs(y - 1.70) > 0.105) + 1.0 * ((y < 1.671) & (y > 1.625)), np.abs(y - 1.752) + 1.0 * (x > 0.062))
    bead = np.maximum(np.abs(outer) - 0.0062, np.maximum(weld - 0.0032 - 0.0014 * np.sin((y + P[:, 0]) * 900), 0.075 - z))
    b.add(bead.astype(F), METAL)
    for cx, cy in ((0.055, 1.770), (0.057, 1.690), (0.043, 1.625)):
        b.add(np.maximum(np.hypot(x - cx, y - cy) - 0.0052, np.maximum(np.abs(outer) - 0.0085, 0.07 - z)).astype(F), METAL)
    strap = np.maximum(np.maximum(np.abs(hood - 0.003) - 0.003, np.abs(y - 1.722) - 0.011), z - 0.075)
    b.add(strap.astype(F), LEATHER)
    for t in (-38, -14, 10, 34, 56):
        a = np.radians(t)
        way = np.array([0, np.cos(a), np.sin(a)])
        base = np.array([0, 1.752, 0.034]) + way * np.array([0, 0.100, 0.108])
        b.add(capsule(P, base, base + way * 0.040, 0.0062, 0.0012).astype(F), METAL, 0.003)
    return b.done()


def paint(P, N, mat, ao, curv):
    color, rough, metal = _paint(P, N, np.where(mat > 12, SHIRT, mat).astype(np.int8), ao, curv)
    table = {
        CLOTH: ('pano', (0.060, 0.050, 0.036), (0.150, 0.122, 0.084), {}),
        SCARF: ('pano', (0.085, 0.043, 0.027), (0.215, 0.115, 0.068), {}),
        TYRE: ('borracha', (0.018, 0.017, 0.016), (0.075, 0.070, 0.064), {'sujeira': 0.8}),
        PLATE: ('ferro', (0.110, 0.105, 0.098), (0.300, 0.285, 0.265), {'ferrugem': 0.75}),
        SIGN: ('tinta', (0.420, 0.235, 0.025), (0.560, 0.330, 0.045), {'ferrugem': 0.75}),
        LENS: ('vidro', (0.010, 0.012, 0.012), (0.045, 0.040, 0.028), {'sujeira': 0.5}),
        FRAME: ('ferro', (0.050, 0.045, 0.040), (0.170, 0.150, 0.125), {'ferrugem': 0.5}),
        BRASS: ('ferro', (0.260, 0.150, 0.045), (0.480, 0.310, 0.110), {'ferrugem': 0.15}),
        HIDE: ('plastico', (0.018, 0.013, 0.010), (0.070, 0.047, 0.032), {'sujeira': 0.6}),
    }
    c, r, k = pintar(P, N, mat, ao, curv, table, 0.30, 0.0)
    # Couro do colete: preto de graxa, marrom onde gastou.
    dark = (mat == LEATHER) & (P[:, 1] > 0.60)
    color[dark] = color[dark] * v(0.50, 0.46, 0.44)
    color[mat == 2] = color[mat == 2] * v(0.62, 0.58, 0.54)
    own = mat > 12
    color[own], rough[own], metal[own] = c[own], r[own], k[own]
    # Placa de trânsito: faixa preta na diagonal, já meio apagada.
    q = rot(P, (0.066, 1.325, 0.10), 'z', 14)
    stripe = (mat == SIGN) & (((q[:, 0] + q[:, 1]) / 0.052 % 1) < 0.42) & (rough < 0.72)
    color[stripe] = color[stripe] * 0.12
    # Poeira da estrada em tudo, mais na bota e no que fica virado para cima.
    grain = fbm(P, 22, 4, 31)
    road = np.clip((0.05 + 0.34 * smooth(0.55, 0.03, P[:, 1]) + 0.14 * smooth(0.3, 0.9, N[:, 1])) * (0.45 + 1.1 * grain), 0, 0.62)
    road = np.where(mat == LENS, road * 0.35, np.where(mat == 11, 0, road))
    return mix(color, AREIA * 1.15, road), np.clip(rough + 0.3 * road, 0.1, 0.98), metal * (1 - 0.7 * road)
