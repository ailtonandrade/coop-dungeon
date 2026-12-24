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

`esculpir.py` aceita vários modelos de uma vez (importa uma vez só, no fim). Outras ferramentas:
- `fachada.py <andar|terreo>`: textura de fachada que se repete; `predio.gd` monta os três prédios com ela.
- `colisao.gd -- <modelo>`: colisão enxuta (`_colisao.res`) a partir da malha.
- `trocar.py`: põe os modelos prontos no lugar dos antigos no mapa e nos itens.

Precisa de Python com numpy, scipy e Pillow. Caminho: forma → malha cheia (centenas de milhares de
triângulos) → malha leve com LOD → cor, relevo e oclusão/rugosidade/metal assados da cheia na leve →
`assets/proprios/<modelo>.res`.

## Um modelo novo
`shape(P, detail)` devolve a distância até a superfície e o material; `paint(...)` devolve cor,
rugosidade e metal. `LO`/`HI` = caixa, `GRID` = passo da malha, `TRIS` = triângulos finais, `SIZE` =
textura. `CHAO = (xs, zs)` faz peça de chão direto da altura (ruas, piso). `detail=False` é a forma sem miudeza (costura, poro), que só entra na textura.

Quem usa o esqueleto do jogo define também `skin(pos, idx)`: `ossos.py` dá os pesos por medida, na
pose de ligação dos 62 ossos, e o corpo novo recebe todas as animações que já existem.

## Ver no jogo
`tools/bench/piloto.gd` monta a mesma rua com os modelos de hoje (`novo=0`) ou os próprios (`novo=1`),
nas duas câmeras (`cam=behind|iso`); com `medir` e sem `--fixed-fps`, dá quadro, FPS e memória de vídeo.

`tools/bench/mapa.gd` dá a volta por 6 lugares do mapa de verdade (foto e FPS) e `arsenal.gd` mostra cada
arma na mão. Medir na tomada: na bateria este notebook cai a menos da metade.

## Famílias
- `pessoa.py`: o catador (calça, bota e mãos servem para outros corpos: `pernas`, `maos`).
- `saqueador.py`: os inimigos das gangues, dois corpos e três cabeças que se combinam. Quem veste cada
  função é a tabela `STATS` de `enemies/enemy.gd` (`look`), montada por `enemies/enemy_look.gd`. Ver em
  fila no jogo: `tools/bench/saqueadores.gd`.
- `corrompido.py` (um corpo, duas cabeças) e `androide.py`: a luz vermelha não é da textura, é a tabela
  `LIGHTS` de `enemies/enemy_look.gd`.
- `mochila.py` e `capacete.py`: equipamento do herói. `tools/icones.gd` tira o ícone de cada um.
