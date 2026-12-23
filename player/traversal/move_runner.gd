extends RefCounted
## Toca um movimento de travessia (ficha traversal_move.gd) dobrando o caminho da captura até a
## borda real (motion warping):
## - até `contact_at`, o corpo se alinha com a borda (mão na quina ao subir, pé na beira ao descer);
## - de `contact_at` a `land_at`, a subida/descida da captura é esticada ou encolhida para o pé
##   chegar exatamente no topo (ou no chão) real em `land_at`;
## - em `release_at` o controle volta: os pés do herói passam a ser os pés da pose (a folga da
##   pose agachada vira um deslocamento do modelo que some enquanto ele levanta), e a captura se
##   mistura com a locomoção. Dá para subir de novo, andar ou descer no mesmo instante.
## Mãos presas na quina e pés pisando no topo por IK nos instantes da ficha.
## Carregada pelo caminho (sem class_name).

const MoveClip := preload("res://player/traversal/move_clip.gd")
const TraversalMove := preload("res://player/traversal/traversal_move.gd")
const ClimbProfile := preload("res://player/climb/climb_profile.gd")
const LedgeFinder := preload("res://player/climb/ledge_finder.gd")

## Tempo (s de jogo) para a mão chegar na quina e para soltar dela.
const HAND_EASE := 0.2
## No contato, o corpo sobe no máximo isto (m) para as mãos da captura chegarem na quina.
const MAX_LIFT := 0.3

var move: TraversalMove
var _clip: MoveClip
var p: Player
var _profile: ClimbProfile
var _origin := Vector3.ZERO
var _basis := Basis.IDENTITY
## Tempo do clipe (s) e tempo de jogo desde o começo (s).
var _time := 0.0
var _played := 0.0
var _start_path := Vector3.ZERO
## Correção (espaço do herói) no contato e na chegada.
var _at_contact := Vector3.ZERO
var _at_land := Vector3.ZERO
var _hands := {}
var _surface_y := 0.0
var _lip := Vector3.ZERO
var done := false
## No fim, quanto o corpo andou ao passar os pés para baixo da pose (no mundo): o modelo volta
## essa distância para nada pular na tela, e a folga some enquanto a pose se mistura com a
## locomoção (Traversal.settle).
var gap := Vector3.ZERO


## Começa `move` (ficha) com o clipe medido `clip`. `facing`: para onde o herói olha (perpendicular
## à borda). `targets`: up -> {lip, hands, stand}; down -> {edge, ground}.
func start(player: Player, move_def: TraversalMove, clip: MoveClip, facing: Vector3, targets: Dictionary, profile: ClimbProfile) -> void:
	p = player
	move = move_def
	_clip = clip
	_profile = profile
	_origin = p.global_position
	_basis = Basis(Vector3.UP.cross(facing).normalized(), Vector3.UP, facing)
	_time = move.start_at
	_start_path = _clip.at(_clip.path, move.start_at)
	var ankle := profile.ankle_lift
	var contact := move.contact_at
	var land := move.land_at
	if move.kind == "up":
		_lip = targets.lip
		_hands = targets.hands
		var lip := _local(targets.lip)
		var stand := _local(targets.stand)
		_surface_y = (targets.stand as Vector3).y
		# Contato: o meio das palmas da captura em cima da quina real. Na altura, o corpo desce
		# (pulo no ar, borda mais baixa que a da captura) no máximo até o chão embaixo dele, e
		# sobe no máximo MAX_LIFT; o que faltar, o braço (IK) cobre.
		var hands := _clip.hands(contact) - _start_path
		var space := p.get_world_3d().direct_space_state
		var exclude: Array[RID] = [p.get_rid()]
		var below := LedgeFinder.surface_below(space, _origin, _origin.y + 0.1, _origin.y - 3.0, GameConfig.LAYER_SOLID, exclude)
		var lowest := (below.y - _origin.y) if below != Vector3.INF else 0.0
		_at_contact = Vector3(lip.x - hands.x, clampf(lip.y - hands.y, minf(lowest, 0.0), MAX_LIFT), lip.z - hands.z)
		# Chegada: o pé mais baixo da captura pisa no topo real; à frente, pelo menos um palmo
		# depois da quina (nunca pisa na beirada).
		var feet := _feet_mid(land)
		var low := _clip.low_foot(land)
		var dy := stand.y + ankle - (_path(land).y + low.y)
		var ahead := maxf(0.0, lip.z + _profile.foot_inset - (_path(land).z + _at_contact.z + feet.z))
		_at_land = Vector3(_at_contact.x, dy, _at_contact.z + ahead)
	else:
		var edge := _local(targets.edge)
		var ground := _local(targets.ground)
		_surface_y = (targets.ground as Vector3).y
		# Saída: os pés da captura deixam o chão exatamente na beira real.
		var feet := _feet_mid(contact)
		_at_contact = Vector3(0.0, 0.0, edge.z - (_path(contact).z + feet.z))
		var low := _clip.low_foot(land)
		var dy := ground.y + ankle - (_path(land).y + low.y)
		_at_land = Vector3(0.0, dy, _at_contact.z)
	p.basis = Basis.looking_at(facing)
	p._facing = facing
	p.velocity = Vector3.ZERO
	p._move = Vector3.ZERO
	p._animator.set_scripted(true)
	p._animator.play_from(move.action, move.start_at, move.rate, move.blend_in)


