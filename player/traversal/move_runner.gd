extends RefCounted
## Toca um movimento de travessia (ficha traversal_move.gd) dobrando o caminho da captura até a
## borda real (motion warping):
## - até `contact_at`, o corpo se alinha com a borda (mão na quina ao subir; ao descer, o pé de
##   apoio fica plantado na beira enquanto o outro sai dela);
## - subindo, de `contact_at` a `land_at` a subida da captura é esticada ou encolhida para o pé
##   chegar exatamente no topo real em `land_at`;
## - subindo, nada atravessa a face: o corpo recua o que joelho e bacia pedirem (medido na
##   superfície real antes de começar) e os pés se apoiam nela até passar da quina;
## - descendo, o corpo nunca passa da altura em que estava e, de `contact_at` a `land_at`, cai
##   com a gravidade do jogo: a captura toca no ritmo que faz o pé chegar ao chão junto;
## - passando por cima, a mão mais baixa da captura fica presa na quina e o corpo gira em volta
##   dela; ao soltar, cai até os pés acharem o piso do outro lado (mais alto ou mais baixo que o
##   de saída: a pose agacha e levanta em cima dele);
## - pendurando, o corpo gira com a captura, as mãos chegam na quina no contato e o corpo desce
##   por fora da face; ao soltar, a física assume (queda e pouso normais);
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
## Subindo: distância (m) que cada parte do corpo guarda da face (do osso até a pele/sola).
const HIPS_CLEAR := 0.17
const KNEE_CLEAR := 0.08
## Pendurado, a cápsula inteira fica por fora: ao soltar, cai reto.
const HANG_CLEAR := GameConfig.PLAYER_RADIUS + 0.03
const HEAD_CLEAR := 0.2
const FOOT_CLEAR := 0.13
## Subindo: recuo máximo do corpo (m); mais que isto a mão não alcança a quina.
const MAX_RETREAT := 0.5
## O recuo começa e termina espalhado por estes quadros da captura.
const RETREAT_SPREAD := 4
## De onde o raio até a face sai (m para fora) e velocidade (m/s) com que o pé larga a face.
const FACE_REACH := 1.2
const FOOT_LEAVE_SPEED := 2.0
## Passando por cima: folga (m) entre a sola e o topo do obstáculo.
const FOOT_OVER := 0.12
## Passando por cima: o braço de apoio estica este tanto (m) a mais, para a coxa não raspar no topo.
const VAULT_LIFT := 0.07
## Descendo: queda mais curta que isto (s) não dá tempo de ler o movimento.
const MIN_FALL := 0.2
## Descendo: tempo (s do clipe) para o pé de apoio soltar a beira.
const FOOT_RELEASE := 0.08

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
## Para dentro da parede em que as mãos seguram (subindo, a frente; pendurando, as costas).
var _into := Vector3.ZERO
## Subindo: recuo do corpo (m, para trás) por quadro da captura, e o de cada pé agora.
var _retreat := PackedFloat32Array()
var _foot_back := {"L": 0.0, "R": 0.0}
var _surface_y := 0.0
## Descendo: altura da beira, pé que fica nela até o contato ("L"/"R") e ritmo da captura no ar.
var _edge_y := 0.0
var _support := "L"
var _fall_rate := 1.0
var _lip := Vector3.ZERO
## Onde o corpo de pé cabe no fim (up, over).
var _stand := Vector3.ZERO
var done := false
## Primeira metade de um movimento em dois tempos (ficha com `pull`): para neste instante do clipe, com
## as mãos ainda na quina, e a segunda metade continua daqui.
var stop_at := INF
## Diferença (m, no mundo) entre onde a primeira metade parou e onde esta começa: some com a mistura.
var _carry := Vector3.ZERO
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
	_into = -_basis.z if move.kind == "hang" else _basis.z
	_stand = targets.get("stand", Vector3.ZERO)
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
		_measure_retreat()
	elif move.kind == "over":
		_lip = targets.lip
		_surface_y = _stand.y
		_support = "L" if _clip.at(_clip.palm_l, contact).y < _clip.at(_clip.palm_r, contact).y else "R"
		_hands = {_support: targets.hands[_support]}
		if move.pull:
			# Já vem agarrado na quina; ao soltar, cai no tempo de uma queda de verdade.
			_carry = _origin - (_origin + _basis * _around_hand(contact))
			var fall := _around_hand(move.hands_off_at).y - (_local(_stand).y + ankle - _clip.low_foot(land).y)
			_fall_rate = (land - move.hands_off_at) / maxf(sqrt(2.0 * maxf(fall, 0.0) / GameConfig.GRAVITY), MIN_FALL)
	elif move.kind == "hang":
		_start_path.y = 0.0
		_hands = targets.hands
		_lip = targets.edge
		var edge := _local(targets.edge)
		var palms := _path(contact) + (_pose(_clip.palm_l, contact) + _pose(_clip.palm_r, contact)) * 0.5
		_at_contact = Vector3(-palms.x, edge.y - palms.y, edge.z - palms.z)
		_at_land = _at_contact
		_measure_retreat()
	else:
		# Altura contada do herói de pé (quadro 0 da captura), não da pose agachada do start_at.
		_start_path.y = 0.0
		var edge := _local(targets.edge)
		var ground := _local(targets.ground)
		_surface_y = (targets.ground as Vector3).y
		_edge_y = (targets.edge as Vector3).y
		# Saída: o pé de apoio (o de trás) solta exatamente na beira real.
		_support = "L" if _clip.at(_clip.foot_l, contact).z < _clip.at(_clip.foot_r, contact).z else "R"
		_at_contact = Vector3(0.0, 0.0, edge.z - (_path(contact).z + _foot(_support, contact).z))
		# Chegada: o meio dos pés no ponto de pouso conferido por quem chamou.
		var low := _clip.low_foot(land)
		_at_land = Vector3(0.0, ground.y + ankle - (_path(land).y + low.y), ground.z - (_path(land).z + _feet_mid(land).z))
		var drop := _lowest(contact) - (_path(land).y + _at_land.y)
		_fall_rate = (land - contact) / maxf(sqrt(2.0 * maxf(drop, 0.0) / GameConfig.GRAVITY), MIN_FALL)
	p.basis = Basis.looking_at(facing)
	p._facing = facing
	p.velocity = Vector3.ZERO
	p._move = Vector3.ZERO
	p._animator.set_scripted(true)
	p._animator.play_from(move.action, move.start_at, move.rate, move.blend_in)


