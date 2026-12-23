extends SceneTree
## Teste da câmera atrás do herói (estilo GTA): liga com 1 jogador na tela, andar vai para a
## frente da câmera (e muda quando ela gira), atacar mira para a frente dela, e com o 2º
## jogador no sofá volta sozinha para a câmera de cima.
## Rodar: godot --headless --fixed-fps 60 --path coop-dungeon -s tests/camera_test.gd
## Atenção: cada passo é um quadro; dois passos no mesmo quadro fazem só o primeiro rodar.

const SECOND := 60

var _frames := 0
var _failed := false
var _start := Vector3.ZERO
var _cam_y := 0.0
var _floor_y := 0.0
var _saw_turn := false


func _process(_delta: float) -> bool:
	_frames += 1
	match _frames:
		1:
			root.get_node("SaveService").use_test_storage("test_saves_camera")
			# Sem tela de escolha nos testes: entra com o personagem da vaga.
			Engine.set_meta("auto_pick_character", true)
			root.get_node("Settings").camera_mode = "behind"
			change_scene_to_file("res://world/world.tscn")
		SECOND:
			_p1().teleport_to(Vector3(33, 0, 47))
		SECOND + 5:
			_check(_camera().is_behind(), "1 jogador na tela: câmera atrás do herói")
			_check(_camera().fov > 50.0, "campo de visão aberto (%.0f°)" % _camera().fov)
			_start = _p1().global_position
			_key(KEY_W, true)
		SECOND + 45:
			_key(KEY_W, false)
			var moved := (_p1().global_position - _start) * Vector3(1, 0, 1)
			var forward: Vector3 = root.get_node("InputService").view_forward
			_check(moved.length() > 2.0 and moved.normalized().dot(forward) > 0.95, "W anda para a frente da câmera (%.2f)" % moved.normalized().dot(forward))
			# Gira a câmera 90° para a esquerda: W passa a andar para a esquerda do que era.
			_camera()._turn(PI / 2.0, 0.0)
		SECOND + 50:
			_start = _p1().global_position
			_key(KEY_W, true)
		SECOND + 90:
			_key(KEY_W, false)
			var moved := ((_p1().global_position - _start) * Vector3(1, 0, 1)).normalized()
			var forward: Vector3 = root.get_node("InputService").view_forward
			_check(moved.dot(forward) > 0.95 and absf(moved.dot(Vector3(0, 0, -1))) < 0.2, "câmera girada: W segue a nova frente (%s)" % moved)
			var only_keyboard: Node = root.get_node("InputService")
			_check(only_keyboard.hint(only_keyboard.Action.PAUSE) == "Esc" and only_keyboard.hint(only_keyboard.Action.PICKUP) == "F", "só teclado: dica só com a tecla (Esc, F)")
			# Atacar: mira para a frente da câmera.
			_key(KEY_J, true)
		SECOND + 92:
			var aim: Vector2 = root.get_node("InputService").get_aim(_p1().slot)
			var forward: Vector3 = root.get_node("InputService").view_forward
			_check(aim.dot(Vector2(forward.x, forward.z)) > 0.99, "atacando, a mira é a frente da câmera")
			_key(KEY_J, false)
			# Câmera olhando reto para o horizonte: o tiro tem que sair reto (não uns graus para cima).
			_camera()._pitch = 0.0
		SECOND + 96:
			var pitch: float = root.get_node("InputService").view_pitch
			_check(absf(pitch) < 0.06, "olhando reto, o tiro sai reto (%.1f°)" % rad_to_deg(pitch))
			# O tiro sai do herói apontado para o que está no meio da tela (a mira), também na
			# horizontal (a câmera fica do lado do ombro).
			var cam: Camera3D = _camera()
			var input2: Node = root.get_node("InputService")
			var far: Vector3 = cam.global_position - cam.global_basis.z * 60.0
			var hit: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, far, 1 | 4 | 16))
			var point: Vector3 = hit.position if not hit.is_empty() else far
			var muzzle: Vector3 = _p1().global_position + Vector3.UP * 1.1
			var shot_dir: Vector3 = (input2.view_aim * cos(input2.view_pitch) + Vector3.UP * sin(input2.view_pitch)).normalized()
			var wanted: Vector3 = (point - muzzle).normalized()
			_check(rad_to_deg(shot_dir.angle_to(wanted)) < 1.5, "o tiro vai para o ponto da mira (erro %.2f°)" % rad_to_deg(shot_dir.angle_to(wanted)))
			var marks: Array = get_first_node_in_group("hud").find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n.get_script() == load("res://ui/crosshair.gd"))
			_check(marks.size() == 1 and marks[0].visible, "mira (círculo) no meio da tela na câmera atrás do herói")
			# Minimapa gira com a câmera: a frente da câmera fica pra cima no mapa.
			var minimap: Node = get_first_node_in_group("hud").find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n.get_script() == load("res://ui/minimap.gd"))[0]
			var up: Vector2 = minimap._direction_on_map(root.get_node("InputService").view_forward)
			_check(up.distance_to(Vector2(0, -1)) < 0.1, "minimapa: a frente da câmera atrás do herói fica pra cima (%s)" % up)
		SECOND + 100:
			_check(root.get_node("InputService").get_aim(_p1().slot) == Vector2.ZERO, "sem atacar, o herói olha para onde anda")
			root.get_node("InputService")._try_join(0)
		SECOND + 130:
			_check(get_nodes_in_group("players").size() == 2, "entrou o 2º jogador no sofá")
			var input: Node = root.get_node("InputService")
			_check(input.hint(input.Action.PAUSE) == "Start / Esc" and input.hint(input.Action.PICKUP) == "LB / F", "teclado e controle no sofá: dica com os dois")
			_check(input.button_name(input.Action.MELEE, 0) == "J" and input.button_name(input.Action.MELEE, 1) == "X", "cada cartão com o botão do seu aparelho (J no teclado, X no controle)")
			_check(not _camera().is_behind(), "com 2 na tela volta para a câmera de cima")
			_check(is_equal_approx(root.get_node("InputService").view_yaw_deg, 45.0), "andar volta a ser pela câmera de cima")
			var iso_map: Node = get_first_node_in_group("hud").find_children("*", "Control", true, false).filter(func(n: Node) -> bool: return n.get_script() == load("res://ui/minimap.gd"))[0]
			var iso_forward := Vector3(0, 0, -1).rotated(Vector3.UP, deg_to_rad(45.0))
			var iso_up: Vector2 = iso_map._direction_on_map(iso_forward)
			_check(iso_up.distance_to(Vector2(0, -1)) < 0.15, "minimapa: na isométrica, o pra cima da tela é o pra cima do mapa (%s)" % iso_up)
		SECOND + 200:
			# Pulo na câmera de cima com 2 no sofá (o combo do J lá de cima já acabou): a câmera
			# não sobe junto, senão o pulo some da tela.
			_cam_y = _camera().global_position.y
			_floor_y = _p1().global_position.y
			_key(KEY_SPACE, true)
		SECOND + 203:
			_key(KEY_SPACE, false)
		SECOND + 225:
			var rise: float = _p1().global_position.y - _floor_y
			var cam_rise: float = _camera().global_position.y - _cam_y
			_check(rise > 0.5, "câmera de cima, 2 no sofá: P1 pula (subiu %.2f m)" % rise)
			_check(cam_rise < 0.1, "a câmera de cima não sobe junto com o pulo (câmera %.2f m, herói %.2f m)" % [cam_rise, rise])
			# Meia-volta com um toquinho para o lado antes: correndo, toca o lado e logo puxa
			# para trás. O toque já gira o corpo uns 80°; mesmo assim tem que tocar a virada
			# (antes caía no giro comum, que patina).
			_key(KEY_W, true)
			_key(KEY_SHIFT, true)
		SECOND + 290:
			_key(KEY_W, false)
			_key(KEY_D, true)
		SECOND + 298:
			_key(KEY_D, false)
			_key(KEY_S, true)
		SECOND + 330:
			_key(KEY_S, false)
			_key(KEY_SHIFT, false)
			_check(_saw_turn, "toquinho para o lado e depois para trás: toca a meia-volta")
			root.get_node("Settings").camera_mode = "iso"
			print("CÂMERA: ", "FALHOU" if _failed else "OK")
			quit(1 if _failed else 0)
	if _frames > SECOND + 298 and _frames < SECOND + 330 and _p1() and _p1()._animator.current.begins_with("turn180"):
		_saw_turn = true
	return false


func _camera() -> Node:
	return get_first_node_in_group("shared_camera")


func _p1() -> Node3D:
	for p in get_nodes_in_group("players"):
		if p.index == 0:
			return p
	return null


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _check(ok: bool, text: String) -> void:
	print("  ", "ok  " if ok else "FALHOU", " ", text)
	if not ok:
		_failed = true
