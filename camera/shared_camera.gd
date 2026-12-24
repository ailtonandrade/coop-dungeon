extends Camera3D
## Câmera única compartilhada (sem tela dividida): segue o centro do grupo
## e se afasta quando os jogadores se espalham.
##
## Com um jogador só nesta tela e a opção ligada (Settings.camera_mode = "behind"), vira uma
## câmera atrás do herói, estilo GTA: o analógico direito ou o mouse giram a câmera, andar é
## relativo a ela e o ataque vai para a frente dela. Entrou mais alguém no sofá: volta para a
## de cima sozinha.

@export var player_root: Node3D

const SHAKE_DECAY := 2.5
const SNAP_DISTANCE := 25.0
const SHAKE_MAX_OFFSET := 0.6
## Inclinação da câmera atrás do herói em que a mira sai reta (a câmera começa assim).
const BEHIND_PITCH_LEVEL := -0.3
## Mira atrás do herói: até onde procura o alvo no meio da tela, e a altura de onde o tiro sai
## (a mesma do Player._shoot_arrow).
const AIM_DISTANCE := 60.0
const SHOT_HEIGHT := 1.1
## Atrás do herói com uma parede no meio: com menos espaço que isto (m), em vez de entrar no
## corpo dele, a câmera sobe e olha de cima, procurando de OVER_STEP em OVER_STEP (rad).
const BEHIND_ROOM := 1.7
const OVER_STEP := 0.2
const OVER_MAX_PITCH := -1.35
const OVER_SPEED := 12.0
## A câmera chega perto na hora (nunca atravessa a parede) e se afasta de novo devagar.
const BEHIND_BACK_OFF_SPEED := 5.0
## Coisa mais fina que isto para cada lado (m; poste, galho, cano) não puxa a câmera.
const THIN := 0.3

var _focus := Vector3.ZERO
var _distance := GameConfig.CAMERA_DIST_MIN
var _trauma := 0.0
var _behind := false
var _yaw := 0.0
var _pitch := -0.3
var _behind_player: Player
## Analógico direito: giro suavizado, tempo no fundo, tempo parado e a volta para trás do herói (R3).
var _look := Vector2.ZERO
var _look_full := 0.0
var _look_idle := 0.0
var _look_follow := 0.0
var _resetting := false
## Inclinação a mais para olhar por cima de uma parede (rad, negativa) e distância até o herói.
var _over := 0.0
var _reach := GameConfig.BEHIND_DISTANCE
## Ouvido do som 3D: no chão, no meio do grupo (de cima) ou na câmera (atrás do herói).
var _listener: AudioListener3D


## Tremida de câmera (0..1). Golpes fortes e dano recebido chamam pelo grupo "shared_camera".
func shake(strength: float) -> void:
	_trauma = minf(_trauma + strength, 1.0)


func _ready() -> void:
	add_to_group("shared_camera")
	_listener = AudioListener3D.new()
	_listener.top_level = true
	add_child(_listener)
	_listener.make_current()
	InputService.aim_projector = project_to_ground
	fov = GameConfig.CAMERA_FOV
	rotation_degrees = Vector3(GameConfig.CAMERA_PITCH_DEG, GameConfig.CAMERA_YAW_DEG, 0.0)
	_apply()


func _process(delta: float) -> void:
	if _behind:
		_update_mouse_capture()
	_trauma = maxf(_trauma - SHAKE_DECAY * delta, 0.0)
	var amount := _trauma * _trauma * SHAKE_MAX_OFFSET
	h_offset = randf_range(-amount, amount)
	v_offset = randf_range(-amount, amount)


