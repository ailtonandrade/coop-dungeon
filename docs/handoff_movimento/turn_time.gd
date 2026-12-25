extends SceneTree
## Parado, aperta para trás: mede em quanto tempo o corpo vira (frente a menos de 20° do comando)
## e em quanto tempo já anda (>1 m/s) na nova direção. Uso: -- cam=behind|iso
var _f := 0
var _t0 := 0
var _mode := "behind"
var _p: Node
var _back := Vector3.ZERO
var _press := 0
var _turned := -1
var _moving := -1
func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("cam="): _mode = a.substr(4)
	root.get_node("SaveService").use_test_storage("test_saves_turn")
	Engine.set_meta("auto_pick_character", true)
	change_scene_to_file("res://world/world.tscn")
func _process(_d: float) -> bool:
	_f += 1
	if _f < 90: return false
	if _p == null:
		_p = get_first_node_in_group("players")
		return false
	if _t0 == 0:
		_t0 = _f
		root.get_node("Settings").set_choice("camera_mode", _mode)
		_p.teleport_to(Vector3(30, 0, 40))
		for e in get_nodes_in_group("enemies"):
			e.process_mode = Node.PROCESS_MODE_DISABLED
		_key(KEY_W, true)
		return false
	var f := _f - _t0
	if f == 40: _key(KEY_W, false)
	if f == 75:
		_back = -_p._facing
		_press = Engine.get_physics_frames()
		_key(KEY_S, true)
	if f > 75:
		var phys := Engine.get_physics_frames() - _press
		if _turned < 0 and _p._facing.dot(_back) > cos(deg_to_rad(20.0)): _turned = phys
		var v := Vector3(_p.velocity.x, 0, _p.velocity.z)
		if _moving < 0 and v.dot(_back) > 1.0: _moving = phys
		if f == 76: print("CLIPE ", _p._animator.current)
	if f == 180:
		_key(KEY_S, false)
		print("GIRO %s: virou em %.2f s, andando em %.2f s" % [_mode, _turned / 60.0, _moving / 60.0])
		quit()
	return false
func _key(k: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)
