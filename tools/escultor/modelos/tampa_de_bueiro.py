"""Tampa de bueiro com o relevo gasto de tanto pneu."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.48, -0.01, -0.48), (0.48, 0.045, 0.48)
GRID, TRIS, SIZE, TEXEL = 0.010, 600, 1024, 0.010
FINE, EDGE, AO_STEPS = 0.0012, 0.006, (0.008, 0.025, 0.06, 0.14)
IRON = 0


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    ray, ang = np.hypot(x, z), np.arctan2(z, x)
    d = tube(P, (0, -0.02, 0), (0, 0.020, 0), 0.462, r=0.005)
    if detail:
        stud = np.maximum(np.abs(((x / 0.062) % 1) - 0.5), np.abs(((z / 0.062) % 1) - 0.5)) * 0.062
        d = d - 0.006 * smooth(0.020, 0.015, stud) * (ray < 0.325) + 0.008 * smooth(0.007, 0.003, np.abs(ray - 0.405)) - 0.005 * smooth(0.012, 0.007, np.abs(ray - 0.350))
        d = d + 0.014 * smooth(0.024, 0.018, np.hypot(np.abs(x) - 0.27, z)) + (fbm(P, 50, 3, 4) - 0.5) * 0.003
    b.add(d.astype(F), IRON)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {IRON: ('ferro', (0.050, 0.047, 0.044), (0.200, 0.190, 0.175), {'ferrugem': 0.75})}, barro=0.0)
