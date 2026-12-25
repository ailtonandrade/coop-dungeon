extends SceneTree
## Trancos dentro do próprio clipe (sem jogo): giro de osso com salto de velocidade > 30°.
const ClipPose := preload("res://characters/clip_pose.gd")
var _f := 0
func _initialize() -> void:
	root.get_node("SaveService").use_test_storage("test_saves_turn")
	Engine.set_meta("auto_pick_character", true)
	change_scene_to_file("res://world/world.tscn")
func _process(_d: float) -> bool:
	_f += 1
	if _f < 60: return false
	var p := get_first_node_in_group("players")
	if p == null: return false
	var sk: Skeleton3D = p.find_child("Skeleton3D", true, false)
	print("corpo esqueleto: ", sk.get_bone_count(), " ossos")
	for lib_path in ["res://assets/animations/mixamo_humanoid.res", "res://assets/animations/mixamo_humanoid_f.res"]:
		var lib := load(lib_path) as AnimationLibrary
		for name in ["Hang_ClimbUp", "Pulling_Up_To_Ledge", "Jump_Down_Low"]:
			var a := lib.get_animation(name)
			var prev := {}
			var prev_step := {}
			var out := []
			var t := 0.0
			while t <= a.length:
				var g := ClipPose.globals_at(sk, a, t)
				for b in ["Foot.L", "Foot.R", "UpperLeg.L", "UpperLeg.R", "UpperArm.L", "LowerArm.L"]:
					var q := g[sk.find_bone(b)].basis.get_rotation_quaternion()
					if prev.has(b):
						var st: Quaternion = q * (prev[b] as Quaternion).inverse()
						if prev_step.has(b):
							var d := rad_to_deg((st * (prev_step[b] as Quaternion).inverse()).get_angle())
							if d > 180.0: d = 360.0 - d
							if d > 30.0: out.append("%s t%.2f %.0f°" % [b, t, d])
						prev_step[b] = st
					prev[b] = q
				t += 1.0 / 60.0
			print(lib_path.get_file(), " ", name, ": ", out.size(), " trancos ", out.slice(0, 8))
	quit()
	return false