## Um quadro do movimento. Devolve true no quadro em que o controle volta ao herói.
func update(delta: float) -> bool:
	_played += delta
	var rate := _rate_at(_time)
	_time = minf(_time + delta * rate, _clip.length)
	p._animator.set_rate(_rate_at(_time))
	p.global_position = _origin + _basis * _track(_time) + _carry * (1.0 - smoothstep(0.0, 1.0, _played / maxf(move.blend_in, 0.01)))
	if move.kind == "hang":
		p._facing = _basis.z.rotated(Vector3.UP, _yaw(_time))
		p.basis = Basis.looking_at(p._facing)
	_ik(delta)
	if _time >= stop_at:
		return true
	if _time >= move.release_at or _time >= _clip.length:
		_release()
		return true
	return false


## Ritmo da captura no instante `time`: o da ficha; caindo, o que dura a queda de verdade.
func _rate_at(time: float) -> float:
	if move.pull and time >= move.hands_off_at and time < move.land_at:
		return _fall_rate
	return _fall_rate if move.kind == "down" and time >= move.contact_at and time < move.land_at else move.rate


## Onde o corpo está (espaço do herói, desde o começo) no instante `time`.
func _track(time: float) -> Vector3:
	if move.kind == "down":
		return _descent(time)
	if move.kind == "over":
		return _vault(time)
	# Contato logo no começo (já pendurado na captura): o alinhamento com a borda acontece no
	# tempo de jogo (align_time), para o corpo não teleportar até ela.
	var aligned := 1.0
	if move.contact_at - move.start_at < move.align_time * move.rate:
		aligned = smoothstep(0.0, 1.0, _played / maxf(move.align_time, 0.001))
	return _path(time) + _correction(time) - _at_contact * (1.0 - aligned) - _basis.inverse() * _into * _retreat_at(time) * aligned


