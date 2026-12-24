"""Pneu deitado: usado sozinho e na pilha."""
import numpy as np
from formas import *


def pneu(P, center, detail, lean=(0.0, 0.0)):
    """Raio 0,285 m e 0,20 m de altura, centro no meio."""
    Q = rot(rot(P, center, 'x', lean[0]), (0, 0, 0), 'z', lean[1])
    ray, h = np.hypot(Q[:, 0], Q[:, 2]), np.abs(Q[:, 1])
    side = 0.092 - 0.030 * smooth(0.215, 0.285, ray) - 0.016 * smooth(0.20, 0.155, ray)
    d = smax(smax(ray - 0.282, h - side, 0.030), 0.158 - ray, 0.012)
    d = smax(d, -np.maximum(np.maximum(h - 0.066, ray - 0.258), 0.10 - ray), 0.010)
    if detail:
        angle = np.arctan2(Q[:, 2], Q[:, 0])
        zig = np.abs(((angle * 30 / np.pi) + np.sign(Q[:, 1]) * 0.25) % 1 - 0.5)
        tread = smooth(0.262, 0.272, ray)
        d = d + tread * (0.007 * smooth(0.13, 0.06, zig) * (h > 0.022) + 0.006 * smooth(0.005, 0.002, np.abs(h - 0.020)))
        d = d - 0.0025 * smooth(0.003, 0.001, np.abs(ray - 0.215)) * (h > 0.05) + (noise(P, 60, 3) - 0.5) * 0.002
        d = d + 0.0015 * (np.abs((angle * 20) % 1 - 0.5) < 0.2) * smooth(0.018, 0.010, np.abs(ray - 0.235)) * (h > 0.05)
    return d.astype(F)
