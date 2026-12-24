"""Térreo de comércio falido: portas de enrolar arriadas, porta de ferro, tapume, toldo arrancado."""
from fachadas.base import *

HIGH = 4.0


def _enrolar(b, P, detail, cx, w, top, lift, seed):
    x, y, z = P.T
    inside = np.maximum(np.abs(x - cx) - w, y - top)
    b.cut(np.maximum(inside, np.abs(z) - 0.26).astype(F), 0.004, TRIM)
    bent = 0.05 * smooth(0.7, 0.0, np.hypot(x - cx - 0.3 * np.cos(seed), y - 0.8))
    slat = np.abs(np.sin(y * np.pi / 0.095)) * 0.016
    b.add(np.maximum(np.maximum(z + 0.13 - slat + bent, inside), lift + 0.04 * (x - cx) - y).astype(F), METAL)
    b.add(np.maximum(z + 0.24, inside).astype(F), DARK)
    for s in (-1, 1):
        b.add(box(P, (cx + s * (w + 0.02), top / 2, 0.0), (0.045, top / 2, 0.035), 0.006), FRAME)
    b.add(box(P, (cx, top + 0.16, 0.05), (w + 0.10, 0.17, 0.10), 0.02), METAL)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    parede(b, P, detail, 0.03, 4)
    _enrolar(b, P, detail, 1.55, 1.15, 2.75, 0.02, 1)
    _enrolar(b, P, detail, 6.75, 0.98, 2.75, 0.42, 2)
    # Porta de ferro com visor.
    b.cut(box(P, (4.35, 1.15, 0), (0.50, 1.15, 0.24), 0.004), 0.004, TRIM)
    door = box(P, (4.35, 1.14, -0.12), (0.49, 1.13, 0.03), 0.006)
    for h in (0.55, 1.55):
        door = smax(door, -box(P, (4.35, h, -0.085), (0.36, 0.40, 0.015), 0.006), 0.006)
    b.add(door.astype(F), FRAME)
    b.add(box(P, (4.72, 1.08, -0.07), (0.018, 0.09, 0.03), 0.008), METAL)
    b.add(box(P, (4.35, 0.03, 0.05), (0.62, 0.05, 0.12), 0.01), TRIM)
    janela(b, P, detail, 3.25, 1.75, (0.36, 0.55), 'tapume', 9)
    ar(b, P, 5.20, 2.95)
    # Rodapé e viga do primeiro piso.
    grime = (fbm(volta(P), 9, 4, 13) - 0.5) * 0.010
    foot = np.maximum(box(P, (4, 0.16, 0), (9, 0.18, 0.030), 0.008), -np.minimum(np.abs(x - 1.55) - 1.2, np.minimum(np.abs(x - 6.75) - 1.03, np.abs(x - 4.35) - 0.55)))
    b.add((foot + grime).astype(F), TRIM)
    b.add((box(P, (4, 3.80, 0), (9, 0.20, 0.09), 0.012) + grime).astype(F), TRIM)
    for h, amp in ((3.45, 0.06), (3.40, 0.10)):
        line = h - amp * np.sin(x * np.pi / 4) ** 2
        b.add(((np.hypot(y - line, z - 0.03) - 0.011) * 0.8).astype(F), DARK)
    return b.done()


def paint(P, N, mat, ao, curv):
    color, rough, metal = pintura(P, N, mat, ao, curv, ((0.120, 0.128, 0.112), (0.270, 0.272, 0.235)))
    mud = smooth(0.9, 0.0, P[:, 1] + 0.5 * fbm(volta(P), 2.5, 4, 40))
    return mix(color, v(0.085, 0.065, 0.045), mud * 0.7), rough, metal