## Descida: até o contato o corpo só pode baixar (o impulso para cima da captura fica de fora);
## no ar, cai acelerando com a gravidade e avança em velocidade constante; depois, a captura
## amortece no chão.
func _descent(time: float) -> Vector3:
	var at := _path(time)
	if time <= move.contact_at:
		var a := smoothstep(0.0, 1.0, (time - move.start_at) / maxf(move.contact_at - move.start_at, 0.001))
		# A altura da captura entra junto com a mistura da pose (senão o corpo cai de um quadro para o outro).
		var bent := smoothstep(0.0, 1.0, _played / maxf(move.blend_in, 0.01))
		return Vector3(at.x, _lowest(time) * bent, at.z + _at_contact.z * a)
	if time >= move.land_at:
		return at + _at_land
	var air := (time - move.contact_at) / (move.land_at - move.contact_at)
	var from := Vector3(_path(move.contact_at).x, _lowest(move.contact_at), _path(move.contact_at).z + _at_contact.z)
	var to := _path(move.land_at) + _at_land
	return Vector3(lerpf(from.x, to.x, air), lerpf(from.y, to.y, air * air), lerpf(from.z, to.z, air))


## Passar por cima: do chão até a mão chegar na quina; preso nela enquanto a captura gira em volta
## da mão; solto, segue até o piso do outro lado sem o pé entrar nele.
func _vault(time: float) -> Vector3:
	var off := move.hands_off_at
	if time < move.contact_at:
		var a := (time - move.start_at) / maxf(move.contact_at - move.start_at, 0.001)
		return _around_hand(move.contact_at) * smoothstep(0.0, 1.0, a)
	if time < off:
		return _around_hand(time)
	var from := _around_hand(off)
	var stand := _local(_stand)
	var floor_y := stand.y + _profile.ankle_lift
	var air := clampf((time - off) / maxf(move.land_at - off, 0.001), 0.0, 1.0)
	var down := minf(from.y, floor_y - _clip.low_foot(move.land_at).y)
	var y := maxf(lerpf(from.y, down, air * air), floor_y - _clip.low_foot(time).y)
	return Vector3(0.0, y, lerpf(from.z, stand.z - _feet_mid(move.land_at).z, air))


## Onde o corpo fica para a palma de apoio estar na quina no instante `time`.
func _around_hand(time: float) -> Vector3:
	var palm := _clip.at(_clip.palm_l if _support == "L" else _clip.palm_r, time)
	var lip := _local(_lip)
	return Vector3(0.0, lip.y - palm.y + VAULT_LIFT, lip.z - palm.z)


## Menor altura do caminho entre o começo do movimento e `time` (nunca acima do herói de pé).
func _lowest(time: float) -> float:
	var lowest := 0.0
	var t := move.start_at
	while t < time:
		lowest = minf(lowest, _path(t).y)
		t += 1.0 / _clip.fps
	return minf(lowest, _path(time).y)


## Correção do caminho de uma subida no instante `time`: alinha até o contato, estica do contato
## à chegada, e depois fica.
func _correction(time: float) -> Vector3:
	var contact := move.contact_at
	var land := move.land_at
	var fix: Vector3
	if time >= land:
		fix = _at_land
	elif time <= contact:
		fix = _at_contact * smoothstep(0.0, 1.0, (time - move.start_at) / maxf(contact - move.start_at, 0.001))
	else:
		# Entre contato e chegada: anda junto com a subida da própria captura.
		var from := _path(contact).y
		var to := _path(land).y
		var w := clampf((_path(time).y - from) / (to - from), 0.0, 1.0) if absf(to - from) > 0.05 else (time - contact) / (land - contact)
		fix = _at_contact.lerp(_at_land, smoothstep(0.0, 1.0, w))
	return fix


