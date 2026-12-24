extends SceneTree
## Modo construtor (/editar) no controle, com botões de verdade: Back abre o catálogo, RB troca a
## categoria, direcional anda, A escolhe, X coloca, B desfaz; ◀ não abre o mapa do mundo.
## Rodar: godot --headless --fixed-fps 60 --path coop-dungeon -s tests/god_pad_test.gd
## Sem tipos do jogo aqui: o script de teste compila antes dos serviços globais existirem.

var _frames := 0
var _failed := false
var _god: Node
var _step := 0
var _placed_before := 0
var _was := -1


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 1:
		root.get_node("SaveService").use_test_storage("test_saves_god_pad")
		Engine.set_meta("auto_pick_character", true)
		Engine.set_meta("world_edits_to_save", true)
		root.get_node("NetService").world = {"id": "teste_god_pad", "name": "x"}
		change_scene_to_file("res://world/world.tscn")
	elif _frames == 40:
		_pad(JOY_BUTTON_X, true)
	elif _frames == 42:
		_pad(JOY_BUTTON_X, false)
		_check(root.get_node("InputService").device_of(0) == 0, "P1 está no controle")
		_god = get_first_node_in_group("god_mode")
		_god.start(0)
	elif _frames == 60:
		for i in _god._catalog.size():
			if String(_god._catalog[i].path).ends_with("/barreira.tscn"):
				_god.select_index(i)
	elif _frames >= 70 and _frames % 10 == 0:
		_run_step()
	elif _frames >= 70 and _frames % 10 == 3:
		for button: JoyButton in [JOY_BUTTON_BACK, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X]:
			_pad(button, false)
	return false


func _run_step() -> void:
	var window: Node = _god._window
	match _step:
		0:
			_pad(JOY_BUTTON_X, true)
		1:
			_check(_placed() == 1, "X coloca à frente (%d)" % _placed())
			_pad(JOY_BUTTON_B, true)
		2:
			_check(_placed() == 0, "B desfaz (%d)" % _placed())
			_was = _god._index
			_pad(JOY_BUTTON_DPAD_LEFT, true)
		3:
			_check(_god._index != _was and get_first_node_in_group("hud")._world_map == null, "◀ troca a peça e não abre o mapa")
			_pad(JOY_BUTTON_BACK, true)
		4:
			_check(window.visible and window._grid.has_focus(), "Back abre o catálogo, com o foco na grade")
			_check(not get_first_node_in_group("hud")._inventories.has(0), "e não abre o inventário")
			_was = window._categories.get_selected_items()[0]
			_pad(JOY_BUTTON_RIGHT_SHOULDER, true)
		5:
			_check(window._categories.get_selected_items()[0] == _was + 1, "RB vai para a próxima categoria")
			_was = window._grid.get_selected_items()[0]
			_pad(JOY_BUTTON_DPAD_RIGHT, true)
		6:
			_check(window._grid.get_selected_items()[0] == _was + 1, "direcional anda na grade")
			_was = window.shown()[window._grid.get_selected_items()[0]]
			_pad(JOY_BUTTON_A, true)
		7:
			_check(not window.visible and _god._index == _was, "A escolhe a peça marcada e fecha")
			_pad(JOY_BUTTON_BACK, true)
		8:
			_check(window.visible, "Back abre de novo")
			_pad(JOY_BUTTON_B, true)
		9:
			_check(not window.visible and not root.get_node("InputService").is_blocked(0), "B fecha e o herói volta a andar")
			print("CONSTRUTOR NO CONTROLE: " + ("FALHOU" if _failed else "OK"))
			quit(1 if _failed else 0)
	_step += 1


func _placed() -> int:
	return (root.get_node("NetService").world.get("placed", []) as Array).size()


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FALHOU ") + what)
	_failed = _failed or not ok


func _pad(button: int, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)
