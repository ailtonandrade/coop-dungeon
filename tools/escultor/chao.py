"""Chão da cidade: texturas que se repetem a cada 8 m (asfalto, laje quebrada, terra batida), o ruído
que o shader do chão usa e o mapa das ruas, desenhado do plano (world/cidade/plano.json).
Uso: python tools/escultor/chao.py [asfalto] [laje] [terra] [ruido] [plano]   (sem nada: tudo)
Sai em assets/proprios/chao_*.png. Cor: alfa = altura (0..1), para um material entrar pelas frestas do outro."""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from assar import srgb
from formas import F, mix, pedras, smooth, v

ROOT = Path(__file__).resolve().parent.parent.parent
OUT = ROOT / 'assets' / 'proprios'
SIZE, METERS = 2048, 8.0
_AXIS = (np.arange(SIZE) + 0.5) / SIZE * METERS
X, Z = (a.astype(F) for a in np.meshgrid(_AXIS, _AXIS))
_FREQ = np.hypot(*np.meshgrid(np.fft.rfftfreq(SIZE, METERS / SIZE), np.fft.fftfreq(SIZE, METERS / SIZE)))


def nuvem(wave, seed, slope=1.7, size=SIZE):
    """Ruído fractal que emenda, 0..1: `wave` = tamanho da maior mancha em metros."""
    rng = np.random.default_rng(seed)
    spectrum = np.fft.rfft2(rng.standard_normal((SIZE, SIZE)))
    keep = 1.0 / np.maximum(_FREQ, 1.0 / wave) ** slope * (_FREQ > 0.45 / wave)
    out = np.fft.irfft2(spectrum * keep, (SIZE, SIZE))
    return np.clip(0.5 + out / (out.std() * 5.0), 0, 1).astype(F)


def borra(img, meters):
    return np.fft.irfft2(np.fft.rfft2(img) * np.exp(-2 * (np.pi * _FREQ * meters) ** 2), (SIZE, SIZE)).astype(F)


def voronoi(per_meter, seed, warp=0.0, name=0):
    dx, dz = ((nuvem(1.0, seed + 70) - 0.5) * warp, (nuvem(1.0, seed + 71) - 0.5) * warp) if warp else (0, 0)
    d, which = pedras((X + dx).ravel(), (Z + dz).ravel(), per_meter, seed)
    return d.reshape(SIZE, SIZE), which.reshape(SIZE, SIZE)


