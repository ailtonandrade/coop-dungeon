# Prompt para o Opus 5.6: movimentação completa AAA (Corrumpted)

Cole tudo abaixo da linha numa conversa nova (ou depois de trocar o modelo no seletor).

---

Você vai continuar o trabalho de movimentação do **Corrumpted**, um ARPG co-op em Godot 4.7.2.
Repositório: `D:\DEVELOPER NEW\coop-dungeon\coop-dungeon`. Leia o `HANDOFF.md` da raiz primeiro.
Responda sempre em português.

## O que eu (dono) quero

Movimentação no nível Ubisoft/Rockstar: escalar, descer, pular e virar fluidos e com sentido
físico, em **terceira pessoa E na isométrica** (teste as duas câmeras sempre; se testar só uma,
o trabalho não vale). Código legível e plugável, sem gambiarra nem remendo.

## Problemas em aberto (o que não ficou bom)

1. **Descer do carro dá um pulinho para cima antes de cair.** Andar para fora do capô toca o
   movimento `player/traversal/moves/descer_pulando.tres` (clipe `hop_down` →
   `mixamo/Jump_Down_Low`, começa em `start_at` 1.3). O caminho da bacia nesse trecho da
   captura sobe antes de descer, e o `MoveRunner` segue esse caminho. Resultado: o herói sobe,
   e numa das vezes caiu **dentro** do carro. Vídeo: `C:\Users\t2s-ailton\Videos\2026-12-23 15-44-01.mkv`.
   Esperado: descer de uma borda baixa é um passo/desliza para baixo (sem ganhar altura), pé
   saindo da borda e pousando no chão. Avalie trocar o clipe (há "Climbing Down To Standing",
   "Braced Hang Drop", "Drop To Freehang" já importados) ou cortar a subida do caminho; o pouso
   nunca pode terminar dentro de colisão.
2. **Arma/bastão "flicka" no pulo correndo** (vídeos `...15-29-36.mkv` e `...15-44-01.mkv`). O pulso
   gira bruscamente entre a passada e o pulo. Pedido do dono: não girar o pulso no pulo; a pegada
   da arma (`items/wearing/gun_grip.gd`, `characters/locomotion_feel.gd`) deve ficar estável.
3. **Braços abrindo demais no pulo** (reclamação antiga): suspeita de conflito entre a pegada da
   arma equipada e o clipe de pulo. Não confirmado.
4. **Rifle continua mirado correndo depois de um tiro sem munição.**
5. Descida de muros acima de 1,6 m (pendurar na borda e soltar) ainda não existe.
6. O deslocamento do modelo depois de um movimento (`$Model.position`, "gap") não é replicado
   para clientes da rede (menor).

## Como o sistema de travessia funciona hoje (commit `35456e8`)

- Cada movimento é uma ficha `TraversalMove` em `player/traversal/moves/*.tres` (tipo up/down,
  ação de animação, faixa de altura, instantes `contact_at`, `hands_off_at`, `land_at`,
  `release_at`, ritmo, misturas).
- `player/traversal/move_clip.gd` mede a captura (caminho da bacia, palmas, pés) no espaço do herói.
- `player/traversal/move_runner.gd` faz o motion warping: alinha a mão na quina até o contato,
  estica subida/queda até o pouso e devolve o controle no `release_at` (o nó vai para o chão sob
  os pés; o offset do modelo decai).
- `player/traversal.gd`: `try_mantle()` (pular de frente para a borda) e `try_descend(dir)`
  (andar para fora da borda). Escada continua no código antigo.
- Importador: `tools/mixamo_core.gd`, modo de root motion `"traverse"` guarda o caminho em
  `root_path`. Reimportar: `godot --headless --path . -s tools/importar_mixamo.gd`.
- IK de braço/perna: `characters/locomotion_feel.gd` (`_two_bone` com plano do cotovelo da pose).

## Trabalho NÃO commitado que já está pronto (verificar e commitar antes)

Legendas de botão que seguem o aparelho (teclado e mouse / Xbox / PlayStation, troca no primeiro
toque): `core/input_service.gd` (`prompt`, `prompt_style`, `pad_text`, sinal `prompts_changed`),
`ui/prompt_label.gd` (novo), `UiSkin.prompt`, ícones ✕ ○ □ △ desenhados em
`UiSkin.draw_button_hint`, e as dicas de todos os painéis. Já testado na tela. Rode os 7 testes,
e se passarem faça o commit ("Legendas dos botões seguem o aparelho...").

## Regras do dono (obrigatórias)

- Testar de verdade no PC (rodar o jogo e medir), nas duas câmeras, e olhar as imagens você mesmo
  antes de entregar. Dizer o que mediu antes e depois.
- Rodar os 7 testes headless:
  `Godot --headless --fixed-fps 60 --path . -s tests/<t>.gd` para smoke_test ("SMOKE TEST: OK"),
  world_test ("MUNDO: OK"), character_test ("PERSONAGENS: OK"), inventory_test ("INVENTARIO: OK"),
  item_tools_test ("ITENS: OK"), camera_test ("CÂMERA: OK"), props_test ("PEÇAS: OK").
  Godot: `D:\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe`.
  Não rode outra instância do jogo junto com o world_test (ele estoura o tempo).
- Antes de commitar: `git fetch origin main && git merge --no-edit origin/main`; commit e push
  direto no main, com o trailer `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`.
- Sem `class_name` novo (carregar scripts por preload/load). GDScript tipado; avisos são erros.
- Entrada só pelo InputService; save só pelo SaveService; host autoritativo (NetReplicator).
- Animação por AÇÃO, nunca por nome de clipe. Números de jogo no GameConfig. Dados fora do código.
- Não matar o editor Godot do dono; só os processos que você abriu.
- Janelas de teste escondidas: `--position -3000,-3000` e
  `DisplayServer.window_set_flag(WINDOW_FLAG_NO_FOCUS, true)`. Janela escondida roda a ~20 FPS
  (o esqueleto atualiza a cada ~3 quadros de física; métricas de tranco ficam infladas).
- Não chamar `InputService._try_join(0)` em testes (entra um 2º jogador e a câmera afasta).

## Ferramentas de teste prontas (nesta pasta)

- `trav_bench.gd` — banco do carro: chega, sobe, desce, volta e sobe de novo; conta trancos de
  pose e salva folhas de quadros. Uso:
  `Godot --path . --position -3000,-3000 --resolution 1280x720 -s docs/handoff_movimento/trav_bench.gd -- cam=behind tag=x`
  (também `cam=iso`, `muro=1.9` para muro). Medida atual no carro: behind 62 trancos / pior 97°,
  iso 69 / 115° (antes do sistema novo: 98 / 152° e 96 / 152°).
- `turn_time.gd` — tempo da virada parada (hoje 0,50 s, andando aos 0,35 s).
- `clip_probe.gd`, `clip_pops.gd` — inspecionam capturas (caminho, mãos, pés, trancos).
- `legs_shot.gd` — fotos ampliadas do herói na câmera do jogo.
- `pad_menu.gd`, `prompt_test.gd`, `prompt_game.gd` — controle simulado nos menus e legendas.

## Entrega esperada

Descida do carro sem subir, sem cair dentro do carro, pouso no chão; pulo correndo sem tranco do
pulso; tudo medido com o banco nas duas câmeras (antes/depois), 7 testes passando, commit e push.
Deixar os modelos 3D leves é outra tarefa, separada: não misture.
