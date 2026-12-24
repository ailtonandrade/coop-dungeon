"""Fachada que repete: esculpe um pedaço de parede (frente para +Z, no plano z=0) e assa numa textura
que emenda dos lados. É o que veste os prédios: caixas leves com milhões de detalhes na textura.
Uso: python tools/escultor/fachada.py <andar|terreo|...> [rapido=<prefixo>]   (módulos em fachadas/<id>.py)
Módulo: WIDE, HIGH (metros, um período), SIZE (px na largura), shape(P, detail), paint(P, N, mat, ao, curv)"""
import importlib.util
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from malha import evaluate, gradient
from assar import srgb

F = np.float32
HERE = Path(__file__).resolve().parent
OUT = HERE.parent.parent / 'assets' / 'proprios'
DEEP = 0.55


def bake(name, size, out):
    spec = importlib.util.spec_from_file_location(name, HERE / 'fachadas' / f'{name}.py')
    model = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(model)
    w, h = size, int(round(size * model.HIGH / model.WIDE))
    u, t = np.meshgrid((np.arange(w) + 0.5) / w * model.WIDE, model.HIGH - (np.arange(h) + 0.5) / h * model.HIGH)
    P = np.stack([u.ravel(), t.ravel(), np.full(w * h, DEEP)], 1).astype(F)
    rough_shape = lambda Q: model.shape(Q, False)
    detail = lambda Q: model.shape(Q, True)
    # Raio reto de frente até bater na parede.
    alive = np.arange(len(P))
    for step in range(26):
        d = evaluate(rough_shape if step < 16 else detail, P[alive])[0]
        P[alive, 2] -= np.clip(d * F(0.85), -0.03, 0.3)
        if step >= 15:
            alive = alive[np.abs(d) > 0.0006] if step > 16 else alive
        if not len(alive):
            break
    P[:, 2] = np.maximum(P[:, 2], -DEEP)
    G = gradient(detail, P, 0.0025).astype(F)
    G[:, 2] = np.maximum(G[:, 2], 0.12)
    G /= np.linalg.norm(G, axis=1, keepdims=True)
    mat = evaluate(detail, P - G * F(0.003))[1]
    ao = np.zeros(len(P), F)
    for step, part in zip((0.015, 0.05, 0.13, 0.32), (0.25, 0.25, 0.25, 0.25)):
        ao += part * np.clip(evaluate(rough_shape, P + G * F(step))[0] / step, 0, 1)
    e = 0.012
    curv = sum(evaluate(rough_shape, P + a * F(e))[0] + evaluate(rough_shape, P - a * F(e))[0] for a in np.eye(3, dtype=F))
    curv = np.clip((curv - 6 * evaluate(rough_shape, P)[0]) / e, -1, 1)
    color, rough, metal = model.paint(P, G, mat, ao, curv)
    for kind, values in (('cor', srgb(color)), ('normal', G * 0.5 + 0.5), ('orm', np.stack([0.2 + 0.8 * ao, rough, metal], 1))):
        img = (np.clip(values, 0, 1) * 255 + 0.5).astype(np.uint8).reshape(h, w, 3)
        Image.fromarray(img).save(f'{out}_{kind}.png')
    print(f'fachada {name} {w}x{h}')


if __name__ == '__main__':
    #  "rapido=<prefixo>": prova pequena fora do projeto.
    quick = next((a.split('=', 1)[1] for a in sys.argv[1:] if a.startswith('rapido=')), '')
    for name in sys.argv[1:]:
        if '=' not in name:
            bake(name, 640 if quick else 2048, f'{quick}_{name}' if quick else str(OUT / f'fachada_{name}'))