func _physics_process(delta: float) -> void:
	var players := _players()
	if players.is_empty():
		return
	var local := players.filter(func(p: Player) -> bool: return p.is_local())
	var want_behind: bool = Settings.camera_mode == "behind" and local.size() == 1
	if want_behind != _behind or (want_behind and local[0] != _behind_player):
		_set_behind(want_behind, local[0] if want_behind else null)
	if _behind:
		_follow_behind(delta)
		return

	var center := Vector3.ZERO
	for player in players:
		center += _framing_point(player, delta)
	center /= players.size()

	# Quanto o grupo se espalha no chão (pular não afasta a câmera).
	var spread := 0.0
	for player in players:
		var offset := player.global_position - center
		spread = maxf(spread, Vector2(offset.x, offset.z).length())
	var t := clampf(spread * 2.0 / GameConfig.CAMERA_SPREAD_FOR_MAX, 0.0, 1.0)
	var target_distance := lerpf(GameConfig.CAMERA_DIST_MIN, GameConfig.CAMERA_DIST_MAX, t)

	# Grupo foi teleportado (entrada de masmorra): corta direto, sem atravessar o mapa.
	if _focus.distance_to(center) > SNAP_DISTANCE:
		_focus = center
		reset_physics_interpolation()
	_focus = _focus.lerp(center, 1.0 - exp(-GameConfig.CAMERA_FOLLOW_SPEED * delta))
	_distance = lerpf(_distance, target_distance, 1.0 - exp(-GameConfig.CAMERA_ZOOM_SPEED * delta))
	_apply()


## Altura que a câmera de cima usa para cada jogador: no ar ela fica na altura de onde ele saiu (o
## pulo aparece subindo na tela, em vez da câmera subir junto) e só desce se ele cair abaixo dela;
## no chão sobe devagar (degrau, telhado) e desce rápido (cair de um muro). Herói de outra tela
## sem o estado do ar: só a subida lenta.
const FRAMING_RISE_SPEED := 1.2
const FRAMING_FALL_SPEED := 12.0
var _framing_y := {}  # id do jogador -> altura


func _framing_point(player: Player, delta: float) -> Vector3:
	var pos := player.global_position
	var key := player.get_instance_id()
	# Jogadores que saíram não ficam acumulando.
	if _framing_y.size() > 8 and not _framing_y.has(key):
		_framing_y.clear()
	var current: float = _framing_y.get(key, pos.y)
	if absf(pos.y - current) > SNAP_DISTANCE:
		current = pos.y
	var target := minf(pos.y, current) if player.is_airborne() else pos.y
	var speed := FRAMING_RISE_SPEED if target > current else FRAMING_FALL_SPEED
	current = lerpf(current, target, 1.0 - exp(-speed * delta))
	_framing_y[key] = current
	return Vector3(pos.x, current, pos.z)


func _exit_tree() -> void:
	if InputService.aim_projector == Callable(self, "project_to_ground"):
		InputService.aim_projector = Callable()
	_set_behind(false, null)


## Atrás do herói

func is_behind() -> bool:
	return _behind


func _set_behind(on: bool, player: Player) -> void:
	_behind = on
	_behind_player = player
	InputService.behind_view = on
	if on:
		# Começa atrás de onde o herói está olhando.
		var facing: Vector3 = player.get("_facing")
		_yaw = atan2(-facing.x, -facing.z) if facing.length_squared() > 0.01 else 0.0
		_pitch = -0.3
		fov = GameConfig.BEHIND_FOV
		reset_physics_interpolation()
	else:
		fov = GameConfig.CAMERA_FOV
		rotation_degrees = Vector3(GameConfig.CAMERA_PITCH_DEG, GameConfig.CAMERA_YAW_DEG, 0.0)
		InputService.view_yaw_deg = GameConfig.CAMERA_YAW_DEG
		if is_inside_tree():
			_apply()
			reset_physics_interpolation()
	_update_mouse_capture()


func _follow_behind(delta: float) -> void:
	if not is_instance_valid(_behind_player):
		return
	var slot := _behind_player.slot
	# Analógico direito gira a câmera (o mouse gira em _unhandled_input).
	if InputService.device_of(slot) >= 0:
		_look_with_stick(slot, delta)
	var target := _behind_player.global_position + Vector3.UP * GameConfig.BEHIND_HEIGHT
	# A distância já é a do ângulo para onde ela está indo: enquanto sobe, passa por cima da
	# quina em vez de entrar no corpo dele.
	var goal := _room_above(target)
	_over = lerpf(_over, goal, 1.0 - exp(-OVER_SPEED * delta))
	var room := _free_along(target, _behind_arm(Basis.from_euler(Vector3(_pitch + goal, _yaw, 0.0))))
	var look := Basis.from_euler(Vector3(_pitch + _over, _yaw, 0.0))
	var arm := _behind_arm(look)
	_reach = minf(room, lerpf(_reach, room, 1.0 - exp(-BEHIND_BACK_OFF_SPEED * delta)))
	global_position = target + arm.normalized() * _reach
	global_basis = look
	_place_listener(global_position)
	InputService.view_yaw_deg = rad_to_deg(_yaw)
	InputService.view_forward = -Vector3(look.z.x, 0.0, look.z.z).normalized()
	InputService.view_pitch = _aim_pitch(look, target)
	InputService.set_aim_anchor(slot, _behind_player.global_position)


