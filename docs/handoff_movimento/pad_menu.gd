extends SceneTree
## Menu principal e pausa só no controle (eventos de controle simulados, aparelho 0).
var _f := 0
var _shots := 0
func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.get_node("SaveService").use_test_storage("test_saves_pad")
	change_scene_to_file("res://ui/main_menu.tscn")
func _pad(b: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 0
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
func _focus() -> String:
	var c := root.gui_get_focus_owner()
	if c == null: return "<nada>"
	var t := ""
	if c is Button: t = (c as Button).text
	return "%s '%s'" % [c.get_class(), t]
func _shot(n: String) -> void:
	root.get_texture().get_image().save_png("C:/Users/t2s-ailton/AppData/Local/Temp/claude/s/712557917223/scratchpad/pad_%s.png" % n)
func _process(_d: float) -> bool:
	_f += 1
	if _f % 20 == 0: print("f", _f)
	match _f:
		60:
			# Desce no menu até "Configurações".
			for b in current_scene.find_children("*", "Button", true, false):
				if (b as Button).text.contains("Configura") and b.is_visible_in_tree(): (b as Button).grab_focus()
			print("1 foco: ", _focus())
		64:
			_pad(JOY_BUTTON_A)
		70:
			print("2 A abriu configurações? foco: ", _focus())
			_shot("menu_cfg")
		72: _pad(JOY_BUTTON_RIGHT_SHOULDER)
		78:
			print("3 RB -> foco: ", _focus())
			_shot("menu_voz")
		80: _pad(JOY_BUTTON_LEFT_SHOULDER)
		86:
			print("4 LB -> foco: ", _focus())
			_pad(JOY_BUTTON_A)
		92:
			var popups := root.find_children("*", "PopupMenu", true, false).filter(func(p): return p.visible)
			print("5 A na lista abriu menu? ", popups.size() > 0)
			_shot("menu_lista")
			_pad(JOY_BUTTON_B)
		98:
			var popups := root.find_children("*", "PopupMenu", true, false).filter(func(p): return p.visible)
			print("6 B fechou a lista? ", popups.is_empty(), " foco: ", _focus())
			_pad(JOY_BUTTON_B)
		104:
			print("7 B voltou ao principal? foco: ", _focus())
			Engine.set_meta("auto_pick_character", true)
			change_scene_to_file("res://world/world.tscn")
		200:
			# Pausa aberta pelo teclado (Esc); o resto no controle.
			current_scene.get_node("HUD")._toggle_pause()
		206:
			print("8 pausa: foco ", _focus())
			_pad(JOY_BUTTON_RIGHT_SHOULDER)
		212:
			print("9 RB: aba ", current_scene.get_node("HUD")._pause_pages.current, " foco ", _focus())
			_shot("pausa_cfg")
			_pad(JOY_BUTTON_A)
		218:
			var popups := root.find_children("*", "PopupMenu", true, false).filter(func(p): return p.visible)
			print("10 A na lista abriu? ", popups.size() > 0)
			_pad(JOY_BUTTON_B)
		224:
			_pad(JOY_BUTTON_B)
		230:
			print("11 B fechou a pausa? ", not current_scene.get_node("HUD")._pause.visible)
			quit()
	return false
