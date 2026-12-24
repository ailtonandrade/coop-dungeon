"""Olhada rápida num modelo sem gerar nada: desenha a própria forma (traçado de raios, sem perspectiva).
Uso: python espia.py <modelo> <saída.png> [lado em px] [xc yc zc altura em m] [ângulos...]"""
import importlib
import os
import sys

import numpy as np
from PIL import Image

sys.path[:0] = [__file__.rsplit('espia.py')[0] + 'modelos', __file__.rsplit('espia.py')[0] or '.']
from formas import F  # noqa: E402
from malha import evaluate, gradient  # noqa: E402


def view(model, size, center, height, turn, up=float(os.environ.get("CIMA", 8))):
    a, e = np.radians(turn), np.radians(up)
    back = np.array([np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)])
    right = np.array([np.cos(a), 0, -np.sin(a)])
    top = np.cross(back, right)
    s = (np.arange(size) + 0.5) / size - 0.5
    X, Y = np.meshgrid(s, -s)
    start = np.asarray(center) + (X.reshape(-1, 1) * right + Y.reshape(-1, 1) * top) * height + back * max(1.2, height * 0.8)
    P = start.astype(F)
    travel = np.zeros(len(P), F)
    live = np.ones(len(P), bool)
    shape = lambda q: model.shape(q, True)
    rough = lambda q: model.shape(q, False)
    for step in range(48):
        d = evaluate(rough if step < 40 else shape, P[live])[0]
        go = np.zeros(len(P), F)
        go[live] = d * 0.75
        travel += go
        P -= go[:, None] * back.astype(F)
        now = np.where(live)[0]
        live[now[((np.abs(d) < 0.0003) & (step >= 40)) | (travel[now] > max(1.7, height * 1.6))]] = False
        if not live.any():
            break
    hit = travel < max(1.6, height * 1.5)
    img = np.full((size * size, 3), 0.18, F)
    Q = P[hit]
    N = gradient(shape, Q, model.FINE)
    mat = evaluate(shape, Q - N.astype(F) * model.FINE)[1]
    base = lambda q: model.shape(q, False)
    ao = sum(w * np.clip(evaluate(base, Q + N.astype(F) * F(k))[0] / k, 0, 1) for k, w in zip(model.AO_STEPS, (0.3, 0.3, 0.25, 0.15)))
    c, r, m = model.paint(Q, N, mat, ao, np.zeros(len(Q), F))
    sun = back * 0.6 + right * 0.55 + np.array([0, 0.75, 0])
    sun /= np.linalg.norm(sun)
    half = sun + back
    half /= np.linalg.norm(half)
    light = np.clip(N @ sun, 0, 1)[:, None] * np.array([1.9, 1.75, 1.55]) + (0.55 + 0.35 * N[:, 1:2]) * ao[:, None] * np.array([0.75, 0.85, 1.0])
    shine = (np.clip(N @ half, 0, 1) ** (4 + 60 * (1 - r)) * (1 - r))[:, None] * 0.35
    img[hit] = c * light + shine
    img = np.clip(img / (img * 0.35 + 0.75), 0, 1) ** (1 / 2.0)
    return (img.reshape(size, size, 3) * 255).astype(np.uint8)


if __name__ == '__main__':
    name, out = sys.argv[1:3]
    model = importlib.import_module(name)
    size = int(sys.argv[3]) if len(sys.argv) > 3 else 360
    box = [float(v) for v in sys.argv[4:8]] or [*((np.add(model.LO, model.HI)) / 2), max(np.subtract(model.HI, model.LO)) * 1.05]
    turns = [float(v) for v in sys.argv[8:]] or [0, 40, 90, 180]
    Image.fromarray(np.concatenate([view(model, size, box[:3], box[3], t) for t in turns], 1)).save(out)