## Quanto o corpo precisa recuar, em cada quadro da captura, para joelhos e bacia passarem por
## fora da face que está de verdade na frente (porta, janela, para-lama, muro).
func _measure_retreat() -> void:
	var space := p.get_world_3d().direct_space_state
	var parts := [[_clip.hips, HANG_CLEAR if move.kind == "hang" else HIPS_CLEAR], [_clip.knee_l, KNEE_CLEAR], [_clip.knee_r, KNEE_CLEAR]]
	if move.kind == "hang":
		parts.append([_clip.head, HEAD_CLEAR])
	var needed := PackedFloat32Array()
	for frame in _clip.path.size():
		var time := frame / _clip.fps
		var body := _path(time) + _correction(time)
		var back := 0.0
		if time < move.land_at or move.kind == "hang":
			for part: Array in parts:
				back = maxf(back, _behind_face(space, _origin + _basis * (body + _pose(part[0], time)), part[1]))
		needed.append(minf(back, MAX_RETREAT))
	# O pior dos quadros vizinhos, depois a média deles: nunca menos que o preciso, sem tranco.
	var widest := _windowed(needed, func(a: float, b: float) -> float: return maxf(a, b))
	_retreat = _windowed(widest, func(a: float, b: float) -> float: return a + b)
	for frame in _retreat.size():
		_retreat[frame] /= RETREAT_SPREAD * 2 + 1


func _windowed(values: PackedFloat32Array, join: Callable) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in values.size():
		var total := 0.0
		for k in range(i - RETREAT_SPREAD, i + RETREAT_SPREAD + 1):
			total = join.call(total, values[clampi(k, 0, values.size() - 1)])
		out.append(total)
	return out


func _retreat_at(time: float) -> float:
	var f := clampf(time, 0.0, _clip.length) * _clip.fps
	var i := mini(int(f), _retreat.size() - 1)
	return lerpf(_retreat[i], _retreat[mini(i + 1, _retreat.size() - 1)], f - i)


## Quanto `at` tem de voltar para trás para ficar a `clear` da face que está na altura dele (0 =
## já está por fora). Piso e topo não contam: só face em pé.
func _behind_face(space: PhysicsDirectSpaceState3D, at: Vector3, clear: float) -> float:
	var ahead := _into
	var query := PhysicsRayQueryParameters3D.create(at - ahead * FACE_REACH, at + ahead * clear, GameConfig.LAYER_SOLID, [p.get_rid()])
	var hit := space.intersect_ray(query)
	if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.7:
		return 0.0
	return ahead.dot(at - (hit.position as Vector3)) + clear


## Mãos na quina (subindo) e pés no piso (perto da chegada), pelos instantes da ficha.
func _ik(delta: float) -> void:
	if move.kind != "down":
		# A mão vai para a quina junto com a mistura da pose (ou chegando no contato) e solta
		# devagar: braço sem estalo.
		var grip := smoothstep(0.0, 1.0, _played / maxf(move.blend_in, HAND_EASE))
		if move.pull:
			grip = 1.0
		elif move.contact_at - move.start_at > 0.05:
			grip = smoothstep(move.contact_at - HAND_EASE * move.rate, move.contact_at, _time)
		grip *= 1.0 - smoothstep(move.hands_off_at - HAND_EASE * move.rate, move.hands_off_at, _time)
		var targets := {}
		for side: String in _hands:
			targets[side] = (_hands[side] as Vector3) - _into * _profile.wrist_back + Vector3.UP * _profile.wrist_lift
		p._animator.set_hands(targets, grip)
	elif _time < move.contact_at + FOOT_RELEASE:
		# Descendo: o pé de apoio não sai da beira enquanto o outro passa dela.
		var hold := smoothstep(0.0, 1.0, _played / maxf(move.blend_in, 0.01)) * (1.0 - smoothstep(move.contact_at, move.contact_at + FOOT_RELEASE, _time))
		var at := _origin + _basis * (_track(_time) + _foot(_support, _time))
		p._animator.set_feet({_support: Vector3(at.x, _edge_y + _profile.ankle_lift, at.z)}, hold)
		return
	var plant := smoothstep(move.land_at - 0.15, move.land_at, _time) if move.kind != "hang" else 0.0
	if plant < 0.01 and move.kind == "down":
		p._animator.set_feet({}, 0.0)
		return
	var space := p.get_world_3d().direct_space_state
	var exclude: Array[RID] = [p.get_rid()]
	var feet := {}
	var position := _origin + _basis * _track(_time)
	for side: String in ["L", "R"]:
		var foot := position + _basis * _foot(side, _time)
		if move.kind == "over":
			# As pernas passam por cima do topo, nunca por dentro dele.
			var top := LedgeFinder.surface_below(space, foot, _lip.y + 0.3, _lip.y - 0.1, GameConfig.LAYER_SOLID, exclude)
			if top != Vector3.INF:
				foot.y = maxf(foot.y, top.y + FOOT_OVER)
			feet[side] = foot
		elif move.kind != "down":
			# Na face, o pé encosta nela; passou da quina, solta aos poucos.
			_foot_back[side] = maxf(_behind_face(space, foot, FOOT_CLEAR), float(_foot_back[side]) - FOOT_LEAVE_SPEED * delta)
			foot -= _into * float(_foot_back[side])
			feet[side] = foot
		if move.kind == "hang":
			continue
		var hit := LedgeFinder.surface_below(space, foot, _surface_y + 0.35, _surface_y - 0.35, GameConfig.LAYER_SOLID, exclude)
		if hit != Vector3.INF:
			var planted := hit + Vector3.UP * _profile.ankle_lift
			feet[side] = planted if move.kind == "down" else foot.lerp(planted, plant)
	p._animator.set_feet(feet, plant if move.kind == "down" else smoothstep(0.0, 1.0, _played / maxf(move.blend_in, 0.01)))


