"""Pintura por material, igual para todas as peças do mundo: cada modelo só diz a cor e o tipo.
tabela = {MATERIAL: (tipo, cor escura, cor clara, opções)}; as cores são de luz (lineares).
Tipos: tinta, ferro, plastico, madeira, concreto, borracha, pano, lixo, vidro."""
import numpy as np
from formas import F, fbm, mix, noise, smooth, v

AREIA = v(0.235, 0.182, 0.124)
FERRUGEM = (v(0.070, 0.024, 0.011), v(0.300, 0.118, 0.040))


def pintar(P, N, mat, ao, curv, tabela, poeira=0.5, barro=0.35):
    """poeira = o que assenta em cima; barro = altura (m) da sujeira que sobe do chão."""
    n = len(P)
    y = P[:, 1]
    size = max(np.ptp(P[:, 0]), np.ptp(P[:, 1]), np.ptp(P[:, 2]), 0.2)
    big, small = fbm(P, 3.2 / size + 0.8, 5, 1), fbm(P, 24 / size + 6, 5, 2)
    grit = noise(P, 230, 4)
    up = smooth(0.35, 0.9, N[:, 1])
    edge = np.clip(curv, 0, 1)
    dust = np.clip(up * poeira * smooth(0.25, 0.75, big * 0.6 + small * 0.4) * 1.5, 0, 0.85)
    mud = smooth(barro, 0.0, y + (small - 0.5) * barro * 0.9) if barro > 0 else np.zeros(n, F)
    color, rough, metal = np.zeros((n, 3), F), np.full(n, 0.9, F), np.zeros(n, F)
    rust_color = mix(FERRUGEM[0], FERRUGEM[1], np.clip(fbm(P, 60 / size + 20, 3, 11) * 1.3 - 0.15, 0, 1))
    drip = noise(P, (30, 1.8, 30), 9)
    for m, (kind, dark, light, opt) in tabela.items():
        s = mat == m
        if not s.any():
            continue
        dark, light = v(*dark), v(*light)
        r, k = np.full(n, 0.9, F), np.zeros(n, F)
        if kind == 'tinta':
            much = opt.get('ferrugem', 0.5)
            seed = 0.40 * edge + 0.42 * (1 - ao) + 0.30 * mud + 0.25 * smooth(0.6, 0.8, drip) + 0.55 * big + 0.35 * small
            cut = 1.22 - 0.42 * much
            rust = smooth(cut - 0.03, cut + 0.03, seed)
            halo = smooth(cut - 0.22, cut, seed) * (1 - rust)
            c = mix(dark, light, np.clip(up * 0.55 + (small - 0.5) * 0.9 + 0.35, 0, 1))
            c = mix(c, c * v(0.62, 0.42, 0.30), halo * 0.7)
            c = mix(c, rust_color, rust)
            r = 0.45 + 0.42 * rust + 0.15 * small
        elif kind == 'ferro':
            rust = np.clip(smooth(0.40, 0.62, small * 0.6 + big * 0.5 + 0.25 * (1 - ao)) * opt.get('ferrugem', 0.8), 0, 1)
            c = mix(mix(dark, light, np.clip(small + 0.5 * edge, 0, 1)), rust_color, rust)
            r, k = 0.48 + 0.40 * rust, 0.75 * (1 - rust)
        elif kind == 'plastico':
            c = mix(dark, light, np.clip(up * 0.45 + (small - 0.5) * 0.6 + 0.40 + 0.5 * edge, 0, 1))
            scuff = smooth(0.62, 0.72, fbm(P, (55, 9, 55), 3, 6))
            c = mix(c, c * 0.55, scuff * 0.5)
            r = 0.55 + 0.25 * small
        elif kind == 'madeira':
            axis = 'xyz'.index(opt.get('fibra', 'x'))
            scale = np.array([70.0, 70.0, 70.0], F)
            scale[axis] = 3.0
            fiber = fbm(P, scale, 3, 7)
            board = noise(P, 1.0 / opt.get('tabua', 0.1), 21)
            c = mix(dark, light, np.clip(fiber * 1.1 - 0.1 + (board - 0.5) * 0.5, 0, 1))
            c = mix(c, v(0.235, 0.215, 0.190) * (0.55 + 0.7 * fiber)[:, None], np.clip(opt.get('cinza', 0.5) * (0.5 + up * 0.6), 0, 0.9))
        elif kind == 'concreto':
            c = mix(dark, light, np.clip(small * 0.7 + grit * 0.4 - 0.05 + 0.3 * edge, 0, 1))
            c = mix(c, c * 0.45, smooth(0.6, 0.8, drip) * 0.4)
        elif kind == 'borracha':
            c = mix(dark, light, np.clip(small * 0.8 + 0.5 * edge, 0, 1))
        elif kind == 'pano':
            weave = noise(P, 420, 3)
            c = mix(dark, light, np.clip(weave * 0.3 + small * 0.7 + 0.3 * edge, 0, 1))
            stain = smooth(0.56, 0.66, big * 0.7 + small * 0.3)
            c = mix(c, c * v(0.45, 0.38, 0.30), stain * 0.7)
            r = np.full(n, 0.96, F)
        elif kind == 'lixo':
            c = mix(dark, light, np.clip(edge * 0.8 + small * 0.35, 0, 1))
            r = 0.30 + 0.35 * small
        else:
            c, r = mix(dark, light, small), 0.12 + 0.35 * small
        dirty = opt.get('sujeira', 1.0)
        c = mix(c, c * 0.30, np.clip((1 - ao) * 0.85, 0, 0.9))
        sand = AREIA * (0.75 + 0.5 * grit)[:, None]
        cover = np.clip(np.maximum(dust, mud * 0.55 * (0.5 + big)) * dirty, 0, 0.9)
        c = mix(c, sand, cover)
        color[s], rough[s], metal[s] = c[s], np.clip(r + 0.4 * cover, 0.1, 0.98)[s], (k * (1 - cover))[s]
    return color, rough, metal
