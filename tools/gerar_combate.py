#!/usr/bin/env python3
"""Sons de combate do jogo (audio/sfx): tiros, golpes, impactos. Feitos por física, não por "efeito":

- tiro: a onda de pressão do cano (sobe em microssegundos, cai e puxa para baixo do zero), o jato de
  gás turbulento atrás dela, o estalo da bala supersônica (só o rifle), a batida no chão a poucos
  milissegundos, o ferro da arma trabalhando e a rua devolvendo o som: paredes a distâncias
  diferentes e uma cauda em que o agudo morre antes do grave;
- golpe no ar: só vento em volta da lâmina e pano da roupa, sem apito nem varredura de "laser";
- impacto: corpo (baque grave curto), roupa/couro (estalo largo) e o que quebra ou rasga por
  baixo (grãos). Sem nota musical nenhuma.

Rodar (Python 3 com numpy e scipy, e o ffmpeg no PATH):
    python tools/gerar_combate.py [pasta de saída]
"""
import os
import sys

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gerar_sons import RATE, SFX, save as write  # noqa: E402


def n_of(seconds):
    return int(seconds * RATE)


def band(x, low=None, high=None, order=2):
    if low and high:
        return sosfilt(butter(order, [low, high], "band", fs=RATE, output="sos"), x)
    if low:
        return sosfilt(butter(order, low, "high", fs=RATE, output="sos"), x)
    return sosfilt(butter(order, high, "low", fs=RATE, output="sos"), x)


def decay(seconds, tau, attack=0.0002):
    x = np.arange(n_of(seconds)) / RATE
    return np.minimum(x / attack, 1.0) * np.exp(-x / tau)


def add(out, x, start, gain=1.0):
    i = n_of(start)
    end = min(len(out), i + len(x))
    if end > i:
        out[i:end] += x[: end - i] * gain


def blast_wave(tau, seconds):
    """Onda de explosão (Friedlander): pico instantâneo, queda e fase negativa."""
    x = np.arange(n_of(seconds)) / RATE
    return (1.0 - x / tau) * np.exp(-1.1 * x / tau)


def grains(r, seconds, count, low, high, tau, when):
    """Pequenas quebras (osso, couro, caco): grãos de ruído em instantes sorteados."""
    out = np.zeros(n_of(seconds))
    for _ in range(count):
        g = band(r.normal(0, 1, n_of(tau * 6)), r.uniform(low, low * 1.6), r.uniform(high * 0.6, high)) * decay(tau * 6, tau)
        add(out, g, when(r), r.uniform(0.25, 1.0))
    return out


def street(r, seconds, size=1.0):
    """Resposta da rua: chão, fachadas perto e longe, e a cauda que escurece com o tempo."""
    n = n_of(seconds)
    ir = np.zeros(n)
    for _ in range(9):
        when = r.uniform(0.012, 0.13) * size
        hit = band(r.normal(0, 1, n_of(0.006)), high=r.uniform(2200, 5200)) * decay(0.006, 0.0015)
        add(ir, hit, when, 0.16 * np.exp(-when / (0.07 * size)))
    for when, gain in ((0.19, 0.022), (0.31, 0.014), (0.52, 0.008)):
        smear = band(r.normal(0, 1, n_of(0.05)), high=1500) * decay(0.05, 0.014, 0.004)
        add(ir, smear, when * size * r.uniform(0.9, 1.1), gain)
    x = np.arange(n) / RATE
    for low, high, t60, gain in ((90, 300, 1.3, 0.0030), (300, 1200, 1.4, 0.0048), (1200, 4000, 0.8, 0.0036), (4000, 9000, 0.35, 0.0022)):
        ir += band(r.normal(0, 1, n), low, high) * np.exp(-6.9 * x / (t60 * size)) * np.minimum(x / 0.03, 1.0) * gain
    return ir


def clack(r, freqs, seconds=0.05, tau=0.006):
    """Ferro contra ferro dentro da arma: seco, vários modos que não combinam e morrem logo."""
    x = np.arange(n_of(seconds)) / RATE
    out = band(r.normal(0, 1, len(x)), 1800, 7500) * decay(seconds, tau * 0.35)
    for f in freqs:
        out += 0.22 * np.sin(2 * np.pi * f * r.uniform(0.97, 1.03) * x + r.uniform(0, 6)) * decay(seconds, tau)
    return out


