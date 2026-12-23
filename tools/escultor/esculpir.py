"""Escultor dos modelos próprios do jogo (sem asset de ninguém).
Uso: python tools/escultor/esculpir.py <modelo> [rapido]
O modelo é um arquivo em tools/escultor/modelos/ com:
  LO, HI (caixa em metros), GRID (m), TRIS, SIZE (textura), FINE, EDGE, AO_STEPS
  ENCAIXE (opcional: eixos em que a peça emenda com a vizinha)
  TOM (opcional: clareia ou escurece a pintura inteira)
  shape(P, detail) -> (distância, material)   paint(P, N, mat, ao, curv) -> (cor, aspereza, metal)
Sai em assets/proprios/<modelo>.res com as texturas do lado. GODOT aponta o executável."""
import importlib
import json
import os
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE / 'modelos')]
from assar import bake  # noqa: E402
from malha import contour, gradient  # noqa: E402

PROJECT = HERE.parent.parent
GODOT = os.environ.get('GODOT') or os.environ.get('G') or 'godot'


def godot(*args, script=True):
    command = [GODOT, '--headless', '--path', str(PROJECT)]
    command += ['-s', 'tools/escultor/monta.gd', '--', *map(str, args)] if script else list(args)
    out = subprocess.run(command, capture_output=True, text=True, encoding='utf-8', errors='replace', stdin=subprocess.DEVNULL)
    for line in (out.stdout + out.stderr).splitlines():
        if any(w in line for w in ('REDUZIU', 'MONTOU', 'SCRIPT ERROR', 'Parse Error', 'monta.gd')):
            print(line)


def compress(name):
    """Texturas comprimidas para a placa de vídeo e com mipmap (gastam um quarto da memória ou menos)."""
    for kind, normal in (('cor', 0), ('normal', 1), ('orm', 0)):
        path = PROJECT / 'assets' / 'proprios' / f'{name}_{kind}.png.import'
        text = path.read_text(encoding='utf-8')
        for key, value in (('compress/mode', 2), ('mipmaps/generate', 'true'), ('compress/normal_map', normal), ('detect_3d/compress_to', 0)):
            text = re.sub(rf'^{key}=.*$', f'{key}={value}', text, flags=re.M)
        path.write_text(text, encoding='utf-8', newline='\n')


def main(name, quick):
    model = importlib.import_module(name)
    start = time.time()
    clock = lambda what: print(f'[{time.time() - start:5.1f} s] {what}')
    base = lambda P: model.shape(P, False)
    V, T = contour(base, model.LO, model.HI, model.GRID * (1.5 if quick else 1.0))
    # Peça de encaixe: as pontas vão até a borda exata da caixa, sem fresta para a vizinha.
    for axis in getattr(model, 'ENCAIXE', ()):
        for edge in (model.LO[axis], model.HI[axis]):
            V[np.abs(V[:, axis] - edge) < model.GRID * 1.6, axis] = edge
    N = gradient(base, V, model.GRID * 0.3)
    clock(f'malha cheia: {len(T)} triângulos')
    work = Path(tempfile.gettempdir()) / f'escultor_{name}'
    work.mkdir(exist_ok=True)
    for file in work.iterdir():
        file.unlink()
    V.astype('<f4').tofile(work / 'v.bin')
    N.astype('<f4').tofile(work / 'n.bin')
    # O Godot usa a frente no sentido do relógio.
    T[:, [0, 2, 1]].astype('<i4').tofile(work / 't.bin')
    godot('reduz', work.as_posix(), name, model.TRIS, getattr(model, 'TEXEL', 0.01))
    read = lambda f, t, k: np.fromfile(work / f, t).reshape(-1, k)
    pos, nor, tan = read('lv.bin', '<f4', 3), read('ln.bin', '<f4', 3), read('lt.bin', '<f4', 4)
    uv, idx = read('lu.bin', '<f4', 2), read('li.bin', '<i4', 3)
    clock('malha leve com UV')
    if hasattr(model, 'skin'):
        names, bones, weights = model.skin(pos, idx)
        (work / 'ossos.json').write_text(json.dumps(names))
        bones.astype('<i4').tofile(work / 'lb.bin')
        weights.astype('<f4').tofile(work / 'lw.bin')
    out = PROJECT / 'assets' / 'proprios' / name
    bake(model, pos, nor, tan, uv, idx, model.SIZE // (4 if quick else 1), str(out), model.GRID * 3)
    clock('texturas assadas')
    godot('--import', script=False)
    compress(name)
    godot('--import', script=False)
    godot('monta', work.as_posix(), name)
    clock('pronto')


if __name__ == '__main__':
    main(sys.argv[1], 'rapido' in sys.argv[2:])
