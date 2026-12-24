"""Contêiner vermelho (ver conteiner.py)."""
import conteiner
from conteiner import shape  # noqa: F401

LO, HI = (-2.92, -0.01, -1.33), (2.90, 2.64, 1.33)
GRID, TRIS, SIZE, TEXEL = 0.026, 3200, 2048, 0.03
FINE, EDGE, AO_STEPS = 0.003, 0.016, (0.02, 0.05, 0.12, 0.28)


def paint(P, N, mat, ao, curv):
    return conteiner.paint(P, N, mat, ao, curv, (0.135, 0.026, 0.018), (0.245, 0.062, 0.042))
