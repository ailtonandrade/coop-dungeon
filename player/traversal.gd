extends RefCounted
## Travessia do herói: escalar bordas (agarra a quina, puxa no ritmo do clipe, passa por cima)
## e escada de alçapão/esgoto. Separado do player.gd para cada movimento novo (deslizar, pular
## muro, balançar) entrar aqui sem mexer no resto.

var p: Player

## Ferramenta de escalada: LedgeFinder acha a borda (face, quina real, uma quina por mão, onde
## pisar) em qualquer superfície; a ficha (default.tres) guarda os números. Aqui fica só o movimento:
## pendura, sobe no ritmo do clipe com o corpo encostado na face e as mãos presas na quina, passa
## por cima.
const LedgeFinder := preload("res://player/climb/ledge_finder.gd")
const ClimbProfile := preload("res://player/climb/climb_profile.gd")
var _profile := preload("res://player/climb/default.tres") as ClimbProfile
## Borda acima disto (m) usa a escalada alta (pendura e puxa); clipe tocado a 1/CLIMB_PLAYBACK.
const CLIMB_HIGH := 1.0
const CLIMB_PLAYBACK := 0.85
## Salto até ficar pendurado na quina, quando a borda é mais alta que a subida do clipe (s).
const GRAB_TIME := 0.3

var _ledge := {}
var _facing := Vector3.FORWARD
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _glued := Vector3.ZERO
var _climb_time := 0.4
var _action := "climb"
var _rise := 0.0
var _scale := 1.0
var _grab_time := 0.0
var _hang_y := 0.0


func _init(player: Player) -> void:
	p = player


## Escalada: pergunta ao LedgeFinder se há uma borda escalável à frente e começa a subir.
func try_mantle() -> bool:
	var space := p.get_world_3d().direct_space_state
	var ledge := LedgeFinder.find(space, p.global_position, p._facing, _profile, GameConfig.PLAYER_RADIUS,
			GameConfig.PLAYER_HEIGHT, GameConfig.LAYER_SOLID, [p.get_rid()])
	if ledge.is_empty():
		return false
	_ledge = ledge
	# De frente para a face (perpendicular a ela), não para onde o controle apontava.
	var normal: Vector3 = ledge.normal
	_facing = Vector3(-normal.x, 0.0, -normal.z).normalized() if Vector2(normal.x, normal.z).length() > 0.3 else p._facing
	p._facing = _facing
	p.state = Player.State.CLIMBING
	p._state_timer = 0.0
	p.velocity = Vector3.ZERO
	p._move = Vector3.ZERO
	_climb_from = p.global_position
	_climb_to = (ledge.stand as Vector3) + Vector3.UP * 0.02
	_glued = _against_face((ledge.face as Vector3), _climb_from.y)
	var lip: Vector3 = ledge.lip
	var height := lip.y - p.global_position.y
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
			_hang_y = lip.y - _rise
			_grab_time = GRAB_TIME
		else:
			_scale = height / _rise
		# Pendurado no primeiro quadro do clipe enquanto salta até a quina.
		p._animator.play_from(_action, 0.0, 0.0001 if _grab_time > 0.0 else 1.0 / CLIMB_PLAYBACK, 0.08)
	else:
		p._animator.play(_action, _climb_time, true, 0.08)
	return true