## Controle de volta: os pés do herói vão para baixo da pose (no piso); `gap` guarda quanto o
## corpo andou nisso.
func _release() -> void:
	done = true
	if move.kind == "hang":
		p._animator.set_hands({}, 0.0)
		p._animator.set_feet({}, 0.0)
		p._animator.set_scripted(false)
		return
	var position := p.global_position
	var mid := position + _basis * _feet_mid(_time)
	var space := p.get_world_3d().direct_space_state
	var exclude: Array[RID] = [p.get_rid()]
	var floor_hit := LedgeFinder.surface_below(space, mid, _surface_y + 0.4, _surface_y - 0.4, GameConfig.LAYER_SOLID, exclude)
	if floor_hit == Vector3.INF:
		floor_hit = Vector3(position.x, _surface_y, position.z)
	# Encostado demais na borda (lateral da caçamba), a física empurraria o corpo para fora dela:
	# o herói fica onde foi conferido que ele cabe, e o modelo chega lá junto com a folga.
	if move.kind != "down" and not LedgeFinder.room(space, floor_hit, GameConfig.PLAYER_RADIUS, GameConfig.PLAYER_HEIGHT, _profile.room_lift, GameConfig.LAYER_SOLID, exclude):
		floor_hit = _stand
	p.global_position = floor_hit + Vector3.UP * 0.02
	gap = position - p.global_position
	p.reset_physics_interpolation()
	p._animator.set_hands({}, 0.0)
	p._animator.set_feet({}, 0.0)
	p._animator.set_scripted(false)


## Caminho da captura desde o começo do movimento, no espaço do herói.
func _path(time: float) -> Vector3:
	return _clip.at(_clip.path, time) - _start_path


## Giro do corpo (rad) desde o começo do movimento, tirado da captura na importação.
func _yaw(time: float) -> float:
	return p._animator.root_yaw(move.action, time) - p._animator.root_yaw(move.action, move.start_at)


## Ponto da pose parada (série do MoveClip), no espaço do herói do começo do movimento.
func _pose(series: PackedVector3Array, time: float) -> Vector3:
	return _clip.at(series, time).rotated(Vector3.UP, _yaw(time) if move.kind == "hang" else 0.0)


## Pé `side` ("L"/"R") na pose parada (espaço do herói).
func _foot(side: String, time: float) -> Vector3:
	return _pose(_clip.foot_l if side == "L" else _clip.foot_r, time)


## Meio dos pés na pose parada (espaço do herói).
func _feet_mid(time: float) -> Vector3:
	return (_clip.at(_clip.foot_l, time) + _clip.at(_clip.foot_r, time)) * 0.5


func _local(world: Vector3) -> Vector3:
	return _basis.inverse() * (world - _origin)
