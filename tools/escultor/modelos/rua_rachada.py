"""Rua, variação "rachada" (ver rua.py)."""
import rua
from rua import AO_STEPS, CHAO, EDGE, ENCAIXE, FINE, GRID, HI, LO, SIZE, TEXEL, TOM, TRIS  # noqa: F401


def shape(P, detail):
    return rua.shape(P, detail, 'rachada')


def paint(P, N, mat, ao, curv):
    return rua.paint(P, N, mat, ao, curv, 'rachada')
