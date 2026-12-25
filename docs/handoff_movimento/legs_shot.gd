extends SceneTree
## Fotos grandes do herói na câmera do jogo (parado e andando), para ver as pernas. Uso: -- cam=iso tag=x
var _f := 0
var _t0 := 0
var _mode := "iso"
var _tag := "l"
var _p: Node
func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("cam="): _mode = a.substr(4)
		elif a.begins_with("tag="): _tag = a.substr(4)
	root.get_node("SaveService").use_test_storage("test_saves_turn")
	Engine.set_meta("auto_pick_character", true)
	change_scene_to_file("res://world/world.tscn")
func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	var cam := root.get_viewport().get_camera_3d()
	var c := cam.unproject_position(_p.global_position + Vector3.UP * 0.9) * Vector2(img.get_size()) / root.get_visible_rect().size
	var half := 70
	var crop := img.get_region(Rect2i(clampi(int(c.x) - half, 0, img.get_width() - half * 2), clampi(int(c.y) - half, 0, img.get_height() - half * 2), half * 2, half * 2))
	crop.resize(420, 420, Image.INTERPOLATE_NEAREST)
	crop.save_png("C:/Users/t2s-ailton/AppData/Local/Temp/claude/s/712557917223/scratchpad/legs_%s_%s.png" % [_tag, name])
func _process(_d: float) -> bool:
	_f += 1
	if _f < 90: return false
	if _p == null:
		_p = get_first_node_in_group("players")
		return false
	if _t0 == 0:
		_t0 = _f
		root.get_node("Settings").set_choice("camera_mode", _mode)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("q="): root.get_node("Settings").set_choice("graphics", a.substr(2))
		_p.teleport_to(Vector3(30, 0, 40))
		for e in get_nodes_in_group("enemies"):
			e.process_mode = Node.PROCESS_MODE_DISABLED
		return false
	var f := _f - _t0
	if f == 40:
		_shot("parado")
		var sk: Skeleton3D = _p.find_child("Skeleton3D", true, false)
		for b in ["Hips", "UpperLeg.L", "LowerLeg.L", "Foot.L", "Head"]:
			print("OSSO %s %s" % [b, (sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b))).origin])
		var cam := root.get_viewport().get_camera_3d()
		for g in _p.find_children("*", "GeometryInstance3D", true, false):
			var gi := g as GeometryInstance3D
			print("PECA %s visivel=%s alcance=%.1f dist=%.1f aabb=%s" % [gi.name, gi.is_visible_in_tree(), gi.visibility_range_end, cam.global_position.distance_to(gi.global_position), gi.get_aabb().size])
		print("PE ", _p.global_position, " modelo ", _p.get_node("Model").position)
		var e := InputEventKey.new(); e.physical_keycode = KEY_W; e.keycode = KEY_W; e.pressed = true
		Input.parse_input_event(e)
	if f == 70: _shot("andando")
	if f == 75: quit()
	return false
