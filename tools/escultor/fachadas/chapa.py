"""Chapa de aço rebitada e pintada, com faixa de perigo no alto: portão, blindagem, remendo. 8 x 4 m."""
from fachadas.base import *

HIGH = 4.0


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    col = np.floor(x / 2.0) % 4
    seam = np.minimum(np.minimum(x % 2.0, 2 - x % 2.0), np.minimum(y % 2.0, 2 - y % 2.0))
    dent = 0.05 * smooth(0.60, 0.80, noise(volta(P), 1.3, 5))
    d = z + dent - 0.014 * smooth(0.10, 0.09, seam) + 0.010 * smooth(0.010, 0.003, seam)
    if detail:
        bx, by = x % 0.25 - 0.125, y % 0.25 - 0.125
        rivet = np.where(np.abs(seam - 0.05) < 0.035, np.hypot(np.where(np.minimum(x % 2.0, 2 - x % 2.0) < 0.10, 0, bx), np.where(np.minimum(x % 2.0, 2 - x % 2.0) < 0.10, by, 0)) - 0.016, 1.0)
        d = d - 0.009 * smooth(0.006, 0.0, rivet)
    b.add((d * 0.85).astype(F), METAL)
    b.add(np.where(col % 2 == 0, box(P, (4, 1.0, 0.03), (9, 0.05, 0.03), 0.006), 1.0).astype(F), FRAME)
    b.add((z + 0.3).astype(F), DARK)
    return b.done()


def paint(P, N, mat, ao, curv):
    color, rough, metal = pintura(P, N, mat, ao, curv)
    x, y = P[:, 0], P[:, 1]
    skin = mix(v(0.060, 0.072, 0.070), v(0.150, 0.165, 0.155), fbm(volta(P), 4, 4, 3))
    hazard = (y > 3.55) & (y < 3.85)
    skin = np.where(hazard[:, None], np.where((((x + y) / 0.5) % 1 > 0.5)[:, None], v(0.42, 0.25, 0.02), v(0.022, 0.021, 0.020)), skin)
    rust = smooth(0.48, 0.62, 0.55 * fbm(volta(P, 0.25), 2.4, 5, 12) + 0.35 * fbm(volta(P), 9, 4, 6) + 0.10 * np.clip(curv, 0, 1))
    skin = mix(skin, mix(v(0.075, 0.028, 0.014), v(0.270, 0.112, 0.045), fbm(volta(P), 18, 3, 7)), rust)
    s = mat == METAL
    color[s], rough[s], metal[s] = (skin * (0.6 + 0.4 * ao)[:, None])[s], (0.45 + 0.45 * rust)[s], (0.30 * (1 - rust))[s]
    return color, rough, metal
