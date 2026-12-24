"""Rua, variação "reta" (ver rua.py)."""
import rua
from rua import AO_STEPS, CHAO, EDGE, ENCAIXE, FINE, GRID, HI, LO, SIZE, TEXEL, TOM, TRIS  # noqa: F401


def shape(P, detail):
    return rua.shape(P, detail, 'reta')


def paint(P, N, mat, ao, curv):
    return rua.paint(P, N, mat, ao, curv, 'reta')
