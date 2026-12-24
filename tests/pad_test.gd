extends SceneTree
## Controle do começo ao fim: menu principal, andar, câmera, pausa, inventário e painel do portão, com
## um segundo controle (aparelho 1) repetindo tudo, como faz o DS4Windows.
## Rodar: godot --headless --fixed-fps 60 --path coop-dungeon -s tests/pad_test.gd
## Com janela, `-- fotos` salva cada tela em user://pad_<nome>.png; `-- fotos iso` usa a câmera de cima.
## Sem tipos do jogo aqui: o script de teste compila antes dos serviços globais existirem.

var _failed := false
var _photos := false
var _input: Node
var _reader: GDScript


func _initialize() -> void:
	_photos = OS.get_cmdline_user_args().has("fotos")
	if _photos:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		DisplayServer.window_set_position(Vector2i(-3000, -3000))
	_run.call_deferred()


func _run() -> void:
	_input = root.get_node("InputService")
	_reader = load("res://core/pad_reader.gd")
	var settings := root.get_node("Settings")
	settings.read_only = true
	settings.camera_mode = "iso" if OS.get_cmdline_user_args().has("iso") else "behind"
	settings.pad_buttons = "auto"
	root.get_node("SaveService").use_test_storage("test_saves_pad" + "_".join(OS.get_cmdline_user_args()))
	_rules()
	_input._pads._copies = [1] as Array[int]
	await _main_menu()
	await _world()
	print("CONTROLE: " + ("FALHOU" if _failed else "OK"))
	quit(1 if _failed else 0)


func _rules() -> void:
	const SONY := "1356:2508"
	const XBOX := "1118:654"
	_check(_reader.copies_in({0: SONY, 1: XBOX}) == [1], "PS4 + Xbox virtual do DS4Windows: o virtual é cópia")
	_check(_reader.copies_in({0: XBOX}).is_empty() and _reader.copies_in({0: XBOX, 1: XBOX}).is_empty(), "só controles de Xbox: nenhum é cópia")
	_check(_reader.copies_in({0: SONY, 1: XBOX, 2: XBOX}) == [1], "PS4 com cópia e mais um de Xbox: só um é cópia")
	_check(_reader.copies_in({0: SONY, 1: XBOX}, {1: true}).is_empty(), "Xbox que provou ser de verdade volta a valer")
	var pads: RefCounted = _reader.new()
	pads._copies = [1] as Array[int]
	pads.note_press(0, 0, 1.0)
	pads.note_press(1, 0, 1.02)
	pads.check_copies(2.0)
	for i in 4:
		pads.note_press(1, 2, 3.0 + i)
	pads.check_copies(9.0)
	_check(pads.is_copy(1), "cópia confirmada continua cópia")
	pads = _reader.new()
	pads._copies = [1] as Array[int]
	pads.note_press(1, 0, 1.0)
	pads.note_press(1, 2, 2.0)
	_check(pads.check_copies(3.0), "dois toques sem par: é outro controle, passa a valer")
	var step: RefCounted = _reader.MenuStep.new()
	var moves := 0
	for value: float in [0.3, 0.6, 0.5, 0.56, 0.45, 0.58, 0.4, 0.2, 0.0]:
		moves += absi(step.read(Vector2(0, value), 0.016).y)
	_check(moves == 1, "analógico tremendo no limite anda uma casa só (%d)" % moves)
	moves = 0
	for i in 60:
		moves += absi(step.read(Vector2(0, 1), 1.0 / 60.0).y)
	_check(moves in [6, 7, 8], "segurando, repete no ritmo certo (%d em 1 s)" % moves)
	_check(_reader.shape(Vector2(0.92, 0), 0.24, 0.9).x == 1.0, "controle que não chega a 1.0 vale o máximo")