def salva(name, color, height, normal_size=1024):
    """color linear (h, w, 3), height em metros."""
    step = METERS / SIZE
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * step)
    gz = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * step)
    shade = np.clip(1 + (height - borra(height, 0.03)) * 26, 0.45, 1.12) * np.clip(1 + (height - borra(height, 0.15)) * 7, 0.6, 1.08)
    lo, hi = np.percentile(height, (0.5, 99.5))
    alpha = np.clip((height - lo) / (hi - lo), 0, 1)
    rgb = srgb((color * shade[..., None]).reshape(-1, 3)).reshape(SIZE, SIZE, 3)
    Image.fromarray((np.clip(np.dstack([rgb, alpha]), 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(OUT / f'chao_{name}_cor.png')
    n = np.dstack([-gx, gz, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    img = Image.fromarray(((n * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8), 'RGB').resize((normal_size, normal_size), Image.BOX)
    img.save(OUT / f'chao_{name}_normal.png')
    print('CHAO', name, 'altura %.3f a %.3f' % (lo, hi), flush=True)


SAND = (v(0.150, 0.118, 0.084), v(0.275, 0.220, 0.158))


def asfalto():
    big, mid, fine = nuvem(5, 1), nuvem(0.8, 2), nuvem(0.10, 3, 1.0)
    d1, _ = voronoi(0.625, 3, 0.9)
    d2, _ = voronoi(5, 9, 0.12)
    stones, tone = voronoi(56, 5)
    worn = smooth(0.52, 0.62, big)
    crack = np.maximum(smooth(0.013, 0.003, d1 + (fine - 0.5) * 0.012), smooth(0.006, 0.001, d2) * worn)
    hole = smooth(0.735, 0.77, nuvem(1.7, 14) + (mid - 0.5) * 0.10)
    patch = smooth(0.0, 0.02, np.minimum(0.62 - np.abs(X - 2.3 + (mid - .5) * .1), 1.3 - np.abs(Z - 5.1 + (fine - .5) * .05)))
    patch = np.maximum(patch, smooth(0.0, 0.02, np.minimum(0.34 - np.abs(X - 6.1 + (mid - .5) * .06), 0.55 - np.abs(Z - 1.6))))
    grit = smooth(0.0, 0.006, stones) * (0.6 + 0.4 * tone)
    height = 0.003 * grit * (1 - patch * 0.7) + (big - 0.5) * 0.03 - 0.014 * crack * (1 - patch) - 0.035 * hole + 0.006 * patch
    c = mix(v(0.060, 0.059, 0.060), v(0.165, 0.158, 0.148), np.clip(grit * 0.5 + (mid - 0.5) * 0.9 + 0.15 + (fine - .5) * .5, 0, 1).ravel()).reshape(SIZE, SIZE, 3)
    oil = smooth(0.70, 0.80, nuvem(1.3, 15))
    c = c * (1 - 0.55 * oil)[..., None]
    c = np.where(patch[..., None] > 0.5, c * 0.52, c)
    sand = mix(*SAND, np.clip(fine * 0.7 + mid * 0.4, 0, 1).ravel()).reshape(SIZE, SIZE, 3)
    dust = np.clip(smooth(0.50, 0.80, nuvem(2.4, 16)) * 0.45 + 0.10 + hole * 0.7, 0, 0.9) * (0.6 + 0.6 * fine)
    c = c * (1 - np.clip(dust, 0, 1))[..., None] + sand * np.clip(dust, 0, 1)[..., None]
    c = c * (1 - 0.75 * crack * (1 - patch))[..., None]
    salva('asfalto', c, height)


def laje():
    """Pátio de concreto: placas de 2 m rachadas, afundadas, com terra e mato seco nas juntas."""
    big, mid, fine = nuvem(4, 21), nuvem(0.7, 22), nuvem(0.10, 23, 1.0)
    px, pz = X / 2.0, Z / 2.0
    ix, iz = np.floor(px).astype(int) % 4, np.floor(pz).astype(int) % 4
    rng = np.random.default_rng(5)
    level, tilt_x, tilt_z, tone = (rng.random((4, 4)) - 0.5 for _ in range(4))
    fx, fz = px % 1 - 0.5, pz % 1 - 0.5
    edge = (0.5 - np.maximum(np.abs(fx), np.abs(fz))) * 2.0 + (mid - 0.5) * 0.05
    d, shard = voronoi(0.75, 31, 0.7)
    d2, shard2 = voronoi(4, 33, 0.15)
    broken = smooth(0.50, 0.60, nuvem(3.0, 34) + (mid - 0.5) * 0.1)
    crack = np.maximum(smooth(0.016, 0.004, d + (fine - 0.5) * 0.01), smooth(0.020, 0.006, d2) * broken)
    slab = level[iz, ix] * 0.05 + tilt_x[iz, ix] * fx * 0.05 + tilt_z[iz, ix] * fz * 0.05
    slab = slab + (shard2 - 0.5) * 0.045 * broken + (shard - 0.5) * 0.012
    lost = smooth(0.66, 0.69, nuvem(2.2, 35) + (mid - 0.5) * 0.12)
    gap = np.maximum(smooth(0.035, 0.015, edge), np.maximum(crack, lost))
    pebbles, ptone = voronoi(20, 41)
    height = slab * (1 - lost) + (fine - 0.5) * 0.004 - 0.030 * gap + lost * (np.minimum(pebbles, 0.012) * 1.5 - 0.02)
    c = mix(v(0.135, 0.128, 0.115), v(0.310, 0.295, 0.265), np.clip(mid * 0.8 + (fine - 0.5) * 0.5 + tone[iz, ix] * 0.35 + (shard2 - .5) * .3 * broken, 0, 1).ravel()).reshape(SIZE, SIZE, 3)
    stain = smooth(0.58, 0.75, nuvem(1.8, 36))
    c = c * (1 - 0.42 * stain)[..., None] * v(1.0, 0.985, 0.95)
    sand = mix(*SAND, np.clip(fine * 0.6 + mid * 0.3 + (ptone - .5) * 0.7 * lost, 0, 1).ravel()).reshape(SIZE, SIZE, 3)
    weed = smooth(0.55, 0.7, nuvem(0.5, 37))[..., None]
    dirt = sand * (0.62 - 0.12 * weed) * (1 - weed * 0.35 * (1 - v(0.75, 0.86, 0.45)))
    k = np.clip(gap * 0.95 + smooth(0.55, 0.8, big) * 0.38 + 0.08, 0, 1)[..., None]
    salva('laje', c * (1 - k) + dirt * k, height)


def terra():
    """Terra batida com pedrisco, caco e marca de pneu."""
    big, mid, fine = nuvem(4, 51), nuvem(0.6, 52), nuvem(0.08, 53, 1.0)
    pebbles, tone = voronoi(28, 54)
    bigger, tone2 = voronoi(6, 56, 0.05)
    few = smooth(0.52, 0.70, nuvem(1.4, 57))
    stone = smooth(0.004, 0.012, pebbles) * (tone > 0.72 - 0.25 * few)
    rock = smooth(0.03, 0.06, bigger) * (tone2 > 0.93)
    crackle, _ = voronoi(3, 58, 0.25)
    dry = smooth(0.012, 0.003, crackle) * smooth(0.55, 0.7, big)
    height = (big - 0.5) * 0.06 + (mid - 0.5) * 0.03 + (fine - 0.5) * 0.006 + stone * 0.008 + rock * 0.022 - dry * 0.012
    c = mix(v(0.118, 0.092, 0.064), v(0.262, 0.210, 0.150), np.clip(mid * 0.7 + fine * 0.5 + (big - 0.5) * 0.4 - 0.1, 0, 1).ravel()).reshape(SIZE, SIZE, 3)
    pale = mix(v(0.17, 0.155, 0.135), v(0.36, 0.335, 0.295), ((tone * 7.3) % 1).ravel()).reshape(SIZE, SIZE, 3)
    k = np.maximum(stone * 0.8, rock)[..., None]
    c = c * (1 - k) + pale * k
    c = c * (1 - 0.45 * dry)[..., None]
    salva('terra', c, height)


def ruido():
    """RGBA de ruídos que emendam: manchas largas, médias, granulado, outra larga."""
    layers = [nuvem(8, 81, 1.6), nuvem(3, 82, 1.5), nuvem(0.6, 83, 1.1), nuvem(8, 84, 2.2)]
    img = np.dstack([np.asarray(Image.fromarray(a).resize((512, 512), Image.BOX)) for a in layers])
    img = np.clip((img - 0.5) * 1.6 + 0.5, 0, 1)
    Image.fromarray((img * 255 + 0.5).astype(np.uint8), 'RGBA').save(OUT / 'chao_ruido.png')
    print('CHAO ruido')


def plano():
    """1 pixel a cada 25 cm. R = distância até a beira da pista (0,5 = beira; escala 16 m), G/B = distância
    até o meio da rua que corre em x / em z (0..16 m), A = quanto o terreno é urbano (laje) ou terra."""
    plan = json.loads((ROOT / 'world/cidade/plano.json').read_text(encoding='utf-8'))
    x0, z0, w, h = plan['limites']
    n = 4
    x, z = np.meshgrid(x0 + (np.arange(w * n) + 0.5) / n, z0 + (np.arange(h * n) + 0.5) / n)
    edge = np.full(x.shape, 99.0)
    middle = {'x': np.full(x.shape, 16.0), 'z': np.full(x.shape, 16.0)}
    for road in plan['ruas']:
        along, across = (x, z) if road['eixo'] == 'x' else (z, x)
        off = np.abs(across - road['em'])
        past = np.maximum(road['de'] - along, along - road['ate'])
        # Beira: retângulo com ponta reta.
        d = np.hypot(np.maximum(off - road['meia'], 0), np.maximum(past, 0)) + np.minimum(np.maximum(off - road['meia'], past), 0)
        edge = np.minimum(edge, d)
        axis = middle[road['eixo']]
        axis[:] = np.where(past < 0, np.minimum(axis, off), axis)
    rng = np.random.default_rng(3)
    lump = np.zeros(x.shape)
    for size, amp in ((8, 1.0), (16, 0.6), (32, 0.35), (64, 0.2)):
        lump += amp * np.asarray(Image.fromarray(rng.random((size, size)).astype(np.float32)).resize((w * n, h * n), Image.BICUBIC))
    lump = (lump - lump.mean()) / lump.std()
    urban = np.clip(1.10 - edge / 34.0 + 0.32 * lump, 0, 1)
    for x1, z1, x2, z2, amount in plan.get('terreno', []):
        inside = np.minimum(np.minimum(x - x1, x2 - x), np.minimum(z - z1, z2 - z))
        k = np.clip(inside / 6 + 0.5, 0, 1)
        urban = urban * (1 - k) + amount * k
    img = np.dstack([0.5 + edge / 16, middle['x'] / 16, middle['z'] / 16, urban])
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA').save(OUT / 'chao_plano.png')
    print('CHAO plano', img.shape)


if __name__ == '__main__':
    for name in sys.argv[1:] or ['asfalto', 'laje', 'terra', 'ruido', 'plano']:
        globals()[name]()
