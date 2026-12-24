"""Chapa de zinco de galpão: telhas onduladas sobrepostas, parafusos, ferrugem escorrida. 8 x 4 m."""
from fachadas.base import *

HIGH = 4.0


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    R = volta(P)
    sheet, half = np.floor(x / 1.0), np.floor(y / 2.0)
    loose = np.modf(np.abs(np.sin((sheet % 8) * 9.7 + (half % 2) * 31.1) * 731.3))[0]
    wave = 0.020 * np.sin(x * 2 * np.pi / 0.125)
    lap = 0.012 * (1 - (y / 2.0) % 1) + 0.006 * (1 - (x % 1.0)) + 0.030 * (loose > 0.8) * (1 - (y / 2.0) % 1)
    dent = 0.05 * smooth(0.62, 0.80, noise(R, 1.4, 5))
    d = z - wave - lap + dent
    if detail:
        screw = np.hypot((x % 0.25) - 0.125, (y % 1.0) - 0.08) - 0.016
        d = d - 0.010 * smooth(0.006, 0.0, screw)
    d = d * 0.8
    gone = ((sheet % 8) == 5) & ((half % 2) == 1)
    hole = np.hypot(((x - 2.6 + 4) % 8) - 4, y - 0.7) - 0.30 + (noise(R, 5, 8) - 0.5) * 0.5
    b.add(np.where(gone, 1.0, np.maximum(d, -hole)).astype(F), METAL)
    for h in (0.05, 1.05, 2.05, 3.05):
        b.add(box(P, (4, h, -0.09), (9, 0.045, 0.045), 0.004), FRAME)
    b.add((z + 0.42).astype(F), DARK)
    return b.done()


def paint(P, N, mat, ao, curv):
    color, rough, metal = pintura(P, N, mat, ao, curv)
    sheet, half = np.floor(P[:, 0] / 1.0) % 8, np.floor(P[:, 1] / 2.0) % 2
    name = np.modf(np.abs(np.sin(sheet * 12.9 + half * 78.2) * 4375.8))[0]
    zinc = mix(v(0.135, 0.140, 0.140), v(0.300, 0.305, 0.300), np.clip(name * 0.7 + 0.5 * (fbm(volta(P), 4, 4, 3) - 0.3), 0, 1))
    zinc = np.where((name > 0.72)[:, None], mix(zinc, v(0.070, 0.150, 0.165), 0.65), zinc)
    rust = smooth(0.46, 0.60, 0.55 * fbm(volta(P, 0.25), 2.2, 5, 12) + 0.30 * fbm(volta(P), 9, 4, 6) + 0.16 * (1 - (P[:, 1] / 2.0) % 1))
    zinc = mix(zinc, mix(v(0.075, 0.028, 0.014), v(0.290, 0.118, 0.045), fbm(volta(P), 18, 3, 7)), rust)
    s = mat == METAL
    color[s], rough[s], metal[s] = (zinc * (0.6 + 0.4 * ao)[:, None])[s], (0.5 + 0.4 * rust)[s], (0.35 * (1 - rust))[s]
    return color, rough, metal