func _main_menu() -> void:
	change_scene_to_file("res://ui/main_menu.tscn")
	await _wait(40)
	_press(JOY_BUTTON_DPAD_DOWN)
	await _wait(6)
	var first := root.gui_get_focus_owner()
	_check(first != null, "menu: o direcional marca um botão (%s)" % _name(first))
	await _photo("menu")
	var order := []
	for i in 3:
		order.append(_name(root.gui_get_focus_owner()))
		await _press_wait(JOY_BUTTON_DPAD_DOWN)
	var unique := {}
	for name: String in order:
		unique[name] = true
	_check(unique.size() == 3, "menu: um toque, uma casa, mesmo com a cópia tocando junto (%s)" % " > ".join(order))
	current_scene._show("settings")
	await _wait(8)
	var pages := current_scene.find_children("*", "VBoxContainer", true, false).filter(func(n: Node) -> bool: return n.has_method("focus_page"))[0] as Node
	var settings := root.get_node("Settings")
	var picker: OptionButton = pages._pages["Configurações"]._choices.minimap_mode
	picker.grab_focus()
	var before: String = settings.minimap_mode
	await _press_wait(JOY_BUTTON_DPAD_RIGHT)
	_check(settings.minimap_mode != before, "opções: ▶ troca a opção sem abrir a lista")
	await _press_wait(JOY_BUTTON_DPAD_LEFT)
	_check(settings.minimap_mode == before, "opções: ◀ volta, uma casa por toque")
	(pages._pages["Configurações"].find_children("*", "HSlider", true, false)[2] as Control).grab_focus()
	await _wait(6)
	await _photo("barra")
	picker = pages._pages["Configurações"]._choices.vsync
	picker.grab_focus()
	await _wait(4)
	_check((pages._scrolls["Configurações"] as Control).get_global_rect().grow(2).encloses(picker.get_global_rect()), "opções: a última linha rola para dentro da tela (%s em %s, tela %s)" % [picker.get_global_rect(), (pages._scrolls["Configurações"] as Control).get_global_rect(), root.get_visible_rect().size])
	await _photo("opcoes")
	await _press_wait(JOY_BUTTON_RIGHT_SHOULDER)
	_check(pages.current == "Voz", "opções: RB troca uma aba só (%s)" % pages.current)
	root.gui_release_focus()
	await _press_wait(JOY_BUTTON_DPAD_DOWN)
	_check(root.gui_get_focus_owner() != null, "opções: sem nada marcado, o direcional marca de novo")
	await _press_wait(JOY_BUTTON_B)
	_check(current_scene._screens.main.visible, "opções: B volta ao menu")


func _world() -> void:
	Engine.set_meta("auto_pick_character", true)
	root.get_node("NetService").world = {"id": "teste_pad", "name": "x", "facts": {"diario_helena": true}}
	change_scene_to_file("res://world/world.tscn")
	await _wait(60)
	# Com o controle ligado de verdade o jogo já entra com ele; aí o Start abriria a pausa.
	if not _input.is_active(0):
		await _press_wait(JOY_BUTTON_START, 30)
	_check(_input.device_of(0) == 0, "jogo: quem joga é o controle original (%d)" % _input.device_of(0))
	_copy(JOY_BUTTON_X, true)
	_copy(JOY_BUTTON_X, false)
	await _wait(6)
	_check(_input.device_of(0) == 0 and _input.last_device == 0, "jogo: a cópia não rouba o herói nem a legenda")
	for enemy in get_nodes_in_group("enemies"):
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
	var hero: Node3D = get_nodes_in_group("players")[0]
	hero.teleport_to(Vector3(30, 0, 40))
	await _wait(20)
	# Com janela, a tela de carregamento segura os comandos até o mapa ficar pronto.
	for i in 4000:
		if not _input.is_blocked(0) and get_nodes_in_group("load_pending").is_empty():
			break
		await physics_frame
	await _wait(20)
	var walk := await _speed(hero, Vector2(0, 0.42))
	var mid := await _speed(hero, Vector2(0, 0.55))
	var trot := await _speed(hero, Vector2(0, 0.91))
	_check(absf(walk - 2.0) < 0.35 and absf(mid - walk) < 0.2, "andar: inclinado de leve anda num passo só (%.2f e %.2f m/s)" % [walk, mid])
	_check(absf(trot - 4.5) < 0.5, "andar: no fundo trota (%.2f m/s)" % trot)
	_stick(Vector2(0, -1), true)
	await _wait(30)
	var faced: Vector3 = hero._facing
	_stick(Vector2(0, 0.35), true)
	await _wait(2)
	_stick(Vector2.ZERO, true)
	await _wait(20)
	_check(faced.dot(hero._facing) > 0.98, "andar: soltar de uma vez não vira o herói")
	var at := hero.global_position
	await _press_wait(JOY_BUTTON_DPAD_RIGHT, 20)
	_check(hero.global_position.distance_to(at) < 0.05, "andar: o direcional não empurra o herói")
	await _camera(hero)
	await _pause_menu()
	await _inventory(hero)
	await _gate(hero)


