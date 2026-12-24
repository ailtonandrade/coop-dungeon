"""Pistola 9 mm velha: ferrolho gasto, empunhadura enrolada em fita. Cano para +Z, topo do cabo na origem."""
import numpy as np
from formas import *
from materiais import pintar

LO, HI = (-0.03, -0.15, -0.06), (0.03, 0.08, 0.20)
GRID, TRIS, SIZE, TEXEL = 0.0026, 1500, 1024, 0.002
FINE, EDGE, AO_STEPS = 0.0004, 0.0018, (0.003, 0.008, 0.02, 0.045)
SLIDE, FRAME, TAPE, BLACK = range(4)


def shape(P, detail):
    x, y, z = P.T
    b = Build(P)
    slide = loft(P, [(-0.040, 0, 0.040, 0.0125, 0.0150), (0.150, 0, 0.040, 0.0125, 0.0150)], axis=2, r=0.004, cap=0.003)
    slide = smax(slide, -box(P, (0.012, 0.045, 0.062), (0.010, 0.008, 0.026), 0.002), 0.001)
    if detail:
        slide = slide + 0.0014 * smooth(0.0016, 0.0006, np.abs(((z + 0.030) / 0.0052) % 1 - 0.5) * 0.0052) * (z < -0.004) * (np.abs(x) > 0.010)
        slide = slide + 0.0008 * (np.abs(y - 0.033) < 0.0006) + (fbm(P, 260, 3, 4) - 0.5) * 0.0008
    b.add(slide.astype(F), SLIDE)
    b.add(tube(P, (0, 0.040, 0.14), (0, 0.040, 0.158), 0.0075, r=0.001), SLIDE)
    b.cut(tube(P, (0, 0.040, 0.12), (0, 0.040, 0.17), 0.0048), 0.0005, BLACK)
    b.add(box(P, (0, 0.0585, 0.142), (0.0017, 0.0045, 0.005), 0.001), SLIDE)
    b.add(np.maximum(box(P, (0, 0.0585, -0.030), (0.0075, 0.004, 0.005), 0.001), -box(P, (0, 0.062, -0.030), (0.0018, 0.004, 0.02))).astype(F), SLIDE)
    frame = loft(P, [(-0.040, 0, 0.017, 0.0115, 0.0095), (0.125, 0, 0.019, 0.0115, 0.0080)], axis=2, r=0.003, cap=0.002)
    frame = smin(frame, box(rot(P, (0, 0.012, -0.046), 'x', -20), (0, 0, 0), (0.010, 0.005, 0.016), 0.004), 0.006)
    b.add(frame.astype(F), FRAME)
    Q = rot(P, (0, -0.045, -0.026), 'x', 14)
    grip = box(Q, (0, 0, 0), (0.0145, 0.062, 0.0225), 0.010)
    if detail:
        turn = (Q[:, 1] + 0.18 * Q[:, 0] + 0.10 * Q[:, 2]) / 0.017
        grip = grip - 0.0016 * (turn % 1) * (np.abs(Q[:, 1]) < 0.046) + (noise(P, (90, 300, 90), 3) - 0.5) * 0.0008
    b.add(grip.astype(F), TAPE)
    b.add(box(Q, (0, -0.066, 0.002), (0.0135, 0.006, 0.0225), 0.003), FRAME)
    guard = np.maximum(np.abs(np.hypot((y + 0.008) * 1.05, z - 0.026) - 0.021) - 0.0022, np.abs(x) - 0.0045)
    b.add(np.maximum(guard, y - 0.012).astype(F), FRAME, 0.002)
    b.add(capsule(P, (0, 0.010, 0.022), (0, -0.012, 0.018), 0.0026), BLACK)
    b.add(box(rot(P, (0, 0.040, -0.046), 'x', 25), (0, 0, 0), (0.0035, 0.009, 0.005), 0.002), FRAME)
    return b.done()


def paint(P, N, mat, ao, curv):
    return pintar(P, N, mat, ao, curv, {SLIDE: ('ferro', (0.030, 0.029, 0.029), (0.130, 0.125, 0.120), {'ferrugem': 0.12, 'sujeira': 0.4}), FRAME: ('ferro', (0.022, 0.022, 0.022), (0.085, 0.082, 0.078), {'ferrugem': 0.10, 'sujeira': 0.4}),
        TAPE: ('pano', (0.100, 0.082, 0.058), (0.240, 0.205, 0.150), {'sujeira': 0.4}), BLACK: ('borracha', (0.008, 0.008, 0.008), (0.03, 0.03, 0.03), {})}, poeira=0.1, barro=0.0)
