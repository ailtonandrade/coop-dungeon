"""Formas por distância (SDF) para esculpir os modelos próprios do jogo, em numpy.
Toda função recebe pontos P (N,3) e devolve a distância até a superfície (negativa = dentro)."""
import numpy as np

F = np.float32
_rng = np.random.default_rng(20261223)
_LATTICE = _rng.random((64, 64, 64)).astype(F)


def v(*a):
    return np.array(a, F)


def noise(P, scale=1.0, seed=0):
    """Ruído suave 0..1. `scale` pode ser um número ou (x, y, z): repetições por metro."""
    Q = P * np.asarray(scale, F) + F(seed * 7.31 + 100.0)
    i = np.floor(Q).astype(np.int32)
    f = (Q - i).astype(F)
    f = f * f * (3 - 2 * f)
    i &= 63
    j = (i + 1) & 63
    L = _LATTICE
    x0, y0, z0, x1, y1, z1 = i[:, 0], i[:, 1], i[:, 2], j[:, 0], j[:, 1], j[:, 2]
    fx, fy, fz = f[:, 0], f[:, 1], f[:, 2]
    a = L[x0, y0, z0] * (1 - fx) + L[x1, y0, z0] * fx
    b = L[x0, y1, z0] * (1 - fx) + L[x1, y1, z0] * fx
    c = L[x0, y0, z1] * (1 - fx) + L[x1, y0, z1] * fx
    d = L[x0, y1, z1] * (1 - fx) + L[x1, y1, z1] * fx
    return (a * (1 - fy) + b * fy) * (1 - fz) + (c * (1 - fy) + d * fy) * fz


def fbm(P, scale=1.0, octaves=4, seed=0):
    total, amp, out = 0.0, 1.0, 0.0
    s = np.asarray(scale, F)
    for o in range(octaves):
        out = out + noise(P, s, seed + o * 3) * amp
        total += amp
        amp *= 0.5
        s = s * 2.03
    return out / total


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)
    if np.ndim(a) and np.shape(a)[-1] == 3 and t.ndim == 1:
        t = t[:, None]
    return a * (1 - t) + b * t


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def rot(P, center, axis, degrees):
    """Pontos no espaço local de uma peça girada `degrees` em volta de `axis` ('x', 'y', 'z')."""
    c, s = np.cos(np.radians(-degrees)), np.sin(np.radians(-degrees))
    i, j = {'x': (1, 2), 'y': (2, 0), 'z': (0, 1)}[axis]
    Q = P - np.asarray(center, F)
    R = Q.copy()
    R[:, i] = Q[:, i] * c - Q[:, j] * s
    R[:, j] = Q[:, i] * s + Q[:, j] * c
    return R.astype(F)


def sphere(P, c, r):
    return np.linalg.norm(P - np.asarray(c, F), axis=1) - r


def ellipsoid(P, c, r):
    r = np.asarray(r, F)
    Q = P - np.asarray(c, F)
    k0 = np.linalg.norm(Q / r, axis=1)
    k1 = np.linalg.norm(Q / (r * r), axis=1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)


def box(P, c, half, r=0.0):
    q = np.abs(P - np.asarray(c, F)) - (np.asarray(half, F) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(axis=1), 0) - r


