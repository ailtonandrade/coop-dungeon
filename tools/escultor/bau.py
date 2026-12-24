"""Caixa de saque: baú de ferramentas de chapa, tampa com fecho e alças. O tamanho vem de fora."""
import numpy as np
from formas import *
from materiais import pintar

PAINT, STEEL, BLACK = range(3)
TALL, DEEP = 0.400, 0.225


def forma(P, detail, half):
    b = Build(P)
    M = mirror(P)
    x, y, z = P.T
    body = box(P, (0, 0.135, 0), (half - 0.008, 0.122, DEEP - 0.008), 0.014)
    lid = box(P, (0, 0.327, 0), (half, 0.066, DEEP), 0.022)
    for s in (0.30, 0.62):
        lid = smin(lid, box(M, (half * s, 0.394, 0), (0.026, 0.008, DEEP - 0.045), 0.006), 0.008)
    if detail:
        dent = 0.006 * smooth(0.10, 0.0, np.linalg.norm(P - v(half * 0.5, 0.17, DEEP), axis=1)) + (noise(P, 6, 3) - 0.5) * 0.007
        rib = smooth(0.35, 0.15, np.abs((x / (half * 0.42)) % 1 - 0.5)) * (y > 0.05) * (y < 0.23) * (np.abs(z) > DEEP - 0.03)
        body, lid = body + dent + 0.006 * rib, lid + dent + (fbm(P, 40, 3, 4) - 0.5) * 0.002
    b.add(body.astype(F), PAINT)
    b.add(lid.astype(F), PAINT, 0.004)
    # Cantoneiras, cintas, dobradiças, fecho com cadeado e alças.
    b.add(np.maximum(box(M, (half - 0.020, 0.135, 0), (0.030, 0.136, DEEP + 0.004), 0.012), -box(M, (half - 0.040, 0.135, 0), (0.060, 0.090, DEEP - 0.030))).astype(F), STEEL)
    strap = np.maximum(box(P, (0, 0.20, 0), (half * 2, 0.207, DEEP + 0.005), 0.024), np.abs(np.abs(x) - half * 0.62) - 0.017)
    b.add(np.maximum(strap, np.abs(y - 0.262) * -1 + 0.004).astype(F), STEEL)
    b.add(box(P, (0, 0.285, DEEP + 0.004), (0.036, 0.048, 0.008), 0.003), STEEL)
    b.add(box(P, (0, 0.225, DEEP + 0.016), (0.022, 0.019, 0.010), 0.005), BLACK)
    b.add(np.maximum(np.abs(np.hypot(x, y - 0.243) - 0.015) - 0.0035, np.abs(z - DEEP - 0.016) - 0.0035).astype(F), STEEL)
    b.add(box(M, (half + 0.001, 0.17, 0), (0.005, 0.038, 0.070), 0.003), STEEL)
    b.add(capsule(M, (half + 0.020, 0.155, -0.048), (half + 0.020, 0.155, 0.048), 0.0085), BLACK)
    for s in (-0.050, 0.050):
        b.add(capsule(M, (half, 0.178, s), (half + 0.020, 0.155, s), 0.0065), STEEL)
    return b.done()


def pintura(P, N, mat, ao, curv, dark, light):
    return pintar(P, N, mat, ao, curv, {PAINT: ('tinta', dark, light, {'ferrugem': 0.85}),
                                       STEEL: ('ferro', (0.10, 0.095, 0.09), (0.26, 0.25, 0.235), {'ferrugem': 0.6}),
                                       BLACK: ('plastico', (0.02, 0.019, 0.018), (0.07, 0.066, 0.06), {})}, barro=0.10)
