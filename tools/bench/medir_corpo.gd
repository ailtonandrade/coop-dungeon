extends SceneTree
## Medidas do corpo na pose da malha (para modelar mochila e capacete): costas, peito e ombros por
## altura, e a cabeça medida pelo Headgear.
## Uso: godot --headless --path . -s tools/bench/medir_corpo.gd


func _process(_delta: float) -> bool:
	var shell: Script = load("res://items/outfit_shell.gd")
	var profile: Script = load("res://characters/rig_profile.gd")
	for body: String in ["Adventurer", "Woman"]:
		var model: Node = (load("res://core/characters.gd") as Script).build_model({"model": body, "look": {}})
		root.add_child(model)
		var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
		var rest: Array[Transform3D] = []
		for bone in skeleton.get_bone_count():
			rest.append(skeleton.get_bone_global_rest(bone))
		var pose: Array[Transform3D] = shell.bind_pose(skeleton, rest)
		print("CORPO ", body)
		for bone: String in ["Hips", "Abdomen", "Torso", "Chest", "Neck", "Head", "UpperArm.L", "UpperArm.R", "Shoulder.L"]:
			var index := skeleton.find_bone(bone)
			if index >= 0:
				print("  %s %s" % [bone, pose[index].origin])
		var points := PackedVector3Array()
		for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false, false):
			if mesh.mesh and mesh.skin and profile.body_part(mesh, skeleton) == "body":
				for surface in mesh.mesh.get_surface_count():
					for v: Vector3 in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
						points.append(mesh.transform * v)
		for k in 14:
			var y := 0.90 + k * 0.05
			var line := "  y %.2f" % y
			for x: float in [0.0, 0.08, 0.12, 0.16]:
				var low := INF
				var high := -INF
				for p in points:
					if absf(p.y - y) < 0.03 and absf(absf(p.x) - x) < 0.03:
						low = minf(low, p.z)
						high = maxf(high, p.z)
				line += " | x%.2f z %.3f..%.3f" % [x, low, high]
			print(line)
		for x: float in [0.0, 0.05, 0.08, 0.10, 0.12, 0.15]:
			var top := -INF
			var z := 0.0
			for p in points:
				if absf(absf(p.x) - x) < 0.02 and p.y > top:
					top = p.y
					z = p.z
			print("  ombro x%.2f topo %.3f z %.3f" % [x, top, z])
		var fit: Dictionary = (load("res://items/headgear.gd") as Script).measure(skeleton, pose)
		fit.erase("points")
		print("  cabeca ", fit)
	quit()
	return true