func _look_with_stick(slot: int, delta: float) -> void:
	var stick := InputService.look_stick(slot)
	_look = _look.lerp(stick, 1.0 - exp(-GameConfig.LOOK_SMOOTH * delta))
	if stick == Vector2.ZERO and _look.length() < 0.01:
		_look = Vector2.ZERO
	_look_full = _look_full + delta if stick.length() > 0.95 else 0.0
	if InputService.look_reset_pressed(slot):
		_resetting = true
	if stick != Vector2.ZERO:
		_look_idle = 0.0
		_resetting = false
	else:
		_look_idle += delta
	var speed := GameConfig.BEHIND_STICK_SPEED * Settings.pad_look_sensitivity * delta
	speed *= lerpf(1.0, GameConfig.LOOK_BOOST, clampf(_look_full / GameConfig.LOOK_BOOST_TIME, 0.0, 1.0))
	if InputService.aim_on_enemy:
		speed *= GameConfig.LOOK_ON_ENEMY
	var up := -1.0 if Settings.pad_invert_y else 1.0
	_turn(-_look.x * speed, -_look.y * speed * GameConfig.LOOK_PITCH_SHARE * up)
	if _resetting:
		var facing: Vector3 = _behind_player.get("_facing")
		var back := atan2(-facing.x, -facing.z)
		var ease_in := 1.0 - exp(-GameConfig.LOOK_RESET_SPEED * delta)
		_yaw = lerp_angle(_yaw, back, ease_in)
		_pitch = lerpf(_pitch, BEHIND_PITCH_LEVEL, ease_in)
		_resetting = absf(angle_difference(_yaw, back)) > 0.02
		return
	# Andando de lado sem mexer na câmera, ela acompanha a curva.
	var follow := 0.0
	if Settings.camera_follow and _look_idle > GameConfig.LOOK_FOLLOW_AFTER and not InputService.is_pressed(slot, InputService.Action.RANGED):
		follow = -InputService.get_move(slot).x * GameConfig.LOOK_FOLLOW_SPEED
	_look_follow = lerpf(_look_follow, follow, 1.0 - exp(-3.0 * delta))
	_turn(_look_follow * delta, 0.0)


## Do herói até onde a câmera fica, sem nada no caminho.
func _behind_arm(look: Basis) -> Vector3:
	return look.z * GameConfig.BEHIND_DISTANCE + look.x * GameConfig.BEHIND_SHOULDER


## Quanto (m) dá para afastar a câmera de `target` na direção de `arm` antes de uma parede.
func _free_along(target: Vector3, arm: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var across := arm.cross(Vector3.UP).normalized() * THIN
	var free := 0.0
	for side: Vector3 in [Vector3.ZERO, across, -across]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(target, target + arm + side, GameConfig.LAYER_SOLID))
		if hit.is_empty():
			return arm.length()
		free = maxf(free, target.distance_to(hit.position))
	return maxf(free - 0.25, 0.05)


## Quanto inclinar a mais para a câmera ter espaço (0 = já tem). Sem saída nem por cima, a
## inclinação que deixa mais longe.
func _room_above(target: Vector3) -> float:
	var best := 0.0
	var best_room := 0.0
	var pitch := _pitch
	while true:
		var room := _free_along(target, _behind_arm(Basis.from_euler(Vector3(pitch, _yaw, 0.0))))
		if room >= BEHIND_ROOM:
			return pitch - _pitch
		if room > best_room + 0.1:
			best_room = room
			best = pitch - _pitch
		if pitch <= OVER_MAX_PITCH:
			return best
		pitch = maxf(pitch - OVER_STEP, OVER_MAX_PITCH)
	return best


