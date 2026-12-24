# Passagem de sessão (nuvem → PC local)

Este arquivo é para uma sessão do Claude Code rodando **no PC do Ailton** (Windows, Godot 4.7 aberto, Chrome logado na Mixamo) continuar exatamente de onde a sessão na nuvem parou. Leia inteiro antes de mexer.

## Modelos próprios (aprovados pelo dono em 23/12/2026: modelar tudo)
`tools/escultor/` (ver `LEIAME.md`) gera modelo, textura, fachada de prédio e colisão por código, em
`assets/proprios/`. **Já no jogo:** ruas, veículos, entulho, barreiras, contêineres, muros e colunas,
prédios, caixa d'água, placa, baús e as 7 armas. `python tools/escultor/trocar.py` aponta as peças do
mapa e os itens para os modelos novos (tabela dentro dele; pode rodar de novo).
**Ainda de terceiros:** personagens, inimigos, roupas e cabelos (o catador vestido está pronto e fora do
jogo, só em `tools/bench/piloto.gd`), alambrado, decalques, telhado 2x2, pedras, moitas e árvores. Os
arquivos antigos só podem ser apagados quando `tests/props_test.gd` parar de carregá-los.
Regra do dono: **carro nunca em cima de carro** (contêiner empilhado pode).

## O projeto
- "Corrumpted": ARPG co-op (sofá e online) em Godot 4.7. Continente latino (Sulamerica), clima Fallout: mar e água envenenados, sem árvore viva, paleta sóbria.
- Ele roda pelo editor do Godot no Windows. Commit e push direto no `main`. Antes do push: `git fetch origin main && git merge --no-edit origin/main`.
- Responda **sempre em português**.

