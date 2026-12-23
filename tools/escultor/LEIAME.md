# Escultor: os modelos próprios do Corrumpted

Os modelos são **código nosso**: cada um é um arquivo em `modelos/` que descreve a forma por medidas
(em metros) e a pintura por material. Nada vem de pacote de terceiros. Mudou o arquivo, gera de novo.

```
export G=<caminho do Godot>
python tools/escultor/espia.py <modelo> saida.png        # olhada rápida, não gera nada
python tools/escultor/esculpir.py <modelo> rapido        # rascunho no jogo
python tools/escultor/esculpir.py <modelo>               # versão final (1 a 6 min)
"$G" --path . -s tools/escultor/vitrine.gd -- saida.png res://assets/proprios/<modelo>.res <atual.tscn>
```

Precisa de Python com numpy, scipy e Pillow. Caminho: forma → malha cheia (centenas de milhares de
triângulos) → malha leve com LOD → cor, relevo e oclusão/rugosidade/metal assados da cheia na leve →
`assets/proprios/<modelo>.res`.

## Um modelo novo
`shape(P, detail)` devolve a distância até a superfície e o material; `paint(...)` devolve cor,
rugosidade e metal. `LO`/`HI` = caixa, `GRID` = passo da malha, `TRIS` = triângulos finais, `SIZE` =
textura. `detail=False` é a forma sem miudeza (costura, poro), que só entra na textura.

Quem usa o esqueleto do jogo define também `skin(pos, idx)`: `ossos.py` dá os pesos por medida, na
pose de ligação dos 62 ossos, e o corpo novo recebe todas as animações que já existem.

## Ver no jogo
`tools/bench/piloto.gd` monta a mesma rua com os modelos de hoje (`novo=0`) ou os próprios (`novo=1`),
nas duas câmeras (`cam=behind|iso`); com `medir` e sem `--fixed-fps`, dá quadro, FPS e memória de vídeo.
