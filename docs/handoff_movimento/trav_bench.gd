extends SceneTree
## Banco de travessia: sobe na picape, desce de volta pelo lado de onde veio e já volta correndo
## para subir de novo (o caso do vídeo). Mede a cada quadro o tranco de pose (maior giro de um
## osso entre um quadro e o outro, no espaço do corpo) e o salto da bacia fora do caminho da
## cápsula; registra estado e clipe; tira fotos pela câmera do jogo.
## Uso: -- cam=behind|iso tag=x [down=off|back]
var _f := 0
var _t0 := 0
var _tag := "b"
var _mode := "behind"
var _p: Node
var _sk: Skeleton3D
var _car: Node3D
var _dir := Vector3.FORWARD
var _phase := "chega"
var _phase_f := 0
var _shots: Array[Image] = []
var _prev_rot := {}
var _prev_step := {}
var _prev_move := Vector3.INF
var _prev_hips := Vector3.INF
var _prev_body := Vector3.INF
var _pops: Array = []
var _climbs := 0
var _log: Array[String] = []
var _held := {}
var _wall := 0.0
const BONES := ["Hips", "Spine", "Chest", "Neck", "Head", "UpperArm.L", "UpperArm.R", "LowerArm.L", "LowerArm.R", "UpperLeg.L", "UpperLeg.R", "LowerLeg.L", "LowerLeg.R", "Foot.L", "Foot.R"]


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	if "ikdbg" in OS.get_cmdline_user_args(): Engine.set_meta("ikdbg", true)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("cam="): _mode = a.substr(4)
		elif a.begins_with("tag="): _tag = a.substr(4)
		elif a.begins_with("muro="): _wall = float(a.substr(5))
	root.get_node("SaveService").use_test_storage("test_saves_turn")
	Engine.set_meta("auto_pick_character", true)
	change_scene_to_file("res://world/world.tscn")


func _go(phase: String) -> void:
	_phase = phase
	_phase_f = _f
	_log.append("f%d -> %s" % [_f - _t0, phase])


func _process(_d: float) -> bool:
	_f += 1
	if _f < 90:
		return false
	if _p == null:
		_p = get_first_node_in_group("players")
		return false
	if _t0 == 0:
		for e in get_nodes_in_group("enemies"):
			e.process_mode = Node.PROCESS_MODE_DISABLED
			e.visible = false
		_t0 = _f
		root.get_node("Settings").set_choice("camera_mode", _mode)
		_p.teleport_to(Vector3(30, 0, 40))
		for sp in get_nodes_in_group("wave_spawner"):
			sp.process_mode = Node.PROCESS_MODE_DISABLED
		_sk = _p.find_child("Skeleton3D", true, false)
		_sk.skeleton_updated.connect(_sample)
		_key(KEY_W, true)
		return false
	var f := _f - _t0
	var flat := Vector3(_p.velocity.x, 0, _p.velocity.z)
	if f == 20:
		# Para onde W leva nesta câmera: a picape vai 4 m à frente, de traseira para o herói.
		_dir = flat.normalized() if flat.length() > 0.5 else Vector3.FORWARD
		if _wall > 0.0:
			var box := CSGBox3D.new()
			box.size = Vector3(3.0, _wall, 2.0)
			box.use_collision = true
			box.collision_layer = GameConfig.LAYER_SOLID
			_car = Node3D.new()
			current_scene.add_child(_car)
			_car.add_child(box)
			box.position = Vector3(0, _wall * 0.5, 0)
		else:
			_car = (load("res://world/prefabs/zombie/vehicle_pickup.tscn") as PackedScene).instantiate()
			current_scene.add_child(_car)
		_car.rotation.y = atan2(-_dir.x, -_dir.z)
		_car.global_position = _p.global_position + _dir * 4.0
		_car.global_position.y = 0.0
		print("CAMERA modo=", root.get_node("Settings").camera_mode, " dir=", _dir)
	if false:
		var r = _p._traversal._runner
		print("DBG f%d %s st%d y%.2f pos%s t%s move%s anim %s floor%s" % [f, _phase, _p.state, _p.global_position.y, _p.global_position, (snappedf(r._time, 0.01) if r else -1), (r.move.id if r else "-"), _p._animator.current, _p.is_on_floor()])
	match _phase:
		"chega", "volta":
			# Encostou na traseira: pula e escala.
			if f > 24:
				_key(KEY_SPACE, flat.length() < 0.6 and (_f - _phase_f) % 16 < 3)
			if _p.state == 3:
				_climbs += 1
				_key(KEY_SPACE, false)
				_go("subindo%d" % _climbs)
		"subindo1", "subindo2":
			if _p.state == 0 and _p.is_on_floor():
				_key(KEY_W, false)
				_go("em_cima%d" % _climbs)
		"em_cima1":
			if _f - _phase_f == 12:
				# Desce por onde veio: vira e anda para fora da traseira.
				_key(KEY_S, true)
				_go("descendo")
		"descendo":
			if _p.state == 0 and _p.is_on_floor() and _p.global_position.y < 0.3 and _f - _phase_f > 10:
				# Mal pousou: solta S e já volta para o carro.
				_key(KEY_S, false)
				_key(KEY_W, true)
				_go("volta")
		"em_cima2":
			if _f - _phase_f == 20:
				_finish()
	if f > 30 and f % 2 == 0 and _phase != "chega" and _shots.size() < 96:
		var img := root.get_texture().get_image()
		var cam := root.get_viewport().get_camera_3d()
		var c := cam.unproject_position(_p.global_position + Vector3.UP * 0.9) * Vector2(img.get_size()) / root.get_visible_rect().size
		var half := 150
		var x := clampi(int(c.x) - half, 0, img.get_width() - half * 2)
		var y := clampi(int(c.y) - half, 0, img.get_height() - half * 2)
		var crop := img.get_region(Rect2i(x, y, half * 2, half * 2))
		crop.resize(160, 160)
		_shots.append(crop)
	if f > 900:
		_log.append("TEMPO ESGOTADO na fase %s" % _phase)
		_finish()
	return false


