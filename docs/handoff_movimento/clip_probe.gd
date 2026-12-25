extends SceneTree
## Lê cada clipe de travessia: duração, caminho da bacia e, a cada 0,1 s, onde estão palmas e pés
## em relação ao ponto de partida (m; frente = +Z do modelo, cima = +Y).
const ClipPose := preload("res://characters/clip_pose.gd")
var _f := 0
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("lib="): Engine.set_meta("lib", a.substr(4))
	root.get_node("SaveService").use_test_storage("test_saves_turn")
	Engine.set_meta("auto_pick_character", true)
	change_scene_to_file("res://world/world.tscn")
func _process(_d: float) -> bool:
	_f += 1
	if _f < 60:
		return false
	var p := get_first_node_in_group("players")
	if p == null:
		return false
	var sk: Skeleton3D = p.find_child("Skeleton3D", true, false)
	var scale := sk.global_basis.get_scale().x
	for lib_path in ["res://assets/animations/" + Engine.get_meta("lib", "mixamo") + "_humanoid.res"]:
		var lib := load(lib_path) as AnimationLibrary
		for name in Array(OS.get_cmdline_user_args()).filter(func(x: String) -> bool: return not x.begins_with("lib=")):
			if not lib.has_animation(name):
				print("SEM ", name)
				continue
			var a := lib.get_animation(name)
			var path: PackedVector3Array = a.get_meta("root_path", PackedVector3Array())
			var fps: float = a.get_meta("root_motion_fps", 30.0)
			print("== %s  %.2fs  caminho=%d  fim=%s" % [name, a.length, path.size(), (path[-1] * scale) if path.size() > 0 else Vector3.ZERO])
			var t := 0.0
			while t <= a.length + 0.001:
				var g := ClipPose.globals_at(sk, a, t)
				var i := mini(int(t * fps), path.size() - 1)
				var off: Vector3 = path[i] if i >= 0 else Vector3.ZERO
				var body0 := ClipPose.bone(sk, ClipPose.globals_at(sk, a, 0.0), "Body")
				var rel := func(v: Vector3) -> Vector3: return (v + off - body0) * scale
				var pl: Vector3 = rel.call(ClipPose.palm(sk, g, "L"))
				var pr: Vector3 = rel.call(ClipPose.palm(sk, g, "R"))
				var fl: Vector3 = rel.call(ClipPose.bone(sk, g, "Foot.L"))
				var fr: Vector3 = rel.call(ClipPose.bone(sk, g, "Foot.R"))
				var hb: Vector3 = rel.call(ClipPose.bone(sk, g, "Body"))
				var hips_b := g[sk.find_bone("Hips")].basis if sk.find_bone("Hips") != -1 else Basis()
				var fw := hips_b * Vector3.BACK
				var yaw := rad_to_deg(atan2(fw.x, fw.z))
				print("  yaw%+4.0f t%.1f bacia(%+.2f %+.2f) maoL(%+.2f %+.2f) maoR(%+.2f %+.2f) peL(%+.2f %+.2f) peR(%+.2f %+.2f)  [y z]" % [yaw, t, hb.y, hb.z, pl.y, pl.z, pr.y, pr.z, fl.y, fl.z, fr.y, fr.z])
				t += 0.1
	quit()
	return false
