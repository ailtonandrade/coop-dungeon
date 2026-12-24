"""Corpo do saqueador de casaco (ver saqueador.py)."""
from ossos import skin as _skin
from saqueador import corpo_casaco as shape, paint  # noqa: F401

LO, HI = (-0.85, -0.02, -0.20), (0.85, 1.60, 0.32)
GRID, TRIS, SIZE, TEXEL = 0.0050, 9000, 2048, 0.006
FINE, EDGE, AO_STEPS = 0.0009, 0.005, (0.006, 0.018, 0.045, 0.10)


def skin(pos, idx):
    return _skin(pos)