func _sample() -> void:
	if _f == _t0 + 25:
		print("TELA img=", root.get_texture().get_size(), " vis=", root.get_visible_rect().size)
	if _t0 == 0 or _phase == "chega" and _climbs == 0 and _p.state != 3:
		_prev_rot.clear()
		_prev_step.clear()
		return
	var worst := 0.0
	var worst_bone := ""
	for b: String in BONES:
		var i := _sk.find_bone(b)
		if i == -1:
			continue
		var q := _sk.get_bone_global_pose(i).basis.get_rotation_quaternion()
		if _prev_rot.has(b):
			# Tranco = mudança brusca na velocidade de giro (o giro deste quadro contra o do anterior).
			var step := q * (_prev_rot[b] as Quaternion).inverse()
			if _prev_step.has(b):
				var deg := rad_to_deg((step * (_prev_step[b] as Quaternion).inverse()).get_angle())
				if deg > 180.0: deg = 360.0 - deg
				if deg > worst:
					worst = deg
					worst_bone = b
			_prev_step[b] = step
		_prev_rot[b] = q
	var hips := (_sk.global_transform * _sk.get_bone_global_pose(_sk.find_bone("Hips"))).origin
	var body: Vector3 = _p.global_position
	var slip := 0.0
	if _prev_hips != Vector3.INF:
		var moved := hips - _prev_hips
		if _prev_move != Vector3.INF:
			slip = (moved - _prev_move).length()
		_prev_move = moved
	_prev_hips = hips
	_prev_body = body
	var f := _f - _t0
	_pops.append([worst, f, worst_bone, _phase, String(_p._animator.current), slip])
	if Engine.has_meta("ikdbg"): print("POP f%d %s %.0f" % [Engine.get_physics_frames(), worst_bone, worst])
	if worst > 15.0 or slip > 0.05:
		_log.append("  TRANCO f%d %s: %s girou %.0f°, bacia pulou %.0fcm (clipe %s, estado %d, y=%.2f)" % [f, _phase, worst_bone, worst, slip * 100, _p._animator.current, _p.state, body.y])


func _finish() -> void:
	for k: int in _held.keys():
		_key(k, false)
	var big := _pops.filter(func(x: Array) -> bool: return x[0] > 15.0 or x[5] > 0.05)
	var worst := 0.0
	var worst_slip := 0.0
	for x: Array in _pops:
		worst = maxf(worst, x[0])
		worst_slip = maxf(worst_slip, x[5])
	for l in _log:
		print(l)
	print("RESUMO %s: subidas=%d trancos=%d pior giro=%.0f° pior bacia=%.0fcm quadros=%d fase final=%s" % [_tag, _climbs, big.size(), worst, worst_slip * 100, _pops.size(), _phase])
	for s in 2:
		var sheet := Image.create(160 * 12, 160 * 4, false, Image.FORMAT_RGBA8)
		for i in 48:
			var k := s * 48 + i
			if k >= _shots.size():
				break
			_shots[k].convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(_shots[k], Rect2i(0, 0, 160, 160), Vector2i((i % 12) * 160, (i / 12) * 160))
		sheet.save_png("C:/Users/t2s-ailton/AppData/Local/Temp/claude/s/712557917223/scratchpad/tb_%s_%d.png" % [_tag, s])
	quit()


func _key(k: int, down: bool) -> void:
	if bool(_held.get(k, false)) == down:
		return
	_held[k] = down
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = down
	Input.parse_input_event(e)
