extends Resource
## Ficha de escalada: os números da ferramenta de escalada (LedgeFinder + ClimbMove), num lugar
## só e editável no inspetor. Um corpo diferente (criança, robô) ganha a ficha dele.
## Carregada por caminho (sem class_name): res://player/climb/default.tres.

@export_group("Quando escala")
## Borda mais alta que isto acima dos pés (m) não é alcançável.
@export var reach := 1.6
## Borda mais baixa que isto acima do chão (m): o pulo passa por cima, não escala (cone, caixote).
@export var min_height := 0.9
## Topo mínimo depois da quina (m) para ter onde pisar (poste, grade fina e ponta de cone não contam).
@export var min_depth := 0.3
## Do outro lado da quina, o piso pode estar até isto abaixo dela (m): borda fina (lateral da
## caçamba, mureta) passa por cima e desce no piso de dentro.
@export var step_down := 0.6
## Superfície conta como topo se a normal dela apontar pelo menos isto para cima (1 = plano).
@export var top_min_normal_y := 0.6
## Face conta como parede se a normal dela for no máximo isto para cima.
@export var wall_max_normal_y := 0.5

@export_group("Procura da borda")
## Alturas (m, acima dos pés) dos raios que procuram a face à frente, de baixo para cima.
@export var probe_heights: PackedFloat32Array = PackedFloat32Array([0.45, 0.8, 1.15, 1.45])
## Até onde (m) à frente do corpo os raios procuram a face.
@export var probe_distance := 0.9
## Varredura da quina: de lip_outside (m) antes da face até lip_inside (m) depois dela, um raio de
## cima a cada lip_step (m). A quina é o primeiro ponto com superfície de topo.
@export var lip_step := 0.02
@export var lip_outside := 0.15
@export var lip_inside := 0.8
## Degrau mínimo (m) entre dois topos seguidos na varredura para o de cima virar outra candidata.
@export var min_step := 0.12
## A checagem de espaço em cima põe o corpo este tanto acima do piso (m): topo inclinado (capô)
## não conta como sem espaço.
@export var room_lift := 0.15

@export_group("Mãos e corpo")
## Distância de cada mão ao meio, ao longo da quina (m).
@export var hand_spread := 0.22
## Pulso fica este tanto aquém da quina (m, para o lado do corpo): a palma cobre a quina.
@export var wrist_back := 0.05
## Pulso fica este tanto acima do topo (m): a palma apoiada em cima.
@export var wrist_lift := 0.04
## Folga entre o corpo (cápsula) e a face durante a subida (m).
@export var body_gap := 0.04
## Altura (m acima dos pés) do raio que mede a face para manter o corpo encostado.
@export var glue_height := 1.1
## Depois da quina, o corpo pisa este tanto para dentro do topo (m, além do raio da cápsula).
@export var stand_inset := 0.1

@export_group("Pés no topo")
## Na reta final da subida (fração do tempo), os pés pisam no topo: de feet_from até feet_full o
## peso do IK dos pés sobe de 0 a 1 (agachado em cima, os pés já apoiados, não soltos no ar).
@export var feet_from := 0.5
@export var feet_full := 0.7
## Onde cada pé pisa: este tanto depois da quina (m) e este tanto para cada lado do meio (m).
@export var foot_inset := 0.18
@export var foot_spread := 0.12
## Altura do tornozelo acima da sola (m).
@export var ankle_lift := 0.08
