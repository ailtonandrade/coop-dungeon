@tool
extends Resource
## Ficha de um movimento de travessia (subir numa borda, descer de cima): qual captura toca, em
## que altura vale e os instantes em que mão e pé encostam. Um arquivo por movimento em
## player/traversal/moves/; movimento novo é ficha nova, sem mexer em código.
## O jogo dobra o caminho da captura (motion warping) para a mão chegar na quina real no instante
## `contact_at` e o pé no topo (ou no chão) real em `land_at`. Os tempos são em segundos do clipe
## (o clipe_probe/inspector mostram onde a mão e o pé encostam); a ordem é
## start_at <= contact_at <= land_at <= release_at <= duração do clipe.
## Carregada pelo caminho (sem class_name).

const KINDS := ["up", "over", "down", "hang"]

## Nome do movimento (registro e testes).
@export var id := ""
## up: sobe numa borda à frente. over: apoia a mão no topo de um obstáculo fino e passa o corpo
## por cima, até o piso do outro lado. down: desce de uma borda à frente para o piso de baixo. hang:
## vira de costas para o vazio, se pendura na borda e solta (o resto é queda).
@export_enum("up", "over", "down", "hang") var kind := "up"
## Ação no conjunto de animações (humanoid.tres) com a captura, com root_motion "traverse".
@export var action := ""

@export_group("Quando vale")
## Altura da borda acima dos pés (up, over) ou profundidade da descida (down, hang), em m.
@export var min_height := 0.9
@export var max_height := 1.5
## Acima desta velocidade (m/s) não vale (descendo correndo, o herói pula da borda).
@export var max_speed := 99.0
## Prioridade quando mais de uma ficha cabe na altura (maior ganha).
@export var priority := 0

@export_group("Tempo do clipe (s)")
## Começa a tocar daqui (pula a parte parada do começo da captura).
@export var start_at := 0.0
## up, over, hang: as mãos encostam na quina. down: os pés saem da borda.
@export var contact_at := 0.0
## up, over, hang: as mãos soltam a quina. down: não usado.
@export var hands_off_at := 0.0
## Os pés pisam no topo (up), no piso do outro lado (over) ou no chão de baixo (down). hang: igual ao release_at.
@export var land_at := 0.0
## Devolve o controle: daqui o herói já anda, e a captura se mistura com a locomoção.
@export var release_at := 0.0
## Velocidade da captura (1 = como foi gravada).
@export var rate := 1.0

@export_group("Mistura")
## Da pose atual para a captura (s, tempo de jogo).
@export var blend_in := 0.15
## Da captura para a locomoção, depois do release_at (s).
@export var blend_out := 0.25
## Antes do contato, tempo mínimo (s, de jogo) para o corpo se alinhar com a borda.
@export var align_time := 0.15

@export_group("Antes (obstáculo alto)")
## over: captura de subida (ficha "up") que puxa o corpo até a mão ficar na altura de apoio; daí entra
## a desta ficha, já com a mão na quina. Vazio = vai direto (obstáculo baixo).
@export var pull: Resource
## Trecho (s) da captura da subida: do puxão até o corpo chegar em cima dos braços.
@export var pull_from := 0.0
@export var pull_to := 0.0
@export var pull_rate := 1.5

@export_multiline var notes := ""


## O movimento vale para esta altura (m) e velocidade (m/s)?
func fits(height: float, speed: float) -> bool:
	return height >= min_height and height <= max_height and speed <= max_speed
