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
const ClimbProfile := preload("res://player/climb/climb_profile.gd")
const MoveClip := preload("res://player/traversal/move_clip.gd")
const MoveRunner := preload("res://player/traversal/move_runner.gd")
const TraversalMove := preload("res://player/traversal/traversal_move.gd")
const MOVES_DIR := "res://player/traversal/moves/"
var _profile := preload("res://player/climb/default.tres") as ClimbProfile
## Fichas de movimento (carregadas uma vez).
static var _moves: Array[TraversalMove] = []

var _runner: MoveRunner
## Folga do modelo depois de um movimento (some em `_settle_time`).
var _gap := Vector3.ZERO
var _settle := 0.0
var _settle_time := 0.25


func _init(player: Player) -> void:
	p = player
	if _moves.is_empty():
		for file in ResourceLoader.list_directory(MOVES_DIR):
			if file.ends_with(".tres"):
				_moves.append(load(MOVES_DIR + file))
		_moves.sort_custom(func(a: TraversalMove, b: TraversalMove) -> bool: return a.priority > b.priority)


## Movimento em andamento (para testes e para a rede saber o que toca).
func current_move() -> TraversalMove:
	return _runner.move if _runner and not _runner.done else null


## Subir: pergunta ao LedgeFinder se há borda escalável à frente e escolhe a ficha "up" que cabe
## na altura dela. Vale no chão (apertou pular perto da borda) e no ar (pulo contra a borda).
func try_mantle() -> bool:
	var space := p.get_world_3d().direct_space_state
	var ledge := LedgeFinder.find(space, p.global_position, p._facing, _profile, GameConfig.PLAYER_RADIUS,
			GameConfig.PLAYER_HEIGHT, GameConfig.LAYER_SOLID, [p.get_rid()])
	if ledge.is_empty():
		return false
	var height := (ledge.lip as Vector3).y - p.global_position.y
	var move := _pick("up", height, Combat.flat(p.velocity).length())
	if move == null:
		return false
	# De frente para a face (perpendicular a ela), não para onde o controle apontava.
	var normal: Vector3 = ledge.normal
	var facing := Vector3(-normal.x, 0.0, -normal.z).normalized() if Vector2(normal.x, normal.z).length() > 0.3 else p._facing
	return _begin(move, facing, {"lip": ledge.lip, "hands": ledge.hands, "stand": ledge.stand})


## Descer: andando para fora de uma borda (o piso à frente some), escolhe a ficha "down" que
## cabe na altura da descida. Correndo acima do limite da ficha, não desce: o herói pula da borda.
func try_descend(dir: Vector3) -> bool:
	if dir.length_squared() < 0.25 or p._facing.dot(dir.normalized()) < 0.7:
		return false
	var space := p.get_world_3d().direct_space_state
	var forward := dir.normalized()
	var feet := p.global_position
	var exclude: Array[RID] = [p.get_rid()]
	var reach := GameConfig.PLAYER_RADIUS + 0.35
	# Piso ainda no mesmo nível logo à frente: não é beira (um raio só, quase todo quadro).
	if LedgeFinder.surface_below(space, feet + forward * reach, feet.y + 0.3, feet.y - Player.STEP_HEIGHT, GameConfig.LAYER_SOLID, exclude) != Vector3.INF:
		return false
	# A beira: anda à frente até o piso sumir (descer mais que um degrau).
	var edge := Vector3.INF
	var step := 0.05
	var at := 0.0
	while at <= reach:
		var hit := LedgeFinder.surface_below(space, feet + forward * at, feet.y + 0.3, feet.y - Player.STEP_HEIGHT, GameConfig.LAYER_SOLID, exclude)
		if hit == Vector3.INF:
			edge = feet + forward * maxf(at - step, 0.0)
			break
		at += step
	if edge == Vector3.INF:
		return false
	var below := LedgeFinder.surface_below(space, edge + forward * 0.4, feet.y, feet.y - 4.0, GameConfig.LAYER_SOLID, exclude)
	if below == Vector3.INF:
		return false
	var move := _pick("down", feet.y - below.y, Combat.flat(p.velocity).length())
	if move == null:
		return false
	# O chão onde a captura pousa: a beira mais o avanço que ela faz no ar.
	var clip := _clip_of(move)
	var flight := (clip.at(clip.path, move.land_at) - clip.at(clip.path, move.contact_at)).z
	var ground := LedgeFinder.surface_below(space, edge + forward * maxf(flight, 0.3), feet.y, feet.y - 4.0, GameConfig.LAYER_SOLID, exclude)
	if ground == Vector3.INF or not move.fits(feet.y - ground.y, 0.0):
		ground = below
	return _begin(move, forward, {"edge": Vector3(edge.x, feet.y, edge.z), "ground": ground})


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


func _begin(move: TraversalMove, facing: Vector3, targets: Dictionary) -> bool:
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
		p.state = Player.State.NORMAL
		p.velocity = Vector3.ZERO
		if _runner:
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
