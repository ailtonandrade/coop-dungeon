extends RefCounted
## Travessia do herói: escalar bordas (agarra a quina, puxa no ritmo do clipe, passa por cima)
## e escada de alçapão/esgoto. Separado do player.gd para cada movimento novo (deslizar, pular
## muro, balançar) entrar aqui sem mexer no resto.

var p: Player

## Travessia por fichas: cada movimento (subir numa borda, descer de cima) é uma ficha em
## player/traversal/moves/ com a captura e os instantes de contato. LedgeFinder acha a borda à
## frente; aqui só se escolhe a ficha que cabe na altura e o MoveRunner toca, dobrando a captura
## até a quina e o piso reais. Movimento novo = ficha nova + captura, sem código.
const LedgeFinder := preload("res://player/climb/ledge_finder.gd")
const TerrainShape := preload("res://world/terrain.gd")
const ClimbProfile := preload("res://player/climb/climb_profile.gd")
const MoveClip := preload("res://player/traversal/move_clip.gd")
const MoveRunner := preload("res://player/traversal/move_runner.gd")
const TraversalMove := preload("res://player/traversal/traversal_move.gd")
const MOVES_DIR := "res://player/traversal/moves/"
## Descida: a beira é procurada até EDGE_NEAR (m) à frente, ou o que o herói anda em EDGE_TIME (s).
const EDGE_NEAR := 0.15
const EDGE_TIME := 0.08
const EDGE_STEP := 0.04
## Onde pousar (m depois da beira), do melhor para o que couber: longe o bastante para o corpo não
## raspar na lateral, perto o bastante para um vão estreito.
const LANDING_OUT := [0.6, 0.75, 0.9, 0.5, 0.4]
const MAX_DESCENT := 4.0
## Pendurar: a face é procurada este tanto (m) abaixo da beira.
const FACE_BELOW := 0.3
## Folga (m) embaixo do corpo ao conferir o caminho (piso torto não conta como obstáculo).
const BODY_CLEARANCE := 0.12
var _profile := preload("res://player/climb/default.tres") as ClimbProfile
## Fichas de movimento (carregadas uma vez).
static var _moves: Array[TraversalMove] = []

var _runner: MoveRunner
## Folga do modelo depois de um movimento (some em `_settle_time`).
var _gap := Vector3.ZERO
var _settle := 0.0
var _settle_time := 0.25
## Soltou a borda em que estava pendurado: até pousar, não agarra de novo nem vira no ar.
var letting_go := false


func _init(player: Player) -> void:
	p = player
	if _moves.is_empty():
		for file in ResourceLoader.list_directory(MOVES_DIR):
			if file.ends_with(".tres"):
				_moves.append(load(MOVES_DIR + file))
		_moves.sort_custom(func(a: TraversalMove, b: TraversalMove) -> bool: return a.priority > b.priority)


## De quanto em quanto tempo (s) confere se o herói está enterrado, e até onde (m) procura saída.
const BURIED_CHECK := 0.5
const BURIED_REACH := 14.0
var _buried_timer := 0.0
var _buried_count := 0


## Rede de segurança: com o meio do corpo dentro de algo maciço por duas checagens seguidas (save antigo
## dentro de prédio, peça que nasceu em cima dele), vai para o lugar livre mais perto.
func unbury(delta: float) -> void:
	_buried_timer -= delta
	if _buried_timer > 0.0:
		return
	_buried_timer = BURIED_CHECK
	_buried_count = _buried_count + 1 if _under_ground() or _inside_solid() else 0
	if _buried_count < 2:
		return
	_buried_count = 0
	var spot := _free_spot()
	if spot != Vector3.INF:
		p.teleport_to(spot)


## Embaixo do relevo do mapa de fora (algo grande empurrou o corpo para baixo)?
func _under_ground() -> bool:
	var streamer := WorldStreamer.of(p)
	var at := p.global_position
	return streamer != null and streamer.world_map.interior_at(at).is_empty() and at.y < TerrainShape.height(at.x, at.z) - 0.8


func _inside_solid() -> bool:
	var space := p.get_world_3d().direct_space_state
	var query := PhysicsPointQueryParameters3D.new()
	query.collision_mask = GameConfig.LAYER_SOLID
	query.exclude = [p.get_rid()]
	for height: float in [0.7, 1.3]:
		query.position = p.global_position + Vector3.UP * height
		if space.intersect_point(query, 1).is_empty():
			return false
	return true