## Fases: (borda alta) salta até ficar pendurado na quina -> sobe no ritmo do clipe (a cápsula
## segue a curva de subida da captura, encostada na face) -> passa por cima e pisa no topo.
func update_climb(delta: float) -> void:
	p._state_timer += delta
	p._facing = _facing
	if _grab_time > 0.0:
		var g := clampf(p._state_timer / _grab_time, 0.0, 1.0)
		var y := lerpf(_climb_from.y, _hang_y, ease(g, 0.5))
		var to := _follow_face(y)
		p.global_position = Vector3(lerpf(_climb_from.x, to.x, smoothstep(0.0, 0.6, g)), y, lerpf(_climb_from.z, to.z, smoothstep(0.0, 0.6, g)))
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
	var y: float
	var curve := p._animator.root_rise(_action, p._state_timer / CLIMB_PLAYBACK) if _rise > 0.05 else -1.0
	if curve >= 0.0:
		# Sobe como a bacia da captura; no fim, assenta no topo.
		y = lerpf(_climb_from.y + maxf(curve, 0.0) * _scale, _climb_to.y, forward)
	else:
		y = lerpf(_climb_from.y, _climb_to.y, smoothstep(0.1, 0.7, t))
	# Encostado na face na altura em que o corpo está agora; no fim, anda para cima do topo.
	var against := _follow_face(y)
	var pos := _climb_from.lerp(against, grab).lerp(_climb_to, forward)
	pos.y = y
	p.global_position = pos
	# Mãos presas na quina enquanto o corpo sobe; soltam quando ele passa por cima.
	_hold_hands((1.0 if _rise > 0.05 and p._animator.has("climb_hang") else smoothstep(0.0, 0.12, t)) * (1.0 - smoothstep(0.72, 0.95, t)))
	_plant_feet(smoothstep(_profile.feet_from, _profile.feet_full, t))
	if t >= 1.0:
		p.state = Player.State.NORMAL
		p.velocity = Vector3.ZERO
		p._animator.set_hands({}, 0.0)
		p._animator.set_feet({}, 0.0)
		# Termina de pé e parado em cima (não entra na pose de queda).
		p._animator.play("idle", 0.0, true, 0.2)


## Onde o corpo fica encostado na face com os pés na altura `feet_y`: mede a face com um raio do
## peito (a face muda com a altura: porta saltada, cabine recuada). Sem face ali (já acima da
## quina), fica onde estava.
func _follow_face(feet_y: float) -> Vector3:
	var space := p.get_world_3d().direct_space_state
	var feet := Vector3(_glued.x, feet_y, _glued.z) - _facing * 0.3
	var face := LedgeFinder.face_at(space, feet, _facing, _profile.glue_height, 0.3 + GameConfig.PLAYER_RADIUS + _profile.probe_distance,
			GameConfig.LAYER_SOLID, [p.get_rid()])
	# Só vale face aquém da quina: acima da borda o raio passa por cima e bateria em outra coisa
	# lá dentro (a cabine atrás da caçamba).
	if face != Vector3.INF and (face - (_ledge.lip as Vector3)).dot(_facing) < 0.05:
		_glued = _against_face(face, feet_y)
	return Vector3(_glued.x, feet_y, _glued.z)


func _against_face(face: Vector3, feet_y: float) -> Vector3:
	var at := face - _facing * (GameConfig.PLAYER_RADIUS + _profile.body_gap)
	return Vector3(at.x, feet_y, at.z)


## Pés pisando no topo depois da quina (IK), com peso `weight`: na reta final da subida ele está
## agachado em cima, então os pés já apoiam (não ficam soltos no ar).
func _plant_feet(weight: float) -> void:
	if weight < 0.01:
		return
	var space := p.get_world_3d().direct_space_state
	var side := Vector3.UP.cross(_facing).normalized()
	var lip: Vector3 = _ledge.lip
	var targets := {}
	for foot: String in LedgeFinder.SIDES:
		var at := lip + _facing * _profile.foot_inset + side * _profile.foot_spread * float(LedgeFinder.SIDES[foot])
		var hit := LedgeFinder.surface_below(space, at, lip.y + 0.4, lip.y - _profile.step_down, GameConfig.LAYER_SOLID, [p.get_rid()])
		if hit != Vector3.INF:
			targets[foot] = hit + Vector3.UP * _profile.ankle_lift
	p._animator.set_feet(targets, weight)


## Mãos presas cada uma na sua quina (IK), com peso `weight`: a palma cobre a quina.
func _hold_hands(weight: float) -> void:
	var targets := {}
	for side: String in _ledge.hands:
		targets[side] = (_ledge.hands[side] as Vector3) - _facing * _profile.wrist_back + Vector3.UP * _profile.wrist_lift
	p._animator.set_hands(targets, weight)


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
