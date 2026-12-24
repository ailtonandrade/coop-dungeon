"""Capacetes, bonés e gorros que o boneco veste. Espaço da CABEÇA padrão: origem no meio do crânio na
altura da sobrancelha, +z para o rosto. O jogo estica a peça para a cabeça medida de cada corpo
(items/wearing/fitted_headgear.gd); por isso RX, RY e RZ são os de Headgear.MODEL_FIT.
Referências: topo do crânio y = 0,095; olhos -0,029; orelhas (±0,107, -0,04); ponta do nariz z = 0,123;
queixo -0,13."""
import numpy as np
from formas import *
from materiais import pintar

RX, RY, RZ = 0.1124, 0.1137, 0.1272
CASCO, PANO, BORRACHA, METAL, VIDRO, PLACA, LUZ, FITA, LUZ2 = range(9)


def angulo(P):
    """Direção em volta da cabeça: 0 = frente, pi = nuca."""
    return np.abs(np.arctan2(P[:, 0], P[:, 2]))


def casca(P, folga, alto=1.0):
    """Superfície do crânio com folga: domo em cima, parede reta embaixo da sobrancelha."""
    r = np.array([RX + folga, RY * alto + folga, RZ + folga], F)
    Q = P.copy()
    Q[:, 1] = np.maximum(Q[:, 1], 0)
    k = np.linalg.norm(Q / r, axis=1)
    g = np.linalg.norm(Q / (r * r), axis=1)
    return (k * (k - 1) / np.maximum(g, 1e-6)).astype(F)


def borda(P, frente, lado, nuca):
    """Altura da borda em cada direção."""
    a = angulo(P)
    return mix1(mix1(frente, lado, smooth(0.55, 1.15, a)), nuca, smooth(1.8, 2.5, a))


def mix1(a, b, t):
    return a + (b - a) * t


def oco(d, P, rim):
    """Corta na borda e abre o miolo (que fica dentro da cabeça)."""
    d = smax(d, rim - P[:, 1], 0.004)
    return smax(d, -(ellipsoid(P, (0, -0.03, 0), (RX * 0.80, RY * 0.95, RZ * 0.80))), 0.004)


def cinta(P, folga, y, meia, grossura, alto=1.0):
    """Fita em volta da cabeça na altura y (número ou por ponto)."""
    return smax(np.abs(casca(P, folga, alto)) - grossura, np.abs(P[:, 1] - y) - meia, 0.002)


def chip(b, P, c, giro, lado=0.021):
    """Placa com processador, trilhas e luzes, virada para fora. giro em graus em volta de y."""
    Q = rot(P, c, 'y', giro)
    b.add(box(Q, (0, 0, 0), (lado, lado * 0.8, 0.0035), 0.002), PLACA)
    b.add(box(Q, (0, 0, 0.0045), (lado * 0.48, lado * 0.42, 0.0035), 0.0015), BORRACHA)
    b.add(box(Q, (0, 0, 0.0085), (lado * 0.22, lado * 0.18, 0.0012), 0.0005), LUZ)
    for s in (-1, 1):
        b.add(box(Q, (s * lado * 0.76, 0, 0.004), (lado * 0.10, lado * 0.55, 0.0025), 0.001), METAL)
        b.add(ellipsoid(Q, (s * lado * 0.62, lado * 0.60, 0.004), (0.0030, 0.0030, 0.0030)), LUZ2)