def shot(seed, tau, gas, thump, crack, tail, seconds, size, action):
    """tau: duração (s) da onda do cano. gas: queda (s) do jato. thump: peso do grave. crack: estalo
    supersônico. tail: volume da rua (pico, contra 1 do tiro). action: [(quando, volume)] do ferro da arma."""
    r = np.random.default_rng(seed)
    dry = np.zeros(n_of(0.45))
    wave = blast_wave(tau, tau * 9)
    add(dry, wave, 0.0, 1.0)
    # O chão devolve a mesma onda pouco depois, mais escura.
    add(dry, band(wave, high=3500), r.uniform(0.0036, 0.0052), 0.55)
    # Gás: ruído largo que escurece enquanto cai (três faixas, a de cima morre primeiro).
    n = n_of(0.45)
    for low, high, k, gain in ((110, 500, 1.3, 1.1), (500, 2400, 1.0, 1.25), (2400, 11000, 0.55, 0.9)):
        add(dry, band(r.normal(0, 1, n), low, high) * decay(0.45, gas * k, 0.0004), 0.0002, gain * 0.62)
    x = np.arange(n_of(0.3)) / RATE
    f = 82 + 90 * np.exp(-x / 0.018)
    add(dry, np.sin(2 * np.pi * np.cumsum(f) / RATE) * decay(0.3, 0.05 + 0.02 * thump, 0.0015), 0.0008, 0.42 * thump)
    if crack:
        nwave = np.concatenate([np.linspace(1, -1, n_of(0.00035)), np.zeros(8)])
        add(dry, nwave, 0.0, crack)
        add(dry, band(r.normal(0, 1, n_of(0.012)), 3000, 14000) * decay(0.012, 0.0022), 0.0, crack * 0.5)
    # O microfone satura: é o que dá o "soco" de um tiro gravado de perto.
    # Abaixo de 65 Hz nenhuma caixa de notebook toca: só rouba volume do resto.
    dry = band(dry, low=65)
    dry = np.tanh(dry * 2.4) / np.tanh(2.4)
    out = np.zeros(n_of(seconds))
    add(out, dry, 0.0, 1.0)
    wet = fftconvolve(dry, street(r, seconds, size))
    add(out, wet / np.max(np.abs(wet)), 0.0, tail)
    for when, gain in action:
        add(out, clack(r, (1130, 1870, 2690, 4210)), when, gain)
    return np.tanh(out * 1.25)


def swing(seed, seconds, low, high, cloth):
    """Vento da lâmina: turbulência que acelera e passa (nada de assobio)."""
    r = np.random.default_rng(700 + seed)
    n = n_of(seconds)
    k = np.linspace(0, 1, n)
    speed = np.exp(-((k - 0.52) / 0.17) ** 2)
    out = np.zeros(n)
    noise = r.normal(0, 1, n)
    # Cada faixa aparece só quando a lâmina está rápida o bastante para ela.
    for i, f in enumerate(np.geomspace(low, high, 6)):
        out += band(noise, f * 0.62, f * 1.6) * speed ** (1.0 + i * 0.75) * (0.80 ** i)
    flutter = band(r.normal(0, 1, n), high=38)
    out *= 1.0 + 0.45 * flutter / np.max(np.abs(flutter))
    rub = band(r.normal(0, 1, n), 700, 3800) * np.exp(-((k - 0.27) / 0.12) ** 2)
    rub *= 0.35 + np.abs(band(r.normal(0, 1, n), high=60)) * 9.0
    return out / np.max(np.abs(out)) + cloth * rub / np.max(np.abs(rub))


def hit_flesh(seed, heavy=False, blade=True):
    r = np.random.default_rng(800 + seed)
    total = 0.42 if heavy else 0.3
    out = np.zeros(n_of(total))
    x = np.arange(n_of(0.22)) / RATE
    f0, f1 = (62, 95) if heavy else (78, 120)
    f = r.uniform(f0, f0 * 1.15) + f1 * np.exp(-x / 0.009)
    add(out, np.sin(2 * np.pi * np.cumsum(f) / RATE) * decay(0.22, 0.026 if heavy else 0.017, 0.0008), 0.0, 1.0)
    # Massa do corpo: grave sujo, sem nota.
    add(out, band(r.normal(0, 1, n_of(0.18)), 70, 420) * decay(0.18, 0.030 if heavy else 0.020, 0.001), 0.0, 2.6)
    # Roupa e couro: estalo largo e curto.
    add(out, band(r.normal(0, 1, n_of(0.06)), 500, 3600) * decay(0.06, 0.009, 0.0003), 0.0, 1.3)
    if blade:
        # Lâmina entrando: rasgo curto, molhado, logo depois do baque.
        n = n_of(0.11)
        rip = band(r.normal(0, 1, n), 900, 5200) * decay(0.11, 0.028, 0.006)
        rip *= 0.25 + np.abs(band(r.normal(0, 1, n), high=180)) * 6.0
        add(out, rip / np.max(np.abs(rip)), 0.006, 0.38)
    out += grains(r, total, 16 if heavy else 9, 500, 4200, 0.0016, lambda q: q.exponential(0.028) + 0.003) * (0.55 if heavy else 0.36)
    return np.tanh(out * 1.7)


