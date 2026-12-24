"""O que toda fachada da Cidade Baixa tem: parede rebocada sobre tijolo, janela de ferro, ar, grade."""
import numpy as np
from formas import *
from materiais import pintar
from tijolo import fiada, JOINT, LONG

BRICK, MORTAR, PLASTER, TRIM, FRAME, GLASS, METAL, WOOD, DARK, CLOTH = range(10)
WIDE = 8.0
SEAM = LONG * 36 / 8.0


def volta(P, tall=1.0):
    """A parede enrolada num cilindro de 8 m de volta: ruído feito aqui emenda dos lados."""
    turn = P[:, 0] * (2 * np.pi / WIDE)
    ray = F(WIDE / (2 * np.pi))
    return np.stack([ray * np.cos(turn), P[:, 1] * tall, ray * np.sin(turn)], 1).astype(F)


def parede(b, P, detail, stay_level=0.0, seed=0):
    """Plano z=0: reboco com falhas de tijolo. As falhas emendam a cada 8 m."""
    x, y, z = P.T
    wall = z.copy()
    d, name = fiada(x, y)
    joint = smooth(JOINT + 0.004, JOINT - 0.001, d)
    brick = wall + 0.016 + 0.008 * joint + 0.004 * name
    F3 = volta(P)
    stay = fbm(F3, 1.1, 5, 3 + seed) - 0.41 - stay_level
    coat = wall + 0.036 * smooth(0.010, -0.010, stay)
    if detail:
        coat = coat + (fbm(F3, 7, 5, 9) - 0.5) * 0.014
        crack = np.abs(fbm(F3, 1.6, 3, 21) - 0.5)
        coat = coat + 0.005 * smooth(0.006, 0.001, crack)
    b.add(coat.astype(F), PLASTER)
    b.add(brick.astype(F), BRICK)
    b.m = np.where((b.m == BRICK) & (joint > 0.5), MORTAR, b.m).astype(np.int8)


def janela(b, P, detail, cx, cy, half, kind, seed=0):
    """kind: 'vidro' (caixilho de ferro), 'quebrada', 'tapume', 'cega' (bloco) ou 'persiana'."""
    x, y, z = P.T
    w, h = half
    near = np.maximum(np.abs(x - cx) - w, np.abs(y - cy) - h) < 0.5
    if not near.any():
        return
    b.cut(box(P, (cx, cy, 0), (w, h, 0.24), 0.004), 0.004, PLASTER)
    b.add(box(P, (cx, cy - h - 0.035, 0.03), (w + 0.09, 0.040, 0.085), 0.010), TRIM)
    b.add(box(P, (cx, cy + h + 0.06, 0.0), (w + 0.07, 0.065, 0.030), 0.008), TRIM)
    back = -0.17
    inside = np.maximum(np.abs(x - cx) - w, np.abs(y - cy) - h)
    if kind in ('vidro', 'quebrada'):
        n, m = max(2, int(round(w * 2 / 0.42))), max(2, int(round(h * 2 / 0.46)))
        cu, cv = (x - cx + w) / (2 * w) * n, (y - cy + h) / (2 * h) * m
        du = np.minimum(cu % 1, 1 - cu % 1) * 2 * w / n
        dv = np.minimum(cv % 1, 1 - cv % 1) * 2 * h / m
        bar = np.maximum(np.minimum(du, dv) - 0.017, np.abs(z - back) - 0.022)
        b.add(np.maximum(bar, inside).astype(F), FRAME)
        pane = np.modf(np.abs(np.sin(np.floor(cu) * 12.9 + np.floor(cv) * 78.2 + seed * 3.1) * 4375.8))[0]
        lost = pane < (0.55 if kind == 'quebrada' else 0.12)
        jag = np.hypot(du, dv) - 0.05 - 0.13 * noise(P, 9, seed)
        glass = np.maximum(np.abs(z - back) - 0.006, inside)
        b.add(np.where(lost, np.maximum(glass, jag), glass).astype(F), GLASS)
        b.add(np.maximum(z + 0.23, inside).astype(F), DARK)
    elif kind == 'tapume':
        k = np.floor((y - cy + h) / 0.21)
        tilt = (np.modf(np.abs(np.sin(k * 9.7 + seed) * 731.3))[0] - 0.5) * 0.09
        q = (y - cy + h + tilt * (x - cx)) / 0.21
        gap = np.minimum(q % 1, 1 - q % 1) * 0.21
        board = np.maximum(np.abs(z + 0.02 + 0.012 * tilt * 10) - 0.012, np.maximum(0.008 - gap, np.abs(x - cx) - w - 0.06 + np.abs(tilt)))
        b.add(np.maximum(board, np.abs(y - cy) - h - 0.03).astype(F), WOOD)
        b.add(np.maximum(z + 0.23, inside).astype(F), DARK)
    elif kind == 'cega':
        block = np.minimum(np.abs((((x - cx) / 0.4) + 0.5 * (np.floor((y - cy) / 0.2) % 2)) % 1 - 0.5) * 0.4, 1)
        seam = np.minimum(0.2 - block, np.minimum((y - cy) / 0.2 % 1, 1 - (y - cy) / 0.2 % 1) * 0.2)
        b.add(np.maximum(z + 0.10 + 0.012 * smooth(0.010, 0.004, seam), inside).astype(F), TRIM)
    else:
        slat = ((y - cy) / 0.055) % 1
        drop = cy - h + 2 * h * (0.18 + 0.25 * np.modf(abs(np.sin(seed * 5.3)) * 97.0)[0])
        b.add(np.maximum(np.maximum(z + 0.13 + 0.014 * slat, inside), drop - y).astype(F), METAL)
        b.add(np.maximum(z + 0.23, inside).astype(F), DARK)


