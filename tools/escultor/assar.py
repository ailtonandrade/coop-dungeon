"""Assa o detalhe da escultura nas texturas da malha leve: cor, normal e
oclusão/aspereza/metal (ORM), com gasto de quina e sujeira de canto medidos da própria forma."""
import numpy as np
from PIL import Image
from scipy import ndimage
from malha import evaluate, gradient

F = np.float32


def raster(uv, idx, size):
    """Triângulo e coordenadas baricêntricas de cada texel."""
    tri = np.full((size, size), -1, np.int32)
    bary = np.zeros((size, size, 3), F)
    T = uv[idx] * size - 0.5
    lo = np.clip(np.floor(T.min(1)).astype(int) - 1, 0, size - 1)
    hi = np.clip(np.ceil(T.max(1)).astype(int) + 1, 0, size - 1)
    for t in range(len(idx)):
        (ax, ay), (bx, by), (cx, cy) = T[t]
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-9:
            continue
        ys, xs = np.mgrid[lo[t, 1]:hi[t, 1] + 1, lo[t, 0]:hi[t, 0] + 1]
        w0 = ((by - cy) * (xs - cx) + (cx - bx) * (ys - cy)) / den
        w1 = ((cy - ay) * (xs - cx) + (ax - cx) * (ys - cy)) / den
        w2 = 1 - w0 - w1
        inside = (w0 >= -1e-3) & (w1 >= -1e-3) & (w2 >= -1e-3)
        if inside.any():
            y, x = ys[inside], xs[inside]
            tri[y, x] = t
            bary[y, x] = np.stack([w0[inside], w1[inside], w2[inside]], 1)
    return tri, bary


def _spread(img, valid):
    """Estica a borda de cada ilha para não vazar costura."""
    i = ndimage.distance_transform_edt(~valid, return_distances=False, return_indices=True)
    return img[tuple(i)]


def _fill(values, y, x, few, size):
    """Espalha para todos os texels o que foi medido só em alguns."""
    img, weight = np.zeros((size, size), F), np.zeros((size, size), F)
    img[y[few], x[few]], weight[y[few], x[few]] = values, 1
    near = ndimage.gaussian_filter(weight, 0.8)
    mean = ndimage.gaussian_filter(img, 0.8) / np.maximum(near, 1e-6)
    lone = near[y, x] < 1e-4
    out = mean[y, x]
    if lone.any():
        i = ndimage.distance_transform_edt(weight == 0, return_distances=False, return_indices=True)
        out[lone] = img[tuple(i)][y, x][lone]
    return out


def srgb(c):
    """As cores dos modelos são de luz (lineares); a imagem guarda em sRGB."""
    c = np.clip(c, 0, 1)
    return np.where(c < 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)


def bake(model, pos, nor, tan, uv, idx, size, out, reach):
    detail = lambda P: model.shape(P, True)
    tri, bary = raster(uv, idx, size)
    valid = tri >= 0
    I = idx[tri[valid]]
    B = bary[valid][..., None]
    P = (pos[I] * B).sum(1).astype(F)
    N = (nor[I] * B).sum(1)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    T = (tan[I][..., :3] * B).sum(1)
    T -= N * (T * N).sum(1, keepdims=True)
    T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-9)
    Bi = np.cross(N, T) * tan[I[:, 0], 3:4]
    S = P.copy()
    for _ in range(3):
        d = evaluate(detail, S)[0]
        S -= (np.clip(d, -reach, reach)[:, None] * N).astype(F)
    lost = np.linalg.norm(S - P, axis=1) > reach * 1.5
    S[lost] = P[lost]
    G = gradient(detail, S, model.FINE)
    G[(G * N).sum(1) < 0.05] = N[(G * N).sum(1) < 0.05]
    _, mat = evaluate(detail, S - G.astype(F) * model.FINE)
    base = lambda Q: model.shape(Q, False)
    # Sombra de canto e gasto de quina são suaves: um texel em cada quatro basta (metade do tempo).
    y, x = np.nonzero(valid)
    few = (x % 2 == 0) & (y % 2 == 0) if size >= 1024 else np.ones(len(x), bool)
    s, g, e = S[few], G[few].astype(F), model.EDGE
    ao = np.zeros(len(s), F)
    for step, w in zip(model.AO_STEPS, (0.3, 0.3, 0.25, 0.15)):
        ao += w * np.clip(evaluate(base, s + g * F(step))[0] / step, 0, 1)
    curv = np.zeros(len(s), F)
    for t in np.eye(3, dtype=F):
        curv += evaluate(base, s + t * e)[0] + evaluate(base, s - t * e)[0]
    curv = np.clip((curv - 6 * evaluate(base, s)[0]) / e, -1, 1)
    if not few.all():
        ao, curv = (_fill(q, y, x, few, size) for q in (ao, curv))
    color, rough, metal = model.paint(S, G, mat, ao, curv)
    tn = np.stack([(G * T).sum(1), (G * Bi).sum(1), (G * N).sum(1)], 1)
    tn /= np.maximum(np.linalg.norm(tn, axis=1, keepdims=True), 1e-9)

    def write(name, values):
        img = np.zeros((size, size, 3), F)
        img[valid] = values
        Image.fromarray((np.clip(_spread(img, valid), 0, 1) * 255 + 0.5).astype(np.uint8)).save(f'{out}_{name}.png')
    write('cor', srgb(color * getattr(model, 'TOM', 1.0)))
    write('normal', tn * 0.5 + 0.5)
    write('orm', np.stack([np.maximum(0.25 + 0.75 * ao, getattr(model, 'SOMBRA', 0.0)), rough, metal], 1))
    print(f'texturas {size}px, {valid.mean() * 100:.0f}% usado, {lost.sum()} texels sem projeção')