func _free_spot() -> Vector3:
	var space := p.get_world_3d().direct_space_state
	var feet := p.global_position
	if _under_ground():
		feet.y = TerrainShape.height(feet.x, feet.z)
	var reach := 0.5
	while reach <= BURIED_REACH:
		for i in 16:
			var at := feet + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0) * reach
			var ground := LedgeFinder.surface_below(space, at, feet.y + 3.0, feet.y - 15.0, GameConfig.LAYER_SOLID, [p.get_rid()])
			if ground != Vector3.INF and LedgeFinder.room(space, ground, GameConfig.PLAYER_RADIUS, GameConfig.PLAYER_HEIGHT, _profile.room_lift, GameConfig.LAYER_SOLID, [p.get_rid()]):
				return ground + Vector3.UP * 0.05
		reach += 0.5
	return Vector3.INF


## Movimento em andamento (para testes e para a rede saber o que toca).
func current_move() -> TraversalMove:
	return _runner.move if _runner and not _runner.done else null


## Subir: pergunta ao LedgeFinder se há borda escalável à frente e escolhe a ficha "up" que cabe
## na altura dela. Vale no chão (apertou pular perto da borda) e no ar (pulo contra a borda).
func try_mantle() -> bool:
	if letting_go:
		return false
	var space := p.get_world_3d().direct_space_state
	var ledge := LedgeFinder.find(space, p.global_position, p._facing, _profile, GameConfig.PLAYER_RADIUS,
			GameConfig.PLAYER_HEIGHT, GameConfig.LAYER_SOLID, [p.get_rid()])
	if ledge.is_empty():
		return false
	var height := (ledge.lip as Vector3).y - p.global_position.y
	var speed := Combat.flat(p.velocity).length()
	# Fino e com piso do outro lado: passa por cima. Senão, sobe nele.
	var move := _pick("over", height, speed) if ledge.over != Vector3.INF else null
	if move == null and ledge.stand != Vector3.INF:
		move = _pick("up", height, speed)
	if move == null:
		return false
	# De frente para a face (perpendicular a ela), não para onde o controle apontava.
	var normal: Vector3 = ledge.normal
	var facing := Vector3(-normal.x, 0.0, -normal.z).normalized() if Vector2(normal.x, normal.z).length() > 0.3 else p._facing
	return _begin(move, facing, {"lip": ledge.lip, "hands": ledge.hands, "stand": ledge.over if move.kind == "over" else ledge.stand})


## Descer: andando para fora de uma borda (o piso à frente some), escolhe a ficha "down" que
## cabe na altura da descida. Só desce se o corpo inteiro passa pela saída e cabe onde pousa:
## de frente para uma parede (o teto do carro, visto do capô) não é beira. Correndo acima do
## limite da ficha, não desce: o herói pula da borda.
func try_descend(dir: Vector3) -> bool:
	if dir.length_squared() < 0.25 or p._facing.dot(dir.normalized()) < 0.7:
		return false
	var space := p.get_world_3d().direct_space_state
	var forward := dir.normalized()
	var feet := p.global_position
	var speed := Combat.flat(p.velocity).length()
	# Quanto antes da beira o movimento começa: o passo que ele daria nesse instante.
	var reach := maxf(EDGE_NEAR, speed * EDGE_TIME)
	# Piso ainda no mesmo nível logo à frente: não é beira (um raio só, quase todo quadro).
	if _floor_at(space, feet + forward * reach, feet.y) != Vector3.INF:
		return false
	# Escada: desce pisando nos degraus.
	var steps := PhysicsRayQueryParameters3D.create(feet + forward * reach + Vector3.UP * 0.3, feet + forward * reach + Vector3.DOWN * 1.5, GameConfig.LAYER_STAIRS)
	if not space.intersect_ray(steps).is_empty():
		return false
	# A beira: o último ponto antes de o piso sumir (descer mais que um degrau).
	var edge := feet
	var at := EDGE_STEP
	while at < reach and _floor_at(space, feet + forward * at, feet.y) != Vector3.INF:
		edge = feet + forward * at
		at += EDGE_STEP
	for out: float in LANDING_OUT:
		var ground := _landing(space, feet, Vector3(edge.x, feet.y, edge.z) + forward * out)
		if ground == Vector3.INF:
			continue
		var lip := Vector3(edge.x, feet.y, edge.z)
		var move := _pick("down", feet.y - ground.y, speed)
		if move:
			return _begin(move, forward, {"edge": lip, "ground": ground})
		move = _pick("hang", feet.y - ground.y, speed)
		return move != null and _hang(space, move, lip, forward)
	return false


## Fundo demais para um passo: vira de costas, se pendura na quina `lip` e solta. Precisa de uma
## face em pé embaixo da beira (marquise fina e grade não têm onde apoiar).
func _hang(space: PhysicsDirectSpaceState3D, move: TraversalMove, lip: Vector3, forward: Vector3) -> bool:
	var outside := lip + forward * 0.6 + Vector3.DOWN * FACE_BELOW
	var query := PhysicsRayQueryParameters3D.create(outside, outside - forward * 1.0, GameConfig.LAYER_SOLID, [p.get_rid()])
	var face := space.intersect_ray(query)
	if face.is_empty() or absf((face.normal as Vector3).y) > _profile.wall_max_normal_y:
		return false
	var out := Combat.flat(face.normal).normalized()
	if out.dot(forward) < 0.6:
		return false
	var edge := Vector3((face.position as Vector3).x, lip.y, (face.position as Vector3).z)
	var left := Vector3.UP.cross(-out) * _profile.hand_spread
	return _begin(move, out, {"edge": edge, "hands": {"L": edge + left, "R": edge - left}})


