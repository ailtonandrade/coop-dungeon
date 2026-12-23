@tool
extends Resource
## Ficha de um clipe de animação importado (um arquivo por clipe em assets/animations/clips/,
## com o nome do clipe no jogo). Diz de qual arquivo baixado (Mixamo, em
## assets/animations/mixamo/) ele vem e como o importador trata o movimento do corpo.
## Arquivo novo sem ficha: o importador cria a ficha (com o nome padrão da Mixamo traduzido);
## depois é só ajustar aqui e reimportar. Quem repete é decidido no conjunto (AnimSetDef.loop).
## Carregada pelo caminho (sem class_name).

const ROOT_MOTION_MODES := ["none", "ground", "land", "extract", "traverse"]

## Arquivo de origem dentro de assets/animations/mixamo/ (ex.: "Jogging.fbx").
@export var source := ""
## Nome do clipe no jogo (ex.: "Jog_Fwd_Loop"). É o que as fichas de conjunto (AnimSetDef) usam
## nas ações, com o prefixo da biblioteca ("mixamo/Jog_Fwd_Loop").
@export var clip := ""
## Movimento vertical da bacia que vira movimento do corpo:
## - none: nada muda.
## - ground: pulo. A bacia não passa da altura de pé (quem sobe é a física) e o clipe marca o
##   instante em que o pé sai do chão (o jogo dá o impulso ali, depois do agachamento).
## - land: aterrissagem. Corta o começo (ainda no ar) e começa no contato com o chão.
## - extract: escalada antiga. A subida da bacia vira uma curva que a cápsula segue.
## - traverse: movimento de travessia (subir, descer, saltar de cima). O caminho inteiro da bacia
##   (lado, cima, frente) vira `root_path` e o clipe fica no lugar; o jogo dobra esse caminho até
##   os pontos de contato da borda (motion warping, player/traversal/).
@export_enum("none", "ground", "land", "extract", "traverse") var root_motion := "none"
## Travessia gravada começando em pé em cima de alguma coisa (a plataforma do estúdio): a altura
## dela sai do clipe, para o pé começar no piso. Sem isto, o corpo aparece essa altura acima do
## chão e as pernas esticam.
@export var on_platform := false
## Virada: o giro da bacia vira giro do corpo (os pés ficam plantados durante a virada).
@export var root_yaw := false
## Corta este tanto (s) do começo da captura (ex.: o cambaleio longo antes de uma queda).
@export_range(0.0, 5.0, 0.05) var skip_start := 0.0
## Também gera uma cópia espelhada (esquerda <-> direita) com este nome no jogo (ex.: a virada
## para a esquerda "Turn180_L" gera "Turn180_R"). Vazio = sem cópia.
@export var mirror := ""
## Anotação livre (de onde veio, o que ajustar).
@export_multiline var notes := ""