def hit_metal(seed, heavy=False):
    """Golpe em lataria ou carcaça: chapa abafada pelo que tem atrás. Bate e morre, não vira sino."""
    r = np.random.default_rng(900 + seed)
    total = 0.5 if heavy else 0.36
    out = np.zeros(n_of(total))
    x = np.arange(n_of(total)) / RATE
    add(out, band(r.normal(0, 1, n_of(0.03)), 900, 9000) * decay(0.03, 0.0035), 0.0, 1.0)
    base = r.uniform(170, 215) if heavy else r.uniform(240, 310)
    for i in range(26):
        ratio = r.uniform(1.0, 17.0)
        tau = (0.060 if heavy else 0.042) / (1.0 + ratio * 0.16)
        out += 0.30 / (1.0 + ratio * 0.10) * np.sin(2 * np.pi * base * ratio * x + r.uniform(0, 6.28)) * np.exp(-x / tau) * r.uniform(0.3, 1.0)
    add(out, band(r.normal(0, 1, n_of(0.12)), 80, 380) * decay(0.12, 0.022), 0.0, 1.5 if heavy else 1.0)
    out += grains(r, total, 10, 1500, 7000, 0.0012, lambda q: q.uniform(0.02, 0.2)) * 0.16
    return np.tanh(out * 1.5)


def bullet_body(seed):
    r = np.random.default_rng(1000 + seed)
    out = np.zeros(n_of(0.22))
    add(out, band(r.normal(0, 1, n_of(0.09)), 90, 700) * decay(0.09, 0.014), 0.0, 1.6)
    add(out, band(r.normal(0, 1, n_of(0.03)), 1200, 6000) * decay(0.03, 0.0028), 0.0, 0.9)
    out += grains(r, 0.22, 8, 600, 3000, 0.002, lambda q: q.exponential(0.02) + 0.004) * 0.35
    return np.tanh(out * 1.8)


def bullet_wall(seed):
    """Bala no concreto: estalo seco, pó e lascas caindo."""
    r = np.random.default_rng(1100 + seed)
    out = np.zeros(n_of(0.6))
    add(out, band(r.normal(0, 1, n_of(0.03)), 700, 11000) * decay(0.03, 0.003), 0.0, 1.3)
    add(out, band(r.normal(0, 1, n_of(0.08)), 150, 900) * decay(0.08, 0.012), 0.0, 1.2)
    add(out, band(r.normal(0, 1, n_of(0.35)), 1500, 7000) * decay(0.35, 0.06, 0.004), 0.004, 0.14)
    out += grains(r, 0.6, 14, 1800, 9000, 0.0014, lambda q: 0.05 + q.exponential(0.12)) * 0.22
    return np.tanh(out * 1.5)


def make(folder):
    from concurrent.futures import ThreadPoolExecutor
    pool = ThreadPoolExecutor(3)
    todo = []

    def save(*args):
        todo.append(pool.submit(write, *args))
    for i in range(3):
        save(folder, "shot_9mm_%d" % (i + 1), shot(10 + i, 0.0011, 0.016, 0.8, 0.0, 0.24, 1.5, 0.85, [(0.055, 0.05), (0.082, 0.04)]))
        save(folder, "shot_rifle_%d" % (i + 1), shot(20 + i, 0.0021, 0.030, 1.25, 1.1, 0.36, 2.4, 1.25, []))
        save(folder, "shot_shotgun_%d" % (i + 1), shot(30 + i, 0.0029, 0.040, 1.6, 0.0, 0.34, 2.1, 1.1, []))
    for i in range(4):
        save(folder, "swing_%d" % (i + 1), swing(i, 0.27 + 0.02 * i, 170, 1500, 0.22), 0.7)
        save(folder, "hit_%d" % (i + 1), hit_flesh(i))
        save(folder, "hit_metal_%d" % (i + 1), hit_metal(i))
    for i in range(2):
        save(folder, "swing_heavy_%d" % (i + 1), swing(20 + i, 0.4, 110, 1050, 0.28), 0.75)
        save(folder, "hit_heavy_%d" % (i + 1), hit_flesh(20 + i, True))
        save(folder, "hit_metal_heavy_%d" % (i + 1), hit_metal(20 + i, True))
    for i in range(3):
        save(folder, "bullet_body_%d" % (i + 1), bullet_body(i))
        save(folder, "bullet_wall_%d" % (i + 1), bullet_wall(i))
    for task in todo:
        task.result()


if __name__ == "__main__":
    make(sys.argv[1] if len(sys.argv) > 1 else SFX)
