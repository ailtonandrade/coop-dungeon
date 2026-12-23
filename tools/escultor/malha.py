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