## Piso na altura dos pés (até um degrau de diferença) em `at`, ou Vector3.INF.
func _floor_at(space: PhysicsDirectSpaceState3D, at: Vector3, feet_y: float) -> Vector3:
	return LedgeFinder.surface_below(space, at, feet_y + 0.3, feet_y - Player.STEP_HEIGHT, GameConfig.LAYER_SOLID | GameConfig.LAYER_STAIRS, [p.get_rid()])


## Chão embaixo de `over` (na altura dos pés) se o corpo inteiro chega até lá: sai na horizontal
## e desce reto sem encostar em nada. Vector3.INF se algo está no caminho.
func _landing(space: PhysicsDirectSpaceState3D, feet: Vector3, over: Vector3) -> Vector3:
	var ground := LedgeFinder.surface_below(space, over, feet.y, feet.y - MAX_DESCENT, GameConfig.LAYER_SOLID, [p.get_rid()])
	if ground == Vector3.INF:
		return ground
	var body := CapsuleShape3D.new()
	body.radius = GameConfig.PLAYER_RADIUS * 0.95
	body.height = GameConfig.PLAYER_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = GameConfig.LAYER_SOLID
	query.exclude = [p.get_rid()]
	var lift := Vector3.UP * (body.height * 0.5 + BODY_CLEARANCE)
	for leg: Array in [[feet, over], [over, ground]]:
		query.transform = Transform3D(Basis.IDENTITY, (leg[0] as Vector3) + lift)
		query.motion = (leg[1] as Vector3) - (leg[0] as Vector3)
		if space.cast_motion(query)[0] < 1.0:
			return Vector3.INF
	return ground


## Primeira ficha do tipo `kind` que vale para a altura e a velocidade, com a captura no corpo.
func _pick(kind: String, height: float, speed: float) -> TraversalMove:
	for move in _moves:
		if move.kind == kind and move.fits(height, speed) and p._animator.has(move.action) and _clip_of(move).valid():
			return move
	return null


## Medidas da captura da ficha neste corpo.
func _clip_of(move: TraversalMove) -> MoveClip:
	var skeleton := p._animator.skeleton()
	# Espaço do herói: x = lado, y = cima, z = para onde o corpo olha; origem nos pés.
	var node := p.global_transform.orthonormalized()
	var forward := -node.basis.z
	forward = Vector3(forward.x, 0.0, forward.z).normalized()
	var hero := Transform3D(Basis(Vector3.UP.cross(forward).normalized(), Vector3.UP, forward), node.origin)
	# O modelo pode estar com a folga de um movimento anterior: mede como se estivesse no lugar.
	var model := p.get_node("Model") as Node3D
	var body := skeleton.global_transform
	body.origin -= node.basis * model.position
	return MoveClip.of(p._animator.animation(move.action), skeleton, hero.affine_inverse() * body)


## Segunda metade do movimento em andamento: [ficha, para onde olha, alvos] (vazio = não tem).
var _next: Array = []


func _begin(move: TraversalMove, facing: Vector3, targets: Dictionary) -> bool:
	_next = []
	if move.pull:
		# Dois tempos: puxa o corpo até em cima dos braços e, sem soltar a quina, passa por cima.
		var pull := move.pull.duplicate() as TraversalMove
		pull.start_at = move.pull_from
		pull.rate = move.pull_rate
		_next = [move, facing, targets]
		var above := targets.duplicate()
		above.stand = (targets.lip as Vector3) + facing * 0.35
		_run(pull, facing, above)
		_runner.stop_at = move.pull_to
		return true
	return _run(move, facing, targets)


func _run(move: TraversalMove, facing: Vector3, targets: Dictionary) -> bool:
	var clip := _clip_of(move)
	_end_settle()
	_runner = MoveRunner.new()
	p.state = Player.State.CLIMBING
	p._state_timer = 0.0
	p._turning = false
	_runner.start(p, move, clip, facing, targets, _profile)
	return true


