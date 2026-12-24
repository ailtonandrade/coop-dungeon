"""Da forma (SDF) para malha: contorno dual (guarda quina viva) numa grade esparsa."""
import os
from concurrent.futures import ThreadPoolExecutor

import numpy as np

F = np.float32


# Pedaços que cabem no cache, em paralelo (o numpy solta o GIL nas contas grandes).
_pool = ThreadPoolExecutor(max(1, (os.cpu_count() or 2) // 2))


def evaluate(f, P, chunk=40_000):
    out = list(_pool.map(f, [P[i:i + chunk] for i in range(0, len(P), chunk)]))
    return np.concatenate([o[0] for o in out]), np.concatenate([o[1] for o in out])


def gradient(f, P, e=5e-4):
    T = np.array([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]], F)
    g = np.zeros_like(P)
    for t in T:
        g += evaluate(f, P + t * F(e))[0][:, None] * t
    return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)


def contour(f, lo, hi, h):
    lo, hi = np.asarray(lo, F), np.asarray(hi, F)
    n = np.ceil((hi - lo) / h).astype(int) + 1
    # Blocos longe da superfície nem são avaliados.
    B = 6
    nb = -(-n // B)
    gi = np.stack(np.meshgrid(*[np.arange(k) for k in nb], indexing='ij'), -1).reshape(-1, 3)
    centers = lo + (gi * B + B / 2) * h
    near = np.abs(evaluate(f, centers.astype(F))[0]) < B * h * 1.5
    D = np.full(n, np.nan, F)
    mask = np.zeros(n, bool)
    for b in gi[near]:
        a = b * B
        mask[a[0]:a[0] + B + 1, a[1]:a[1] + B + 1, a[2]:a[2] + B + 1] = True
    idx = np.argwhere(mask)
    D[mask] = evaluate(f, (lo + idx * F(h)).astype(F))[0]
    cn = n - 1
    pts, cells, quads_e = [], [], []
    for ax in range(3):
        s0 = [slice(None)] * 3
        s1 = [slice(None)] * 3
        s0[ax], s1[ax] = slice(0, -1), slice(1, None)
        A, C = D[tuple(s0)], D[tuple(s1)]
        cross = (A < 0) != (C < 0)
        cross &= ~(np.isnan(A) | np.isnan(C))
        e = np.argwhere(cross)
        a, c = A[cross], C[cross]
        p = lo + e * F(h)
        p[:, ax] += h * a / (a - c)
        u, w = (ax + 1) % 3, (ax + 2) % 3
        four = np.repeat(e[:, None], 4, 1)
        four[:, 1, u] -= 1
        four[:, 2, u] -= 1
        four[:, 2, w] -= 1
        four[:, 3, w] -= 1
        ok = ((four >= 0) & (four < cn)).all((1, 2))
        ids = np.ravel_multi_index(np.moveaxis(four[ok], -1, 0), cn)
        ids[~(a[ok] < 0)] = ids[~(a[ok] < 0)][:, ::-1]
        pts.append(p[ok].astype(F))
        cells.append(ids)
    P = np.concatenate(pts)
    Q = np.concatenate(cells)
    N = gradient(f, P, h * 0.05)
    uniq, inv = np.unique(Q, return_inverse=True)
    inv = inv.reshape(-1, 4)
    k = len(uniq)
    flat = inv.ravel()
    P4, N4 = np.repeat(P, 4, 0), np.repeat(N, 4, 0)
    count = np.bincount(flat, minlength=k)
    mass = np.stack([np.bincount(flat, P4[:, i], k) for i in range(3)], 1) / count[:, None]
    r = P4 - mass[flat]
    b = (N4 * r).sum(1)
    ATA = np.empty((k, 3, 3))
    ATb = np.empty((k, 3, 1))
    for i in range(3):
        ATb[:, i, 0] = np.bincount(flat, N4[:, i] * b, k)
        for j in range(3):
            ATA[:, i, j] = np.bincount(flat, N4[:, i] * N4[:, j], k)
    ATA += np.eye(3) * 0.08
    V = mass + np.clip(np.linalg.solve(ATA, ATb)[..., 0], -h * 0.6, h * 0.6)
    T = np.concatenate([inv[:, [0, 1, 2]], inv[:, [0, 2, 3]]])
    return V.astype(F), T.astype(np.int32)


def ground(f, lo, hi, xs, zs):
    """Malha leve de uma peça de chão, direto da altura: uma linha de vértices em cada x e z pedidos,
    saia em volta e textura vista de cima. Devolve posição, normal, tangente, uv e triângulos."""
    lo, hi, margin = np.asarray(lo, F), np.asarray(hi, F), 0.012
    lines = [np.unique(np.concatenate([[lo[k], hi[k]], np.clip(a, lo[k], hi[k])])).astype(F) for k, a in ((0, xs), (2, zs))]
    Z, X = np.meshgrid(lines[1], lines[0], indexing='ij')
    P = np.stack([X.ravel(), np.full(X.size, hi[1]), Z.ravel()], 1).astype(F)
    for _ in range(60):
        P[:, 1] = np.maximum(P[:, 1] - evaluate(f, P)[0] * F(0.75), lo[1])
    h, w = X.shape
    at = lambda i, j: i * w + j
    i, j = [q.ravel() for q in np.meshgrid(np.arange(h - 1), np.arange(w - 1), indexing='ij')]
    a, b, c, d = at(i, j), at(i, j + 1), at(i + 1, j + 1), at(i + 1, j)
    # Diagonal pelo lado de menor degrau, para o meio-fio não serrilhar.
    flip = np.abs(P[a, 1] - P[c, 1]) > np.abs(P[b, 1] - P[d, 1])
    T = np.concatenate([np.where(flip[:, None], np.stack([a, b, d], 1), np.stack([a, b, c], 1)),
                        np.where(flip[:, None], np.stack([b, c, d], 1), np.stack([a, c, d], 1))])
    face = np.cross(P[T[:, 2]] - P[T[:, 0]], P[T[:, 1]] - P[T[:, 0]])
    N = np.zeros_like(P)
    for k in range(3):
        np.add.at(N, T[:, k], face)
    span = hi - lo
    UV = np.stack([(P[:, 0] - lo[0]) / span[0], (P[:, 2] - lo[2]) / span[2]], 1) * (1 - 2 * margin) + margin
    # Na emenda a normal é para cima, igual à da vizinha.
    N[(np.abs(P[:, 0] - lo[0]) < 1e-4) | (np.abs(P[:, 0] - hi[0]) < 1e-4), 0] = 0
    N[(np.abs(P[:, 2] - lo[2]) < 1e-4) | (np.abs(P[:, 2] - hi[2]) < 1e-4), 2] = 0
    parts = [(P, N, UV)]
    tris, count = [T], len(P)
    for ids, out in ((at(0, np.arange(w)), (0, 0, -1)), (at(h - 1, np.arange(w)[::-1]), (0, 0, 1)),
                     (at(np.arange(h)[::-1], 0), (-1, 0, 0)), (at(np.arange(h), w - 1), (1, 0, 0))):
        top, low = P[ids], P[ids].copy()
        low[:, 1] = lo[1]
        side = np.broadcast_to(np.asarray(out, F), top.shape)
        uv = UV[ids] + np.asarray([out[0], out[2]], F) * margin
        parts.append((np.concatenate([top, low]), np.concatenate([side, side]), np.concatenate([UV[ids], uv])))
        k, n = np.arange(len(ids) - 1) + count, len(ids)
        tris += [np.stack([k, k + n, k + 1], 1), np.stack([k + 1, k + n, k + n + 1], 1)]
        count += 2 * n
    P, N, UV = (np.concatenate([p[k] for p in parts]).astype(F) for k in range(3))
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    Tan = np.tile(np.asarray([1, 0, 0], F), (len(P), 1))
    Tan[np.abs(N[:, 0]) > 0.9] = (0, 1, 0)
    Tan -= N * (Tan * N).sum(1, keepdims=True)
    Tan /= np.linalg.norm(Tan, axis=1, keepdims=True)
    return P, N, np.concatenate([Tan, np.ones((len(P), 1), F)], 1), UV, np.concatenate(tris).astype(np.int32)
