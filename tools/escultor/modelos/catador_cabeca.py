"""Cabeça do catador, com cabelo e barba (ver pessoa.py)."""
from ossos import skin as _skin
from pessoa import cabeca as shape, paint  # noqa: F401

LO, HI = (-0.11, 1.46, -0.10), (0.11, 1.89, 0.19)
GRID, TRIS, SIZE, TEXEL = 0.0021, 4200, 1024, 0.003
FINE, EDGE, AO_STEPS = 0.0003, 0.0022, (0.0025, 0.007, 0.018, 0.04)


def skin(pos, idx):
    return _skin(pos, True)