func _camera(hero: Node3D) -> void:
	var camera := get_first_node_in_group("shared_camera")
	if not camera.is_behind():
		return
	var light := await _turn(camera, 0.3)
	var half := await _turn(camera, 0.55)
	var full := await _turn(camera, 1.0)
	_check(light > 0.02 and light < half * 0.45 and half < full * 0.6, "câmera: fina perto do centro, rápida no fundo (%.2f, %.2f, %.2f rad/s)" % [light, half, full])
	_event(0, JOY_BUTTON_RIGHT_STICK, true)
	await _wait(12)
	_event(0, JOY_BUTTON_RIGHT_STICK, false)
	await _wait(60)
	var ahead: Vector3 = _input.view_forward
	_check(ahead.dot(hero._facing) > 0.99, "câmera: R3 volta para trás do herói")


func _turn(camera: Node, amount: float) -> float:
	_right(amount)
	await _wait(15)
	var before: float = camera._yaw
	await _wait(12)
	var turned := absf(angle_difference(before, camera._yaw)) / 0.2
	_right(0.0)
	await _wait(12)
	return turned


func _pause_menu() -> void:
	var hud := get_first_node_in_group("hud")
	await _press_wait(JOY_BUTTON_START)
	_check(hud._pause.visible, "pausa: Start abre")
	await _photo("pausa")
	var first := _name(root.gui_get_focus_owner())
	await _press_wait(JOY_BUTTON_DPAD_DOWN)
	_check(_name(root.gui_get_focus_owner()) != first, "pausa: desce do %s para %s" % [first, _name(root.gui_get_focus_owner())])
	await _press_wait(JOY_BUTTON_RIGHT_SHOULDER)
	await _photo("pausa_opcoes")
	await _press_wait(JOY_BUTTON_RIGHT_SHOULDER)
	await _press_wait(JOY_BUTTON_RIGHT_SHOULDER)
	await _photo("pausa_controles")
	await _press_wait(JOY_BUTTON_B)
	_check(not hud._pause.visible, "pausa: B fecha")


func _inventory(hero: Node3D) -> void:
	var hud := get_first_node_in_group("hud")
	# Abre com o analógico inclinado: o cursor espera soltar.
	_stick(Vector2(0, 1), true)
	await _wait(6)
	await _press_wait(JOY_BUTTON_BACK)
	_check(hud._inventories.has(0), "inventário: Back abre (e um toque só não abre e fecha)")
	if not hud._inventories.has(0):
		return
	var panel: Node = hud._inventories[0]
	var start: int = panel._cursor
	await _wait(40)
	_check(panel._cursor == start, "inventário: vinha andando, o cursor não sai correndo")
	_stick(Vector2.ZERO, true)
	await _wait(4)
	_stick(Vector2(0.8, 0.7), true)
	await _wait(4)
	_check(panel._cursor == start + 1, "inventário: na diagonal anda uma casa, para o lado mais forte (%d)" % panel._cursor)
	_stick(Vector2.ZERO, true)
	await _wait(4)
	await _photo("inventario")
	await _press_wait(JOY_BUTTON_B)
	_check(not hud._inventories.has(0), "inventário: B fecha")


