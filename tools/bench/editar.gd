extends "res://tools/bench/bench.gd"
## Ferramenta /editar com teclas de verdade: liga, aponta uma peça, abre a ajuda e o catálogo, busca, escolhe,
## coloca e desfaz. Fotografa cada tela e mede o que trava (abrir, colocar, apagar). Grava em CÓPIA do
## arquivo do bloco. Rodar SEM --fixed-fps. Opções: tag= cam=behind|iso em=x,z,x2,z2 fotos=1 (espera as
## fotos do catálogo inteiro).

const COPY := "user://bench_editar.tscn"

var god: Node


func _ready() -> void:
	super()
	set_process(false)
	var n := String(options.get("em", "27,20,23,14")).split_floats(",")
	var spot := Vector3(n[0], 0.3, n[1])
	var way := (Vector3(n[2], 0, n[3]) - Vector3(n[0], 0, n[1])).normalized()
	hero.teleport_to(spot)
	hero._facing = way
	get_viewport().get_camera_3d().set("_yaw", atan2(-way.x, -way.z))
	await _wait(5.0)
	print("EDITAR janela em %s" % DisplayServer.window_get_position())
	await _frames("jogo, antes")
	god = get_tree().get_first_node_in_group("god_mode")
	# Isométrica: a peça vai onde o mouse está.
	if String(options.get("cam", "")) == "iso":
		god.test_mouse = Vector2(1140, 490)
	var streamer: Node = get_tree().get_first_node_in_group("world_streamer")
	for other: String in streamer.loaded_keys():
		var copy := "user://bench_editar_%s.tscn" % other.replace(",", "_")
		DirAccess.copy_absolute(ProjectSettings.globalize_path(streamer.scene_path_of(other)), ProjectSettings.globalize_path(copy))
		god.test_scene_paths[other] = copy
	_time("ligar", func() -> void: god.start(hero.slot))
	await _wait(1.5)
	await _frames("construindo")
	await _shot("1_mira")
	print("EDITAR apontada: %s" % god._context.text)
	_press(KEY_H)
	await _wait(0.4)
	await _shot("2_ajuda")
	_press(KEY_H)
	_time("abrir catálogo", func() -> void: _press(KEY_TAB))
	await _wait(0.4)
	print("EDITAR catálogo aberto: %s, %d peças" % [god._window.visible, god._catalog.size()])
	var from := Time.get_ticks_msec()
	if options.has("fotos"):
		god._window._show_category("Todas")
		while god._window._busy or not god._window._queue.is_empty():
			await get_tree().process_frame
		print("EDITAR fotos de tudo: %.1f s" % ((Time.get_ticks_msec() - from) / 1000.0))
	await _wait(3.0)
	await _shot("3_catalogo")
	for letter: String in "poste":
		_type(letter)
	await _wait(2.0)
	await _shot("4_busca")
	_press(KEY_ENTER)
	await _wait(0.6)
	print("EDITAR escolhida: %s, catálogo fechado: %s" % [god.current().name, not god._window.visible])
	await _shot("5_pronta")
	var placed := {}
	_time("colocar", func() -> void: placed.node = god.place_at(god._target))
	await _wait(0.5)
	await _shot("6_colocada")
	print("EDITAR aviso: %s" % god._status.text)
	_time("apagar", func() -> void: god.remove_node(placed.node))
	await _wait(0.2)
	_time("desfazer", func() -> void: _press(KEY_Z))
	await _wait(0.2)
	_time("desfazer 2", func() -> void: _press(KEY_Z))
	await _wait(0.3)
	print("EDITAR aviso: %s" % god._status.text)
	god.stop()
	for other: String in god.test_scene_paths:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(god.test_scene_paths[other]))
	await _wait(0.5)
	get_tree().quit()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _press(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		get_viewport().push_input(event)


func _type(letter: String) -> void:
	var event := InputEventKey.new()
	event.unicode = letter.unicode_at(0)
	event.keycode = OS.find_keycode_from_string(letter.to_upper())
	event.physical_keycode = event.keycode
	event.pressed = true
	get_viewport().push_input(event)


func _time(what: String, action: Callable) -> void:
	var start := Time.get_ticks_usec()
	action.call()
	print("EDITAR %s: %.0f ms" % [what, (Time.get_ticks_usec() - start) / 1000.0])


func _frames(what: String) -> void:
	var count := Engine.get_process_frames()
	var start := Time.get_ticks_usec()
	await _wait(2.0)
	print("EDITAR quadro %s: %.1f ms" % [what, (Time.get_ticks_usec() - start) / 1000.0 / maxi(Engine.get_process_frames() - count, 1)])


func _shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://bench_editar_%s_%s.png" % [options.get("tag", "x"), what])