def capsule(P, a, b, ra, rb=None):
    """Cápsula com raio que vai de `ra` a `rb`."""
    rb = ra if rb is None else rb
    a, b = np.asarray(a, F), np.asarray(b, F)
    ab = b - a
    t = np.clip(((P - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(P - a - t[:, None] * ab, axis=1) - (ra + (rb - ra) * t)


def tube(P, a, b, ra, rb=None, r=0.0):
    """Cilindro (ou cone) de pontas retas, com quina arredondada `r`."""
    rb = ra if rb is None else rb
    a, b = np.asarray(a, F), np.asarray(b, F)
    ab = b - a
    L = np.linalg.norm(ab)
    u = ab / L
    h = (P - a) @ u
    d = np.linalg.norm(P - a - h[:, None] * u, axis=1) - (ra + (rb - ra) * np.clip(h / L, 0, 1)) + r
    e = np.abs(h - L / 2) - L / 2 + r
    return np.minimum(np.maximum(d, e), 0) + np.hypot(np.maximum(d, 0), np.maximum(e, 0)) - r


def ring(P, c, axis, R, r):
    """Anel (toro) em volta de `axis`."""
    k = 'xyz'.index(axis)
    Q = P - np.asarray(c, F)
    o = [i for i in range(3) if i != k]
    return np.hypot(np.hypot(Q[:, o[0]], Q[:, o[1]]) - R, Q[:, k]) - r


def loft(P, keys, axis=2, r=0.01, cap=0.0):
    """Peça comprida de seção em caixa arredondada. keys: [posição no eixo, centro a, centro b,
    meia largura a, meia largura b, (raio)] com a/b = os outros dois eixos, em ordem."""
    K = np.asarray([k if len(k) == 6 else (*k, r) for k in keys], F)
    o = [i for i in range(3) if i != axis]
    z = P[:, axis]
    c = [_curve(z, K[:, 0], K[:, i]) for i in range(1, 6)]
    rr = np.minimum(c[4], np.minimum(c[2], c[3]))
    qa = np.abs(P[:, o[0]] - c[0]) - (c[2] - rr)
    qb = np.abs(P[:, o[1]] - c[1]) - (c[3] - rr)
    d = np.hypot(np.maximum(qa, 0), np.maximum(qb, 0)) + np.minimum(np.maximum(qa, qb), 0) - rr
    e = np.maximum(K[0, 0] - z, z - K[-1, 0])
    return smax(d, e, cap)


def _curve(x, xs, ys):
    """Curva suave (Catmull-Rom monótona simples) pelos pontos."""
    i = np.clip(np.searchsorted(xs, x) - 1, 0, len(xs) - 2)
    h = xs[1:] - xs[:-1]
    s = (ys[1:] - ys[:-1]) / h
    m = np.empty_like(ys)
    m[0], m[-1] = s[0], s[-1]
    if len(ys) > 2:
        p = s[:-1] * s[1:]
        m[1:-1] = np.where(p > 0, 2 * p / np.where(s[:-1] + s[1:] == 0, 1, s[:-1] + s[1:]), 0)
    t = np.clip((x - xs[i]) / h[i], 0, 1)
    t2, t3 = t * t, t * t * t
    return ((2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * h[i] * m[i]
            + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * h[i] * m[i + 1]).astype(F)


curve = _curve


def prism(P, axis, points, lo=-1e3, hi=1e3, r=0.0):
    """Polígono convexo (pontos nos outros dois eixos, em ordem) esticado ao longo de `axis` de lo a hi."""
    k = 'xyz'.index(axis)
    o = [i for i in range(3) if i != k]
    pts = np.asarray(points, F)
    area = np.sum(pts[:, 0] * np.roll(pts[:, 1], -1) - np.roll(pts[:, 0], -1) * pts[:, 1])
    if area < 0:
        pts = pts[::-1]
    d = np.maximum(lo - P[:, k], P[:, k] - hi)
    for a, b in zip(pts, np.roll(pts, -1, 0)):
        e = b - a
        n = np.array([e[1], -e[0]], F) / np.hypot(*e)
        d = smax(d, (P[:, o[0]] - a[0]) * n[0] + (P[:, o[1]] - a[1]) * n[1], r)
    return d


def mirror(P):
    """Espelha no lado esquerdo/direito (x)."""
    Q = P.copy()
    Q[:, 0] = np.abs(Q[:, 0])
    return Q


class Build:
    """Junta peças guardando de que material é cada ponto."""

    def __init__(self, P):
        self.P = P
        self.d = np.full(len(P), 1e3, F)
        self.m = np.zeros(len(P), np.int8)

    def add(self, d, material, k=0.0):
        self.m = np.where(d < self.d, np.int8(material), self.m)
        self.d = smin(self.d, d, k).astype(F)
        return self

    def cut(self, d, k=0.0, material=None):
        if material is not None:
            self.m = np.where(-d > self.d - 0.0005, np.int8(material), self.m)
        self.d = smax(self.d, -d, k).astype(F)
        return self

    def done(self):
        return self.d, self.m


def pedras(x, z, per_meter, seed=0, period=8):
    """Mosaico de pedras irregulares no chão (Voronoi), que emenda a cada `period` metros.
    Devolve (distância até a junta, número 0..1 da pedra)."""
    px, pz = x * per_meter, z * per_meter
    ix, iz = np.floor(px).astype(np.int32), np.floor(pz).astype(np.int32)
    n = int(per_meter * period)
    first = np.full(len(x), 9.0, F)
    second = first.copy()
    which = np.zeros(len(x), F)
    for ox in (-1, 0, 1):
        for oz in (-1, 0, 1):
            cx, cz = ix + ox, iz + oz
            hx, hz = (cx % n), (cz % n)
            a = _LATTICE[hx & 63, hz & 63, (seed + (hx >> 6) * 5 + (hz >> 6) * 11) & 63]
            c = _LATTICE[hz & 63, (seed + 17 + (hx >> 6)) & 63, hx & 63]
            d = np.hypot(cx + 0.5 + (a - 0.5) * 0.7 - px, cz + 0.5 + (c - 0.5) * 0.7 - pz)
            closer = d < first
            second = np.where(closer, first, np.minimum(second, d))
            which = np.where(closer, (a * 7.13 + c * 3.77) % 1, which)
            first = np.where(closer, d, first)
    return (second - first) / per_meter * 0.5, which


def emenda(P, base=8, octaves=4, seed=0):
    """fbm que se repete a cada 8 m (base múltiplo de 8): peças de chão emendam sem costura."""
    out, amp, total, s = 0.0, 1.0, 0.0, base
    for o in range(octaves):
        # A treliça tem 64 células: a 8 por metro são 8 m exatos.
        out = out + noise(P, s, 0) * amp if seed == 0 else out + noise(P + np.array([0, seed * 0.37, 0], F), s, 0) * amp
        total += amp
        amp *= 0.5
        s *= 2
    return out / total