## Inclinação do tiro para acertar o que está no meio da tela: a câmera fica acima e atrás do
## herói, então copiar a inclinação dela fazia o tiro subir uns graus mesmo olhando reto.
## Acha o ponto que a mira cobre (parede, chão, criatura ou longe) e mede a inclinação a partir
## da altura de onde o tiro sai.
func _aim_pitch(look: Basis, _target: Vector3) -> float:
	var forward := -look.z
	var origin := global_position
	var far := origin + forward * AIM_DISTANCE
	var query := PhysicsRayQueryParameters3D.create(origin, far, GameConfig.LAYER_SOLID | GameConfig.LAYER_ENEMIES)
	query.exclude = [_behind_player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var point: Vector3 = hit.position if not hit.is_empty() else far
	var muzzle := _behind_player.global_position + Vector3.UP * SHOT_HEIGHT
	var offset := point - muzzle
	var flat := Vector2(offset.x, offset.z).length()
	# Mira em cima de criatura: a mira da tela fica vermelha.
	InputService.aim_on_enemy = not hit.is_empty() and hit.collider is Node and (hit.collider as Node).is_in_group("enemies")
	# Bem em cima do herói (mira colada nele): usa a inclinação e a frente da câmera mesmo.
	if flat < 1.0:
		InputService.view_aim = InputService.view_forward
		return _pitch - BEHIND_PITCH_LEVEL
	# A câmera fica do lado do ombro: o tiro sai do herói apontado para o ponto do meio da tela
	# (sem isso caía uns palmos para o lado da mira).
	InputService.view_aim = Vector3(offset.x, 0.0, offset.z).normalized()
	return atan2(offset.y, flat)


func _turn(yaw: float, pitch: float) -> void:
	_yaw = wrapf(_yaw + yaw, -PI, PI)
	_pitch = clampf(_pitch + pitch, GameConfig.BEHIND_PITCH_MIN, GameConfig.BEHIND_PITCH_MAX)


func _unhandled_input(event: InputEvent) -> void:
	if _behind and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var speed := GameConfig.BEHIND_MOUSE_SPEED * Settings.look_sensitivity
		_turn(-event.relative.x * speed, -event.relative.y * speed)


## Teclado e mouse atrás do herói: o mouse fica preso na janela (gira a câmera), e solta com
## qualquer menu aberto.
func _update_mouse_capture() -> void:
	var keyboard := _behind and is_instance_valid(_behind_player) and InputService.device_of(_behind_player.slot) == InputService.KEYBOARD
	var capture := keyboard and not InputService.screen_menu_open and not InputService.is_blocked(_behind_player.slot) \
			and DisplayServer.get_name() != "headless"
	var wanted := Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != wanted:
		Input.mouse_mode = wanted


## Ponto do chão (na altura `height`) embaixo de um ponto da tela. Usado pela mira do mouse.
func project_to_ground(screen_point: Vector2, height: float) -> Vector3:
	var origin := project_ray_origin(screen_point)
	var normal := project_ray_normal(screen_point)
	var hit: Variant = Plane(Vector3.UP, height).intersects_ray(origin, normal)
	return hit if hit != null else origin


func _apply() -> void:
	global_position = _focus + global_basis.z * _distance
	_place_listener(_focus + Vector3.UP * 1.5)


## Ouvido virado como a câmera (esquerda/direita do som batem com a tela).
func _place_listener(point: Vector3) -> void:
	if _listener:
		_listener.global_transform = Transform3D(global_basis, point)


## No online, cada máquina enquadra só os seus jogadores (a corda mantém o grupo junto).
## Se ainda não tem nenhum local, enquadra quem estiver na sala.
func _players() -> Array[Player]:
	var all: Array[Player] = []
	var local: Array[Player] = []
	if player_root:
		for child in player_root.get_children():
			if child is Player:
				all.append(child)
				if child.is_local():
					local.append(child)
	return local if not local.is_empty() else all