## Um quadro do movimento. Devolve true no quadro em que o controle volta ao herói.
func update(delta: float) -> bool:
	_played += delta
	_time = minf(_time + delta * move.rate, _clip.length)
	p.global_position = _origin + _basis * (_path(_time) + _correction(_time))
	_ik()
	if _time >= move.release_at or _time >= _clip.length:
		_release()
		return true
	return false


## Correção do caminho da captura no instante `time`: alinha até o contato, estica a subida (ou
## a descida) do contato à chegada, e depois fica.
func _correction(time: float) -> Vector3:
	var contact := move.contact_at
	var land := move.land_at
	var fix: Vector3
	if time >= land:
		fix = _at_land
	elif time <= contact:
		fix = _at_contact * smoothstep(0.0, 1.0, (time - move.start_at) / maxf(contact - move.start_at, 0.001))
	else:
		# Entre contato e chegada: anda junto com a subida/descida da própria captura.
		var from := _path(contact).y
		var to := _path(land).y
		var w := clampf((_path(time).y - from) / (to - from), 0.0, 1.0) if absf(to - from) > 0.05 else (time - contact) / (land - contact)
		fix = _at_contact.lerp(_at_land, smoothstep(0.0, 1.0, w))
	# Contato logo no começo (já pendurado na captura): o alinhamento com a borda acontece no
	# tempo de jogo (align_time), para o corpo não teleportar até ela.
	if contact - move.start_at < move.align_time * move.rate:
		var a := smoothstep(0.0, 1.0, _played / maxf(move.align_time, 0.001))
		fix -= _at_contact * (1.0 - a)
	return fix


## Mãos na quina (subindo) e pés no piso (perto da chegada), pelos instantes da ficha.
func _ik() -> void:
	if move.kind == "up":
		# A mão vai para a quina junto com a mistura da pose (ou chegando no contato) e solta
		# devagar: braço sem estalo.
		var grip := smoothstep(0.0, 1.0, _played / maxf(move.blend_in, HAND_EASE))
		if move.contact_at - move.start_at > 0.05:
			grip = smoothstep(move.contact_at - HAND_EASE * move.rate, move.contact_at, _time)
		grip *= 1.0 - smoothstep(move.hands_off_at - HAND_EASE * move.rate, move.hands_off_at, _time)
		var targets := {}
		for side: String in _hands:
			targets[side] = (_hands[side] as Vector3) - _basis.z * _profile.wrist_back + Vector3.UP * _profile.wrist_lift
		p._animator.set_hands(targets, grip)
	var plant := smoothstep(move.land_at - 0.15, move.land_at, _time)
	if plant < 0.01:
		p._animator.set_feet({}, 0.0)
		return
	var space := p.get_world_3d().direct_space_state
	var exclude: Array[RID] = [p.get_rid()]
	var feet := {}
	var position := _origin + _basis * (_path(_time) + _correction(_time))
	for side: String in ["L", "R"]:
		var foot := position + _basis * _clip.at(_clip.foot_l if side == "L" else _clip.foot_r, _time)
		var hit := LedgeFinder.surface_below(space, foot, _surface_y + 0.35, _surface_y - 0.35, GameConfig.LAYER_SOLID, exclude)
		if hit != Vector3.INF:
			feet[side] = hit + Vector3.UP * _profile.ankle_lift
	p._animator.set_feet(feet, plant)


## Controle de volta: os pés do herói vão para baixo da pose (no piso); `gap` guarda quanto o
## corpo andou nisso.
func _release() -> void:
	done = true
	var position := p.global_position
	var mid := position + _basis * _feet_mid(_time)
	var space := p.get_world_3d().direct_space_state
	var exclude: Array[RID] = [p.get_rid()]
	var floor_hit := LedgeFinder.surface_below(space, mid, _surface_y + 0.4, _surface_y - 0.4, GameConfig.LAYER_SOLID, exclude)
	if floor_hit == Vector3.INF:
		floor_hit = Vector3(position.x, _surface_y, position.z)
	p.global_position = floor_hit + Vector3.UP * 0.02
	gap = position - p.global_position
	p.reset_physics_interpolation()
	p._animator.set_hands({}, 0.0)
	p._animator.set_feet({}, 0.0)
	p._animator.set_scripted(false)


## Caminho da captura desde o começo do movimento, no espaço do herói.
func _path(time: float) -> Vector3:
	return _clip.at(_clip.path, time) - _start_path


## Meio dos pés na pose parada (espaço do herói).
func _feet_mid(time: float) -> Vector3:
	return (_clip.at(_clip.foot_l, time) + _clip.at(_clip.foot_r, time)) * 0.5


func _local(world: Vector3) -> Vector3:
	return _basis.inverse() * (world - _origin)
