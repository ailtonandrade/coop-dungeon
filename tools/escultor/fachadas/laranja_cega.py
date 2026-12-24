"""Empena de tijolo furado, sem janela (lados e fundo)."""
from laranja import *


def shape(P, detail):
    b = Build(P)
    muro(b, P, detail)
    return b.done()


paint = pinta
