extends SceneTree
var _f := 0
var _footer: Label
func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.get_node("SaveService").use_test_storage("test_saves_pad")
	change_scene_to_file("res://ui/main_menu.tscn")
func _ev(e: InputEvent) -> void:
	Input.parse_input_event(e)
func _footer_text() -> String:
	for l in current_scene.find_children("*", "Label", true, false):
		if (l as Label).text.contains("confirmar"): return (l as Label).text
	return "?"
func _shot(n: String) -> void:
	root.get_texture().get_image().save_png("C:/Users/t2s-ailton/AppData/Local/Temp/claude/s/712557917223/scratchpad/pr_%s.png" % n)
func _process(_d: float) -> bool:
	_f += 1
	var input := root.get_node("InputService")
	match _f:
		40:
			print("1 inicio: ", _footer_text())
			var e := InputEventJoypadButton.new(); e.device = 0; e.button_index = JOY_BUTTON_DPAD_DOWN; e.pressed = true; _ev(e)
		44:
			print("2 controle: ", _footer_text(), " estilo=", input.prompt_style())
			_shot("pad")
			var m := InputEventMouseButton.new(); m.button_index = MOUSE_BUTTON_LEFT; m.pressed = true; m.position = Vector2(1200, 100); _ev(m)
			var m2 := InputEventMouseButton.new(); m2.button_index = MOUSE_BUTTON_LEFT; m2.pressed = false; m2.position = Vector2(1200, 100); _ev(m2)
		48:
			print("3 mouse: ", _footer_text(), " estilo=", input.prompt_style())
			var j := InputEventJoypadMotion.new(); j.device = 0; j.axis = JOY_AXIS_LEFT_Y; j.axis_value = 0.9; _ev(j)
		52:
			print("4 analogico: ", _footer_text())
			var j := InputEventJoypadMotion.new(); j.device = 0; j.axis = JOY_AXIS_LEFT_Y; j.axis_value = 0.0; _ev(j)
			var k := InputEventKey.new(); k.physical_keycode = KEY_DOWN; k.keycode = KEY_DOWN; k.pressed = true; _ev(k)
		56:
			print("5 tecla: ", _footer_text())
			for t in ["A  confirmar      B  voltar      LB / RB  abas", "A pega/solta · Y equipa/abre/lê · X larga no chão · RB próxima tela · B volta · Back fecha", "START / ESC", "segure LB + RB", "Abre a porta · LB / F", "RT / LB zoom · ◀ ou B fecha"]:
				print("PS: ", input.pad_text(t, "playstation"))
			var g := (load("C:/Users/t2s-ailton/AppData/Local/Temp/claude/s/712557917223/scratchpad/glyph_draw.gd") as GDScript).new() as Control
			g.position = Vector2(20, 20); g.size = Vector2(700, 60)
			var bg := ColorRect.new(); bg.color = Color(0.1, 0.1, 0.12); bg.position = Vector2(10, 10); bg.size = Vector2(680, 80)
			current_scene.add_child(bg); current_scene.add_child(g)
		62:
			_shot("glyphs")
			quit()
	return false
