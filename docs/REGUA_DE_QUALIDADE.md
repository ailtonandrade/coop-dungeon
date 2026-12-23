# Régua de qualidade

Decisão do dono (23/12/2026): o Corrumpted mira **Fallout 4** e **The Division 2** em gráfico, movimento, clima e modelos, em cima da nossa lore ([LORE.md](LORE.md), [IDENTIDADE.md](IDENTIDADE.md)). O trabalho não termina enquanto o jogo não chegar nesse nível. Toda entrega é comparada com esta página antes de ser dada por pronta.

## Movimento
- O corpo responde na hora: sem drift ao trocar de direção, sem correr parado contra parede, pé plantado.
- O movimento sai do **formato do obstáculo**, não do nome dele: degrau, passar por cima apoiando as mãos, subir, pendurar, descer. Regras em fichas (`player/traversal/moves/`), nunca exceção para um objeto.
- Mão e pé encostam na superfície; nada atravessa o corpo.
- Morte, impacto e arma reagem à direção e à força do golpe.

## Modelos
- **Próprios**, sem asset de terceiros. São esculpidos por código em `tools/escultor/` e saem em `assets/proprios/`.
- O realismo vem de forma, proporção e material (gasto na quina, sujeira no canto, ferrugem, costura, dobra), assado em textura. O polígono fica baixo.
- Orçamento por modelo na distância de jogo: arma até 4 mil triângulos, pessoa vestida até 12 mil, carro até 8 mil, peça de cenário até 1,5 mil. Um material por modelo sempre que der.
- Escala real, em metros.

## Clima
- Ferro-velho brasileiro depois do colapso: seco, poeira, metal, concreto, gambiarra. Sem água e sem árvore viva. Paleta sóbria; a cor forte é de neon, chip e perigo.
- Luz com hora do dia, neblina de poeira e sombra de contato. O mundo conta história pelos objetos.

## Desempenho
- O PC de referência é o do dono (i5-10210U com vídeo Intel UHD). Perfil leve: 30 FPS firmes, **sem câmera lenta**. Perfil alto: para placa de vídeo dedicada.
- Beleza que derruba o perfil leve não entra nele.

## Como conferir
1. Rodar o jogo de verdade, na terceira pessoa e na isométrica, e olhar as imagens.
2. Medir antes e depois (`tools/bench/`).
3. Rodar os testes do [HANDOFF.md](../HANDOFF.md).
4. Colocar lado a lado com a régua e anotar o que ainda falta.
