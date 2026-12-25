extends SceneTree
var _f := 0
func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.get_node("SaveService").use_test_storage("test_saves_pad")
	Engine.set_meta("auto_pick_character", true)
	change_scene_to_file("res://world/world.tscn")
func _shot(n: String) -> void:
	root.get_texture().get_image().save_png("C:/Users/t2s-ailton/AppData/Local/Temp/claude/s/712557917223/scratchpad/pg_%s.png" % n)
func _process(_d: float) -> bool:
	_f += 1
	match _f:
		150:
			var j := InputEventJoypadMotion.new(); j.device = 0; j.axis = JOY_AXIS_LEFT_Y; j.axis_value = 0.9; Input.parse_input_event(j)
		154:
			var j := InputEventJoypadMotion.new(); j.device = 0; j.axis = JOY_AXIS_LEFT_Y; j.axis_value = 0.0; Input.parse_input_event(j)
		180:
			print("estilo jogador: ", root.get_node("InputService").prompt_style(0), " device ", root.get_node("InputService").device_of(0))
			_shot("hud_pad")
			var hud := current_scene.get_node("HUD")
			hud._toggle_pause()
			hud._pause_pages.show_page("Controles")
		186:
			_shot("controles_pad")
			var k := InputEventKey.new(); k.physical_keycode = KEY_DOWN; k.keycode = KEY_DOWN; k.pressed = true; Input.parse_input_event(k)
		192:
			_shot("controles_tecla")
			current_scene.get_node("HUD")._toggle_pause()
		200:
			_shot("hud_tecla")
			quit()
	return false
