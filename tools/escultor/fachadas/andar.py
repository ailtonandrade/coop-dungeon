"""Dois andares de prédio popular: oito vãos, cada janela com uma história."""
from fachadas.base import *

HIGH = 6.0


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    parede(b, P, detail, 0.0)
    kinds = [['vidro', 'tapume', 'quebrada', 'vidro'], ['persiana', 'quebrada', 'cega', 'vidro']]
    for floor in range(2):
        for i in range(4):
            janela(b, P, detail, 1.0 + 2 * i, 1.55 + 3 * floor, (0.62, 0.72), kinds[floor][i], floor * 4 + i)
        slab = box(P, (4, 0.10 + 3 * floor, 0), (9, 0.10, 0.045), 0.010)
        b.add((slab + (fbm(volta(P), 9, 4, 13) - 0.5) * 0.010).astype(F), TRIM)
    ar(b, P, 2.05, 3.62)
    ar(b, P, 6.0, 0.62)
    # Fios e cano de descida.
    b.add(tube(P, (3.97, -1, 0.06), (3.97, 7, 0.06), 0.045), METAL)
    for h in (0.9, 2.4, 3.9, 5.4):
        b.add(box(P, (3.97, h, 0.03), (0.065, 0.018, 0.075), 0.004), FRAME)
    for h, amp, k in ((2.72, 0.05, 1), (2.66, 0.07, 1), (5.70, 0.05, 1)):
        line = h - amp * np.sin(x * np.pi / 4 * k) ** 2
        b.add(((np.hypot(y - line, z - 0.03) - 0.011) * 0.8).astype(F), DARK)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintura(P, N, mat, ao, curv)
