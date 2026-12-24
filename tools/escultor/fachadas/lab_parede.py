"""Parede de laboratório: painéis esmaltados, faixa da Sinapse, dutos no alto, painel arrancado, sujeira escorrida. 8 x 4 m."""
from fachadas.base import *

HIGH = 4.0


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    col, row = np.floor(x / 1.0) % 8, np.floor(y / 1.0)
    name = np.modf(np.abs(np.sin(col * 12.9 + row * 78.2) * 4375.8))[0]
    seam = np.minimum(np.minimum(x % 1.0, 1 - x % 1.0), np.minimum(y % 1.0, 1 - y % 1.0))
    lift = 0.020 * (name > 0.86) * (y % 1.0)
    panel = z - lift + 0.016 * smooth(0.012, 0.004, seam) - 0.004 * smooth(0.02, 0.05, seam)
    if detail:
        rivet = np.hypot(np.minimum(x % 1.0, 1 - x % 1.0) - 0.06, np.minimum(y % 1.0, 1 - y % 1.0) - 0.06) - 0.012
        panel = panel - 0.005 * smooth(0.004, 0.0, rivet) + (fbm(volta(P), 9, 3, 4) - 0.5) * 0.004
    gone = (col == 5) & (row == 1)
    b.add(np.where(gone, 1.0, panel).astype(F), PLASTER)
    b.add((z + 0.16).astype(F), DARK)
    for i in range(4):
        b.add(((np.hypot(y - 1.18 - i * 0.2, z + 0.10 + 0.02 * np.sin(x * 3 * np.pi / 4 * 2 + i)) - 0.025) * 0.9).astype(F), METAL if i % 2 else WOOD)
    b.add(box(P, (4, 0.10, 0.0), (9, 0.11, 0.030), 0.008), TRIM)
    for h, w in ((3.72, 0.075), (3.52, 0.045), (3.40, 0.030)):
        b.add(((np.hypot(y - h, z - 0.09) - w) * 0.95).astype(F), METAL)
    for k in range(4):
        b.add(box(P, (1.0 + k * 2, 3.55, 0.07), (0.025, 0.26, 0.11), 0.006), FRAME)
    b.add(box(P, (2.5, 2.45, 0.02), (0.36, 0.22, 0.035), 0.008), FRAME)
    if detail:
        slat = np.abs((y / 0.05) % 1 - 0.5) * 0.05 - 0.012
        inside = np.maximum(np.abs(x - 2.5) - 0.32, np.abs(y - 2.45) - 0.18)
        b.d = (b.d + 0.014 * smooth(0.003, -0.003, np.maximum(slat, inside))).astype(F)
    return b.done()


def paint(P, N, mat, ao, curv):
    color, rough, metal = pintura(P, N, mat, ao, curv, ((0.330, 0.355, 0.335), (0.520, 0.540, 0.505)))
    enamel = mat == PLASTER
    band = enamel & (np.abs(P[:, 1] - 2.0) < 0.07)
    worn = smooth(0.40, 0.56, fbm(volta(P), 5, 5, 8))
    color[band] = mix(color, np.tile(v(0.010, 0.150, 0.155), (len(P), 1)), worn)[band]
    rust = smooth(0.52, 0.68, 0.6 * fbm(volta(P, 0.2), 4, 5, 12) + 0.4 * fbm(volta(P), 11, 4, 6)) * enamel
    color = mix(color, mix(v(0.075, 0.030, 0.014), v(0.26, 0.115, 0.045), fbm(volta(P), 18, 3, 7)), rust * 0.8)
    mold = smooth(0.85, 0.0, P[:, 1] + 0.7 * fbm(volta(P), 2.5, 4, 40)) * 0.75
    rough[enamel] = (0.32 + 0.5 * np.maximum(rust, mold))[enamel]
    return mix(color, v(0.045, 0.050, 0.032), mold), rough, metal