## Regras do dono (não quebrar)
- **Régua: nível Fallout 4 / The Division 2** em gráfico, movimento, clima e modelos. Leia [docs/REGUA_DE_QUALIDADE.md](docs/REGUA_DE_QUALIDADE.md) antes de dar algo por pronto.
- Modelos próprios, sem asset de terceiros (`tools/escultor/`). Co-op de sofá é o único modo no menu.
- Nada de `class_name` novo: o cache de classes do editor dele fica velho. Carregue scripts por caminho com `preload("res://...")`.
- Ferramentas genéricas e dirigidas por dados. Nada de remendo item por item, nem de mexer em binário.
- HUD sóbria. Sem botões no god mode. Inimigos não atacam com `/editar`, `/missoes` ou `/construir` abertos.
- Não restaurar historia_vila no chunk_0_0. Servidor hospedado (#47): **não fazer**.
- Não gastar à toa: teste rápido, depois push.

## Testes (headless)
Rode sempre com `< /dev/null` (ou `< NUL` no Windows): um erro de script deixa o Godot headless parado no prompt do depurador.

```
godot --headless --fixed-fps 60 --path . -s tests/pad_test.gd        -> "CONTROLE: OK" (controle do menu ao portão; core/pad_reader.gd ignora a cópia do DS4Windows/Steam)
godot --headless --fixed-fps 60 --path . -s tests/smoke_test.gd      -> "SMOKE TEST: OK"
godot --headless --fixed-fps 60 --path . -s tests/world_test.gd      -> "MUNDO: OK"
godot --headless --fixed-fps 60 --path . -s tests/character_test.gd  -> "PERSONAGENS: OK"
godot --headless --fixed-fps 60 --path . -s tests/inventory_test.gd  -> "INVENTARIO: OK"
godot --headless --fixed-fps 60 --path . -s tests/item_tools_test.gd -> "ITENS: OK"
godot --headless --fixed-fps 60 --path . -s tests/movement_test.gd   -> "MOVIMENTO: OK"
godot --headless --editor --quit --path .   (reimporta; gera os .uid dos scripts novos: faça commit deles)
```

## Sistemas de animação e personagem (onde fica cada coisa)
- Painel **"Animações"** (`addons/anim_editor/`): o lugar de dizer "tal animação em tal situação", sem código.
  - Conjuntos por tipo de corpo: fichas `characters/anims/<id>.tres` (`anim_set_def.gd`): ação → clipes em ordem de preferência, ações que repetem e base herdada (o zumbi herda do humano). O jogo pede `AnimSets.get_set(id)`; `mixamo/X` passa na frente de `ual/X`.
  - Clipes da Mixamo: fichas `assets/animations/clips/<Clipe>.tres` (`anim_clip_def.gd`): arquivo de origem, nome no jogo, `root_motion` (`ground` pulo, `land` aterrissagem, `extract` escalada) e `root_yaw` (virada: giro e caminho da bacia viram movimento do corpo, com o pé plantado).
  - Animação nova: salve o .fbx em `assets/animations/mixamo/`, clique "Importar Mixamo" (cria a ficha do clipe), ajuste a ficha se precisar, importe de novo e dê duplo clique no clipe para ligar na ação.
- `characters/character_animator.gd`: toca as ações e liga os sistemas abaixo: `enable_feel`, `enable_matching`, `play_matched`, `set_hands` e `set_airborne`.
- `characters/motion_matcher.gd`: motion matching.
  - O banco é montado dos clipes de locomoção do mapa, com os pés (posição e velocidade) e a velocidade do corpo.
  - A busca roda a cada 0,1 s, podada por clipe.
  - A cadência acompanha a velocidade real, e o excesso vira passada esticada (`stride`).
  - Usado no herói e nos inimigos a até 22 m de um jogador.
- `characters/locomotion_feel.gd`: `SkeletonModifier3D` que roda depois da animação.
  - Pés grudados no chão (IK) e quadril que desce na borda.
  - Inclinação do tronco pela aceleração e passada esticada.
  - Pernas juntas no ar e mãos na quina (escalada).
- `characters/rig_profile.gd`: renomeia os ossos de qualquer humanoide (Mixamo, Unreal, genérico) para os nomes do jogo e acha a parte do corpo pelos pesos da pele.
- Travessia (`player/traversal.gd`): o `LedgeFinder` lê o formato do obstáculo e a ficha em `player/traversal/moves/` diz a captura. Fino e com piso do outro lado = `passar_por_cima` (mão apoiada, pernas de lado); largo = `subir_*`; beira = `descer_*`. Os bancos em `tools/bench/` medem cada um; `captura` imprime os tempos de um clipe para escrever ficha nova.
- Escada de degraus: `world/stairs.gd` (rampa invisível para o corpo, numa camada só dela) e `characters/locomotion_feel.gd` (cada pé num degrau). Escada nova no mapa = um nó desses com número de degraus, altura, fundo e largura; as das casas saem de `tools/escultor/miolo.gd`, que também enche os prédios por dentro. Bancos: `escada`, `dentro`, `enterrado`.
- `player/player.gd`: movimento, combate e inventário. `player/traversal.gd` cuida de escalada e escada de alçapão.
- Roupa:
  - `items/outfit_shell.gd`: roupa feita da pele do corpo; os limites são medidos pelos ossos.
  - `items/skin_glue.gd`: cola os detalhes na pele.
  - Distância de visão e LOD (`core/graphics.gd`, `world/static_batcher.gd`):
    - Faixas por tamanho (`VIEW_TIERS`): miúdo < 1 m, peça < 3 m, estrutura; alcance por qualidade.
    - A câmera não desenha além da faixa de estrutura (`camera_far`).
    - Lotes do StaticBatcher separados por faixa; os grandes ganham LOD numa thread (`wait_lods` ao sair do mundo).
    - Medido (laptop i5-10210U / UHD, qualidade baixa, 60 s andando): primitivas 64-67 mil -> 34-35 mil; FPS 39 -> 41 (de cima) e 37 -> 38 (atrás do herói). O gargalo agora é CPU (~25 ms de process por quadro), não desenho.
  - `items/item_visuals.gd`: modelo do item (chão) e `dress`, que só distribui as peças para os montadores.
  - `items/wearing/`: um montador por tipo de peça, tentados na ordem de `mounters.gd`:
    - `armor_from_skin`: colete, armadura (com ombreira da pele do ombro), calça, bota.
    - `fitted_headgear`: capuz, capacete de solda, de obra, de choque, máscara de gás (`items/headgear.gd`, medidos na cabeça).
    - `skinned_model`, `weapon`, `implant` (chip na nuca), `wrist_device` (aparelho no antebraço esquerdo), `accessory` (o resto com encaixe).
    - `dress_context.gd`: esqueleto, poses e medidas compartilhadas; `mount_points.gd`: encaixes padrão por tipo.
    - Tipo novo de peça: um script com `handles`/`dress` em `items/wearing/` e uma linha em `ORDER`.
  - Encaixes "amulet" e "ring" agora aparecem como Implante e Pulso (ids mantidos por causa dos saves); looks novos `chip` e `wristdev` (`items/gadgets.gd`).
- Importador Mixamo:
  - `tools/mixamo_core.gd`: mapa de ossos `MAP`, nome sugerido para arquivo novo (`CANONICAL`, só ao criar a ficha), remoção de deslocamento e o tratamento de cada ficha de clipe.
  - `tools/importar_mixamo.gd` (linha de comando) e `tools/importar_mixamo_editor.gd` (EditorScript, Ctrl+Shift+X no editor).
  - Entrada: `assets/animations/mixamo/*.fbx` (no `.gitignore`).
  - Saída: `assets/animations/mixamo_humanoid.res` (homem, Adventurer) e `mixamo_humanoid_f.res` (mulher).

## O que o dono reclamou por último (prioridade)
1. **FPS cai com o tempo.** O jogo entra a ~50 fps e vai caindo até ~5 em um ou dois minutos. Sair do mundo e voltar restaura. Ver o vídeo dele (gravado no PC).
2. **Animação:** quer tudo da Mixamo, sem animação "inventada". Os problemas:
   - Pulo sem impulso, que só levanta o joelho e fica de perna aberta.
   - Drift (deslize) na meia-volta.
   - Flick nas trocas.
   - Escalada ruim.
3. Bueiro flutuando: **já corrigido** (chunk_0_0: as tampas estavam em y=0,24 e o asfalto em 0,12).

## FPS caindo: o que já se sabe
- Medição headless de 60 s andando pelo mundo: os nós ficam constantes (~7370), sem órfãos e com o número de objetos estável. Não é vazamento de nó.
- Numa rodada, o tempo de física subiu de 12 para 136 ms. Noutra ficou estável em 6–7 ms (54 inimigos, nenhum perseguindo). Inconclusivo.
- Como headless não desenha, o suspeito forte está do **lado da renderização**. **No PC, use o Profiler e os Monitors do depurador do Godot** (aba Debugger → Monitors: FPS, Draw Calls, Objects, Video Mem; aba Profiler: Physics/Process por script) e veja qual número sobe junto com a queda.
- Suspeitos a checar:
  - Partículas de chuva e clima (`world/weather.gd`).
  - Luzes e postes acumulando.
  - Materiais duplicados por quadro (`set_surface_override_material`, `duplicate()`).
  - `OutfitShell.make`: roda a cada `dress` e não tem cache. Se `dress` for chamado de novo com frequência, gera malha nova sempre.
  - Inimigos perseguindo (física, navegação e motion matching).
  - `IconStudio` (já parado quando ocioso).
  - Câmera de oclusão (`world/camera_occlusion.gd`) e telhados que somem.
- Antes já se viu: ~1,6M triângulos carregados (DeadTree_3 com 212k ×43, punks com 160k ×116) e 1158 draw calls no Ultra. Vale fazer LOD e reduzir esses modelos.

## Animações da Mixamo para baixar (Chrome logado)
Use o personagem padrão da Mixamo (Y Bot) ou o próprio Adventurer.
- **Opções de download:** FBX Binary, 30 fps, **Without Skin**, Keyframe Reduction: none.
- **In Place DESMARCADO** em tudo que anda: o importador mede a velocidade pelo deslocamento e depois tira o deslocamento.
- **Pasta:** salve tudo em `assets/animations/mixamo/` e rode o importador (Ctrl+Shift+X com `tools/importar_mixamo_editor.gd` aberto).
- **Mapeamento:** cada arquivo tem a sua ficha em `assets/animations/clips/` (criada na primeira importação); ligue o clipe na ação pelo painel "Animações".

Lista (nomes como aparecem na busca da Mixamo):
- **Parado:** Idle, Breathing Idle, Happy Idle
- **Andar:** Walking, Start Walking, Walking (stop) / Walk To Stop, Walking Backwards, Left Strafe Walking, Right Strafe Walking, Walking Turn 180
- **Trote e corrida:** Jogging, Running, Fast Run, Run To Stop, Running Turn 180, Left Turn 90, Right Turn 90, Running Backward, Left Strafe, Right Strafe, Jog Forward Diagonal (esquerda/direita)
- **Pulo:** Jump (parado), Running Jump, Jumping Up, Falling Idle, Falling To Landing, Hard Landing, Jumping Down
- **Escalada:** Braced Hang, Braced Hang To Crouch, Climbing Up Wall, Freehang Climb, Climbing Ladder, Hanging Idle, Jump To Hang
- **Corpo a corpo (bastão):** Standing Melee Attack Horizontal, Standing Melee Attack Downward, Standing Melee Attack Backhand, Standing Melee Combo Attack Ver. 1/2, Great Sword Slash (opcional)
- **Arma de fogo:** Pistol Idle, Pistol Walk, Pistol Run, Pistol Strafe (esquerda/direita), Shooting
- **Outros:** Picking Up, Hit Reaction, Standing React Large From Front, Dying, Standing Dodge / Stand To Roll, Crouch Idle, Crouched Walking

Depois de importar:
- Ligue no `anim_sets.gd` as ações novas: `jump_run`, `land_hard`, `hang`, `climb_hang`, `stop`, `turn180`, `start_walk` e assim por diante.
- Ponha os clipes de arranque, parada e virada no banco do motion matching (`FORWARD_ACTIONS` em `characters/motion_matcher.gd`). Eles têm velocidade variável: hoje o banco assume velocidade constante por clipe (`ground_speed`). Será preciso guardar a velocidade por quadro.
- Pulo: troque a animação feita por código (`AIR_TUCK` em `locomotion_feel.gd`) pelos clipes de pulo, pondo o impulso no começo da animação.
- Escalada: use Jump To Hang → Braced Hang → Braced Hang To Crouch, com as mãos presas na quina (`set_hands`, já pronto).

## Estado do git
- Tudo da nuvem está no `main`. Último trabalho: perfil de esqueleto, motion matching nos inimigos, `traversal.gd`, roupa pelos ossos e este arquivo.