## Um quadro do movimento (estado CLIMBING).
func update_climb(delta: float) -> void:
	p._state_timer += delta
	if _runner == null or _runner.update(delta):
		if _runner and not _next.is_empty():
			var second := _next
			_next = []
			_run(second[0], second[1], second[2])
			return
		p.state = Player.State.NORMAL
		p.velocity = Vector3.ZERO
		if _runner and _runner.move.kind == "hang":
			letting_go = true
			p._air_time = Player.FALL_POSE_DELAY
			p._animator.play("fall", 0.0, false, _runner.move.blend_out)
		elif _runner:
			_settle_time = maxf(_runner.move.blend_out, 0.01)
			_gap = _runner.gap
			_settle = _settle_time
			_apply_gap()
			# Parado, levanta para a pose de pé (e a locomoção espera a mistura acabar); com o
			# direcional apertado, a locomoção assume já no próximo quadro.
			if p._input_dir().length_squared() < 0.01:
				p._animator.play("idle", 0.0, true, _runner.move.blend_out)
				p._anim_lock = maxf(p._anim_lock, _runner.move.blend_out)


## Todo quadro: a folga do modelo (pés da pose x pés do herói no fim de um movimento) some aos poucos.
func settle(delta: float) -> void:
	if letting_go and p.is_on_floor():
		letting_go = false
	if _settle <= 0.0:
		return
	_settle = maxf(_settle - delta, 0.0)
	_apply_gap()


func _apply_gap() -> void:
	var model := p.get_node("Model") as Node3D
	var share := smoothstep(0.0, 1.0, _settle / _settle_time) if _settle > 0.0 else 0.0
	model.position = p.global_basis.orthonormalized().inverse() * (_gap * share)


func _end_settle() -> void:
	_settle = 0.0
	_apply_gap()


## Escada de alçapão / esgoto: desce (ou sobe) pela escada e sai do outro lado.
## Fase 1: some pelo buraco (desce) ou sobe a escada até o teto. Fase 2: do outro lado, chega
## descendo a escada de baixo ou sai do buraco de cima e dá um passo para o lado.
const LADDER_TIME := 0.9
const LADDER_ARRIVE_TIME := 0.8
var _ladder := {}


## Host: começa a passagem. `start`: pé da escada aqui; `down`: descendo (alçapão no chão) ou
## subindo (escada para o teto); `arrive`: onde fica de pé do outro lado; `out_of_hole`: chega
## saindo de um buraco no chão (senão, descendo uma escada do teto).
func use_ladder(start: Vector3, down: bool, arrive: Vector3, out_of_hole: bool, arrive_column := Vector3.INF) -> void:
	if p.state == Player.State.DOWNED or p.state == Player.State.LADDER:
		return
	p.state = Player.State.LADDER
	p.velocity = Vector3.ZERO
	p._move = Vector3.ZERO
	_ladder = {"phase": 0, "t": 0.0, "from": Vector3(start.x, p.global_position.y, start.z),
		"to": start + (Vector3.DOWN * 1.9 if down else Vector3.UP * 2.6), "arrive": arrive, "out_of_hole": out_of_hole,
		"column": arrive if arrive_column == Vector3.INF else arrive_column}
	p._animator.play("climb", LADDER_TIME, true, 0.08)
	p._fx("fx_sound", ["step"])


func update_ladder(delta: float) -> void:
	_ladder.t = float(_ladder.t) + delta
	if int(_ladder.phase) == 0:
		var k := clampf(float(_ladder.t) / LADDER_TIME, 0.0, 1.0)
		p.global_position = (_ladder.from as Vector3).lerp(_ladder.to, ease(k, 0.8))
		if k >= 1.0:
			var arrive: Vector3 = _ladder.arrive
			var streamer := WorldStreamer.of(p)
			if streamer:
				streamer.load_now(arrive)
			# Chega pela escada do outro lado: de baixo do buraco (sai do chão) ou do teto.
			var column: Vector3 = _ladder.column
			_ladder.from = column + (Vector3.DOWN * 1.8 if _ladder.out_of_hole else Vector3.UP * 2.5)
			_ladder.phase = 1
			_ladder.t = 0.0
			p.global_position = _ladder.from
			p.reset_physics_interpolation()
			p._animator.play("climb", LADDER_ARRIVE_TIME, true, 0.05)
		return
	var k2 := clampf(float(_ladder.t) / LADDER_ARRIVE_TIME, 0.0, 1.0)
	var from: Vector3 = _ladder.from
	var to: Vector3 = _ladder.arrive
	var rise := clampf(k2 / 0.7, 0.0, 1.0)
	var step := clampf((k2 - 0.7) / 0.3, 0.0, 1.0)
	# Sobe/desce reto na escada e no fim dá o passo para fora.
	var column := Vector3(from.x, lerpf(from.y, to.y, ease(rise, 0.6)), from.z)
	p.global_position = Vector3(lerpf(column.x, to.x, step), column.y, lerpf(column.z, to.z, step))
	if k2 >= 1.0:
		p.global_position = to
		p.state = Player.State.NORMAL
		p.velocity = Vector3.ZERO
		_ladder = {}
