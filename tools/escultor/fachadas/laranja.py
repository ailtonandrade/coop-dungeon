"""Andar de casa de tijolo furado, com janelas que cada um pôs do seu jeito."""
from laranja import *


def shape(P, detail):
    b = Build(P)
    muro(b, P, detail)
    janela(b, P, detail, 1.35, 1.60, (0.62, 0.52), 'quebrada', 3)
    janela(b, P, detail, 5.35, 1.55, (0.55, 0.58), 'tapume', 5)
    janela(b, P, detail, 6.95, 1.80, (0.30, 0.30), 'cega', 2)
    ar(b, P, 2.75, 1.10)
    x, y, z = P.T
    b.add(tube(P, (3.45, -1, 0.05), (3.45, 4, 0.05), 0.040), METAL)
    for h, amp in ((2.55, 0.10), (2.48, 0.16)):
        b.add(((np.hypot(y - h + amp * np.sin(x * np.pi / 4) ** 2, z - 0.04) - 0.010) * 0.8).astype(F), DARK)
    return b.done()


paint = pinta