def ar(b, P, cx, cy):
    """Condensadora pendurada na parede."""
    x, y, z = P.T
    b.add(box(P, (cx, cy, 0.17), (0.40, 0.27, 0.15), 0.02), METAL)
    ray = np.hypot(x - cx + 0.10, y - cy)
    b.cut(tube(P, (cx - 0.10, cy, 0.27), (cx - 0.10, cy, 0.5), 0.20), 0.004, DARK)
    ringed = np.hypot(((ray / 0.045) % 1 - 0.5) * 0.045, z - 0.315) - 0.006
    b.add(np.maximum(ringed, ray - 0.21).astype(F), METAL)
    for s in (-0.28, 0.28):
        b.add(box(P, (cx + s, cy - 0.29, 0.16), (0.02, 0.02, 0.17), 0.004), METAL)


def pintura(P, N, mat, ao, curv, tinta=((0.150, 0.160, 0.135), (0.320, 0.325, 0.275)), alto=6.0):
    color, rough, metal = pintar(P, N, mat, ao, curv, {
        BRICK: ('concreto', (0.115, 0.042, 0.026), (0.270, 0.118, 0.074), {}),
        MORTAR: ('concreto', (0.110, 0.100, 0.088), (0.230, 0.212, 0.186), {}),
        PLASTER: ('concreto', *tinta, {}),
        TRIM: ('concreto', (0.135, 0.128, 0.115), (0.310, 0.298, 0.270), {}),
        FRAME: ('ferro', (0.045, 0.043, 0.040), (0.130, 0.124, 0.115), {'ferrugem': 0.9}),
        GLASS: ('vidro', (0.012, 0.016, 0.018), (0.050, 0.058, 0.058), {'sujeira': 0.9}),
        METAL: ('tinta', (0.150, 0.148, 0.135), (0.300, 0.295, 0.270), {'ferrugem': 0.95}),
        WOOD: ('madeira', (0.100, 0.060, 0.034), (0.290, 0.200, 0.125), {'fibra': 'x', 'tabua': 0.21}),
        DARK: ('plastico', (0.006, 0.006, 0.006), (0.020, 0.018, 0.016), {}),
        CLOTH: ('pano', (0.12, 0.03, 0.03), (0.26, 0.08, 0.07), {})}, poeira=0.35, barro=0.0)
    _, name = fiada(P[:, 0], P[:, 1])
    brick = mat == BRICK
    color[brick] = (color * (0.62 + 0.75 * name)[:, None])[brick]
    # Escorrido de chuva velha, emendando a cada 8 m.
    drip = smooth(0.50, 0.72, fbm(volta(P, 0.06), 5, 4, 31))
    return mix(color, color * 0.42, drip * 0.6 * (0.4 + 0.6 * smooth(0.0, 1.0, (P[:, 1] % 3.0) / 3.0))), rough, metal
