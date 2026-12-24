"""Cabeça do Corrompido com o visor derretido (ver corrompido.py)."""
from ossos import skin as _skin
from corrompido import cabeca_visor as shape, paint  # noqa: F401

LO, HI = (-0.13, 1.46, -0.13), (0.13, 1.91, 0.21)
GRID, TRIS, SIZE, TEXEL = 0.0023, 4200, 1024, 0.003
FINE, EDGE, AO_STEPS = 0.0003, 0.0022, (0.0025, 0.007, 0.018, 0.04)


def skin(pos, idx):
    return _skin(pos, True)
