extends SceneTree
## Converte modelos do pacote de natureza (gltf/fbx) em .glb com texturas reduzidas.
## Args: <pasta_gltf> <pasta_fbx> <pasta_saida> <nome1,nome2,...>
const MAX_TEX := 512

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var gltf_dir: String = args[0]
	var fbx_dir: String = args[1]
	var out_dir: String = args[2]
	DirAccess.make_dir_recursive_absolute(out_dir)
	for name in args[3].split(","):
		var path := gltf_dir.path_join(name + ".gltf")
		var state: GLTFState
		var scene: Node
		if FileAccess.file_exists(path):
			var doc := GLTFDocument.new()
			state = GLTFState.new()
			if doc.append_from_file(path, state) != OK:
				print("falhou ", name); continue
			scene = doc.generate_scene(state)
		else:
			path = fbx_dir.path_join(name + ".fbx")
			var fdoc := FBXDocument.new()
			var fstate := FBXState.new()
			if fdoc.append_from_file(path, fstate) != OK:
				print("falhou ", name); continue
			scene = fdoc.generate_scene(fstate)
		var seen := {}
		for mesh_instance in scene.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (mesh_instance as MeshInstance3D).mesh
			for s in mesh.get_surface_count():
				var mat := mesh.surface_get_material(s) as BaseMaterial3D
				if mat == null or seen.has(mat):
					continue
				seen[mat] = true
				# FBX sem textura ligada: pelo nome do material (NormalTree_Bark -> NormalTree_Bark.jpg).
				if mat.albedo_texture == null:
					var tex_names := {"Rock": "Rocks.jpg", "Flowers": "Flowers.png"}
					var base: String = tex_names.get(mat.resource_name, "")
					for ext in [".png", ".jpg"]:
						if base.is_empty() and FileAccess.file_exists(gltf_dir.path_join(mat.resource_name + ext)):
							base = mat.resource_name + ext
					if not base.is_empty():
						var image := Image.load_from_file(gltf_dir.path_join(base))
						mat.albedo_texture = ImageTexture.create_from_image(image)
						mat.albedo_color = Color.WHITE
						if base.ends_with(".png") and image.detect_alpha() != Image.ALPHA_NONE:
							mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					var normal_path := gltf_dir.path_join(mat.resource_name + "_Normal.png")
					if FileAccess.file_exists(normal_path):
						mat.normal_enabled = true
						mat.normal_texture = ImageTexture.create_from_image(Image.load_from_file(normal_path))
				for slot in [BaseMaterial3D.TEXTURE_ALBEDO, BaseMaterial3D.TEXTURE_NORMAL]:
					var tex := mat.get_texture(slot)
					if tex == null:
						continue
					var img := tex.get_image()
					if img == null:
						continue
					if img.is_compressed():
						img.decompress()
					var w := img.get_width()
					if w > MAX_TEX:
						img.resize(MAX_TEX, int(img.get_height() * float(MAX_TEX) / w), Image.INTERPOLATE_LANCZOS)
					mat.set_texture(slot, ImageTexture.create_from_image(img))
				# Folhas e moitas: verde de poeira (o mundo é poluído), não limão.
				var lname := String(mat.resource_name).to_lower()
				if lname.contains("leaves") or lname.contains("bush") or lname.contains("grass"):
					mat.albedo_color = mat.albedo_color * Color(0.7, 0.78, 0.5)
								# Folhas: recorte por alfa (sem fila de transparência, sombra certa).
				if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					mat.alpha_scissor_threshold = 0.4
					mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var out := GLTFDocument.new()
		var out_state := GLTFState.new()
		out.append_from_scene(scene, out_state)
		var err := out.write_to_filesystem(out_state, out_dir.path_join(name + ".glb"))
		print(name, " -> ", error_string(err))
		scene.free()
	quit()
