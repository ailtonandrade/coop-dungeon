extends RefCounted
## Travessia do herói: escalar bordas (agarra a quina, puxa no ritmo do clipe, passa por cima)
## e escada de alçapão/esgoto. Separado do player.gd para cada movimento novo (deslizar, pular
## muro, balançar) entrar aqui sem mexer no resto.

var p: Player
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _climb_wall := Vector3.ZERO
var _climb_time := 0.4
## Borda acima disto (m) usa a escalada alta (pendura e puxa); clipe tocado a 1/CLIMB_PLAYBACK.
const CLIMB_HIGH := 1.0
const CLIMB_PLAYBACK := 0.85
## Distância de cada mão ao meio, na quina (m).
const CLIMB_HAND_SPREAD := 0.2
## Salto até ficar pendurado na quina, quando a borda é mais alta que a subida do clipe (s).
const GRAB_TIME := 0.3
## Escala só bordas pelo menos tão altas acima do chão (m); abaixo disso o pulo passa por cima.
const MANTLE_MIN_HEIGHT := 0.9
## Topo mínimo (m, além do ponto onde a mão agarra) para ter onde pisar.
const MANTLE_MIN_DEPTH := 0.3
var _action := "climb"
var _rise := 0.0
var _scale := 1.0
var _grab_time := 0.0
var _hang_y := 0.0


func _init(player: Player) -> void:
	p = player


## Escalada: procura uma parede à frente, acha o topo dela com um raio de cima para
## baixo e confere se cabe o herói lá em cima. Paredes altas demais não têm topo ao alcance.
func try_mantle() -> bool:
	var space := p.get_world_3d().direct_space_state
	var wall := {}
	for height: float in [1.2, 0.5]:
		var from := p.global_position + Vector3.UP * height
		var ray := PhysicsRayQueryParameters3D.create(from, from + p._facing * 0.8, GameConfig.LAYER_SOLID)
		wall = space.intersect_ray(ray)
		if not wall.is_empty():
			break
	if wall.is_empty() or absf(wall.normal.y) > 0.3:
		return false

	var probe: Vector3 = wall.position + p._facing * 0.25
	var top_ray := PhysicsRayQueryParameters3D.create(
			Vector3(probe.x, p.global_position.y + GameConfig.MANTLE_REACH + 0.3, probe.z),
			Vector3(probe.x, p.global_position.y + 0.3, probe.z), GameConfig.LAYER_SOLID)
	var top := space.intersect_ray(top_ray)
	if top.is_empty() or top.normal.y < 0.7:
		return false
	var ledge: Vector3 = top.position
	if ledge.y - p.global_position.y > GameConfig.MANTLE_REACH:
		return false
	# Só escala o que precisa: coisa baixa (cone, caixote, meio-fio) o pulo já passa por cima.
	var floor_ray := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 0.2,
			p.global_position + Vector3.DOWN * 3.0, GameConfig.LAYER_SOLID)
	var ground := space.intersect_ray(floor_ray)
	var ground_y: float = ground.position.y if not ground.is_empty() else p.global_position.y
	if ledge.y - ground_y < MANTLE_MIN_HEIGHT:
		return false
	# E precisa de um topo para pisar: ponta de cone, poste ou grade fina não contam.
	var deeper: Vector3 = probe + p._facing * MANTLE_MIN_DEPTH
	var deep_ray := PhysicsRayQueryParameters3D.create(Vector3(deeper.x, ledge.y + 0.3, deeper.z),
			Vector3(deeper.x, ledge.y - 0.15, deeper.z), GameConfig.LAYER_SOLID)
	var deep := space.intersect_ray(deep_ray)
	if deep.is_empty() or deep.normal.y < 0.7:
		return false

	var capsule := CapsuleShape3D.new()
	capsule.radius = GameConfig.PLAYER_RADIUS
	capsule.height = GameConfig.PLAYER_HEIGHT
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = capsule
	room.transform = Transform3D(Basis.IDENTITY, ledge + Vector3.UP * (GameConfig.PLAYER_HEIGHT / 2.0 + 0.05))
	room.collision_mask = GameConfig.LAYER_SOLID | GameConfig.LAYER_ENEMIES
	if not space.intersect_shape(room, 1).is_empty():
		return false

	p.state = Player.State.CLIMBING
	p._state_timer = 0.0
	_climb_from = p.global_position
	_climb_to = ledge + Vector3.UP * 0.02
	# Cola o corpo na parede (as mãos alcançam a quina) antes de subir.
	_climb_wall = Vector3(wall.position.x, p.global_position.y, wall.position.z) - p._facing * (GameConfig.PLAYER_RADIUS + 0.05)
	p.velocity = Vector3.ZERO
	p._move = Vector3.ZERO
	var height := ledge.y - p.global_position.y
	# Borda alta: pula e agarra a quina, fica pendurado e sobe ("climb_hang"). Baixa: escala a
	# parede direto ("climb_wall"). Sem esses clipes, os antigos ("climb_high"/"climb").
	_action = ("climb_hang" if height > CLIMB_HIGH else "climb_wall")
	if not p._animator.has(_action):
		_action = "climb_high" if height > CLIMB_HIGH else "climb"
	_climb_time = maxf(GameConfig.MANTLE_TIME, p._animator.length(_action) * CLIMB_PLAYBACK) if p._animator.has(_action) else GameConfig.MANTLE_TIME
	# Curva de subida do clipe (root motion): a cápsula sobe junto com a bacia da captura. A borda
	# mais alta que a subida do clipe começa pendurada: um salto curto até a quina antes.
	_rise = p._animator.root_total(_action)
	_grab_time = 0.0
	_scale = 1.0
	_hang_y = _climb_from.y
	if _rise > 0.05:
		if height > _rise:
			_hang_y = ledge.y - _rise
			_grab_time = GRAB_TIME
		else:
			_scale = height / _rise
		# Pendurado no primeiro quadro do clipe enquanto salta até a quina.
		p._animator.play_from(_action, 0.0, 0.0001 if _grab_time > 0.0 else 1.0 / CLIMB_PLAYBACK, 0.08)
	else:
		p._animator.play(_action, _climb_time, true, 0.08)
	return true


