"""Saco de lixo cheio, amarrado em cima."""
import numpy as np
from formas import *


def saco(P, center, radius, tall, detail, seed=0):
    Q = P - np.asarray(center, F)
    ang = np.arctan2(Q[:, 2], Q[:, 0])
    h = Q[:, 1] / tall
    body = ellipsoid(Q, (0, tall * 0.40, 0), (radius, tall * 0.44, radius * 0.95))
    body = smin(body, ellipsoid(Q, (radius * 0.25, tall * 0.22, radius * 0.1), (radius * 0.80, tall * 0.26, radius * 0.80)), 0.06)
    body = body + (noise(P, 7, seed) - 0.5) * 0.075
    neck = capsule(Q, (0, tall * 0.74, 0), (0.012, tall * 0.90, 0.01), 0.050, 0.020)
    ears = np.minimum(ellipsoid(Q, (0.045, tall * 0.96, 0.01), (0.055, 0.042, 0.020)), ellipsoid(Q, (-0.040, tall * 0.95, -0.01), (0.050, 0.045, 0.018)))
    d = smin(smin(body, neck, 0.075), ears, 0.018)
    pull = smooth(0.35, 0.85, h)
    d = d + 0.013 * np.sin(ang * 11 + noise(P, 6, seed + 4) * 7) * pull
    if detail:
        w = P + (noise(P, 15, seed + 1)[:, None] - 0.5) * 0.08
        crease = 1 - np.abs(2 * noise(w, 24, seed + 2) - 1)
        thin = 1 - np.abs(2 * noise(w, 52, seed + 3) - 1)
        d = d - 0.011 * crease ** 3 - 0.004 * thin ** 3
    return np.maximum(d, -Q[:, 1] - 9.0).astype(F)