func _gate(hero: Node3D) -> void:
	var hud := get_first_node_in_group("hud")
	var gate := Node.new()
	gate.set_script(load("res://tests/pad_gate.gd"))
	root.add_child(gate)
	var lock: Node = load("res://ui/lock_panel.gd").new()
	hud._root.add_child(lock)
	hud._services[0] = lock
	lock.open_for(0, gate)
	await _wait(25)
	_check(lock._noted == "70-R-ALFA-9", "portão: a chave lida no caderno aparece anotada")
	for text: String in ["7D-R-ALFA-9", "70 r alfa 9", "7O-R-ALFA-9"]:
		_check(lock.normalize(text) == lock.normalize("70-R-ALFA-9"), "portão: \"%s\" vale" % text)
	_check(lock.normalize("71-R-ALFA-9") != lock.normalize("70-R-ALFA-9"), "portão: número errado não vale")
	await _press_wait(JOY_BUTTON_DPAD_DOWN)
	_check(lock._key_buttons[lock._cursor].text == "A", "portão: ▼ vai para a tecla de baixo (%s)" % lock._key_buttons[lock._cursor].text)
	await _press_wait(JOY_BUTTON_A)
	_check(lock._typed.text == "A", "portão: A digita uma letra só (%s)" % lock._typed.text)
	await _press_wait(JOY_BUTTON_DPAD_LEFT)
	_check(lock._key_buttons[lock._cursor].text == "J", "portão: ◀ na ponta dá a volta na linha")
	await _press_wait(JOY_BUTTON_X)
	_check(lock._typed.text.is_empty(), "portão: X apaga")
	await _photo("portao")
	await _press_wait(JOY_BUTTON_Y)
	_check(lock._typed.text == "70-R-ALFA-9" and lock._cursor == lock._key_buttons.find(lock._ok_button), "portão: Y preenche e marca o OK")
	await _press_wait(JOY_BUTTON_A)
	_check(lock._status.text.contains("ACEITA"), "portão: OK abre")
	hud._close_service(0)
	await _wait(4)


func _speed(hero: Node3D, stick: Vector2) -> float:
	hero.teleport_to(Vector3(30, 0, 40))
	_stick(stick, true)
	await _wait(35)
	var from := hero.global_position
	await _wait(20)
	var speed := from.distance_to(hero.global_position) * 3.0
	_stick(Vector2.ZERO, true)
	await _wait(15)
	return speed


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _name(node: Control) -> String:
	return "nada" if node == null else String(node.get("text")) if node is Button else node.get_class()


func _photo(name: String) -> void:
	if not _photos:
		return
	await _wait(6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://pad_%s%s.png" % ["iso_" if OS.get_cmdline_user_args().has("iso") else "", name])


## Aperta e solta no original e na cópia (um instante depois).
func _press(button: int) -> void:
	_event(0, button, true)
	_copy(button, true)
	await _wait(2)
	_event(0, button, false)
	_copy(button, false)


func _press_wait(button: int, frames := 6) -> void:
	await _press(button)
	await _wait(frames)


func _copy(button: int, down: bool) -> void:
	_event(1, button, down)


func _event(device: int, button: int, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)


func _stick(value: Vector2, _both: bool) -> void:
	for device in 2:
		_axis(device, JOY_AXIS_LEFT_X, value.x)
		_axis(device, JOY_AXIS_LEFT_Y, value.y)


func _right(x: float) -> void:
	for device in 2:
		_axis(device, JOY_AXIS_RIGHT_X, x)


func _axis(device: int, axis: int, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	_failed = _failed or not ok