## Fases: (borda alta) salta até ficar pendurado na quina -> sobe no ritmo do clipe (a cápsula
## segue a curva de subida da captura) -> passa por cima e anda para cima da borda.
func update_climb(delta: float) -> void:
	p._state_timer += delta
	if _grab_time > 0.0:
		var g := clampf(p._state_timer / _grab_time, 0.0, 1.0)
		var jump := Vector3(_climb_wall.x, lerpf(_climb_from.y, _hang_y, ease(g, 0.5)), _climb_wall.z)
		p.global_position = _climb_from.lerp(jump, smoothstep(0.0, 0.6, g))
		p.global_position.y = jump.y
		_hold_hands(smoothstep(0.5, 1.0, g))
		if g < 1.0:
			return
		_grab_time = 0.0
		p._state_timer = 0.0
		_climb_from = p.global_position
		p._animator.play_from(_action, 0.0, 1.0 / CLIMB_PLAYBACK, 0.05)
	var t := clampf(p._state_timer / _climb_time, 0.0, 1.0)
	var grab := smoothstep(0.0, 0.15, t)
	var forward := smoothstep(0.65, 1.0, t)
	var base := _climb_from.lerp(_climb_wall, grab)
	var pos := base.lerp(_climb_to, forward)
	var curve := p._animator.root_rise(_action, p._state_timer / CLIMB_PLAYBACK) if _rise > 0.05 else -1.0
	if curve >= 0.0:
		# Sobe como a bacia da captura; no fim, assenta na borda.
		pos.y = lerpf(_climb_from.y + maxf(curve, 0.0) * _scale, _climb_to.y, forward)
	else:
		pos.y = lerpf(_climb_from.y, _climb_to.y, smoothstep(0.1, 0.7, t))
	p.global_position = pos
	# Mãos agarradas na quina enquanto o corpo sobe; soltam quando ele passa por cima.
	_hold_hands((1.0 if _rise > 0.05 and p._animator.has("climb_hang") else smoothstep(0.0, 0.12, t)) * (1.0 - smoothstep(0.72, 0.95, t)))
	if t >= 1.0:
		p.state = Player.State.NORMAL
		p.velocity = Vector3.ZERO
		p._animator.set_hands({}, 0.0)
		# Termina de pé e parado em cima (não entra na pose de queda).
		p._animator.play("idle", 0.0, true, 0.2)


## Mãos presas na quina (IK), com peso `weight`.
func _hold_hands(weight: float) -> void:
	var side := Vector3.UP.cross(p._facing).normalized()
	var edge := Vector3(_climb_wall.x, _climb_to.y + 0.02, _climb_wall.z) + p._facing * (GameConfig.PLAYER_RADIUS + 0.08)
	p._animator.set_hands({"L": edge + side * CLIMB_HAND_SPREAD, "R": edge - side * CLIMB_HAND_SPREAD}, weight)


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
