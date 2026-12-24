extends "res://tools/bench/bench.gd"
## Na câmera isométrica, o que esconde o herói tem que ficar transparente. Varre o mapa de 3 em 3 m, vê o que
## fica entre o corpo e a câmera e lista o que não some; com janela, fotografa o herói atrás de prédios.
## Rodar: Godot --headless --path . -s tools/bench/run.gd -- atras   (ou com janela, para as fotos)

const TerrainShape := preload("res://world/terrain.gd")


func _ready() -> void:
	options["cam"] = "iso"
	super()
	await get_tree().create_timer(2.0).timeout
	var streamer := WorldStreamer.of(self)
	var camera := get_viewport().get_camera_3d()
	print("ATRAS câmera: modo %s, afastada %s" % [Settings.get("camera_mode"), camera.global_position - hero.global_position])
	var away := camera.global_position - hero.global_position
	if DisplayServer.get_name() == "headless":
		await _scan(streamer, away)
	else:
		await _photos(camera)
	get_tree().quit()


func _scan(streamer: WorldStreamer, away: Vector3) -> void:
	hero.set_physics_process(false)
	streamer.set_physics_process(false)
	for coords: Vector2i in streamer.world_map.chunks:
		streamer._load_sync("%d,%d" % [coords.x, coords.y])
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := hero.get_world_3d().direct_space_state
	var bad := {}
	var hidden := 0
	var spots := 0
	for coords: Vector2i in streamer.world_map.chunks:
		var origin := streamer.world_map.chunk_origin(coords)
		for i in 21:
			for j in 21:
				var x := origin.x + i * 3.0 + 1.5
				var z := origin.z + j * 3.0 + 1.5
				var foot := Vector3(x, TerrainShape.height(x, z) + 0.2, z)
				var room := PhysicsShapeQueryParameters3D.new()
				var ball := SphereShape3D.new()
				ball.radius = 0.35
				room.shape = ball
				room.transform.origin = foot + Vector3.UP * 1.1
				room.collision_mask = GameConfig.LAYER_SOLID
				if not space.intersect_shape(room, 1).is_empty():
					continue
				spots += 1
				var from := foot + Vector3.UP * 1.6
				var exclude: Array[RID] = []
				for k in 8:
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, foot + away, GameConfig.LAYER_WORLD | GameConfig.LAYER_OCCLUDER, exclude))
					if hit.is_empty():
						break
					exclude.append(hit.rid)
					var node: Node = hit.collider
					while node and not node is FadeOccluder:
						node = node.get_parent()
					hidden += 1
					if node == null:
						var piece: Node = hit.collider
						while piece.scene_file_path.is_empty() and piece.get_parent() and not piece.get_parent().name.begins_with("Chunk_"):
							piece = piece.get_parent()
						var key := piece.scene_file_path.get_file() if piece.scene_file_path else str(piece.get_path())
						bad[key] = int(bad.get(key, 0)) + 1
	print("ATRAS %d lugares, %d vezes algo na frente do rosto, %d sem transparência: %s" % [spots, hidden, bad.values().reduce(func(a: int, b: int) -> int: return a + b, 0), bad])


## Herói atrás e dentro de cada tipo de construção, com caixas vermelhas guardadas dentro: de fora só ele
## aparece; dentro, o que está lá também.
func _photos(camera: Camera3D) -> void:
	for piece: Node3D in get_tree().get_nodes_in_group("fade_occluders"):
		piece.get_parent().process_mode = Node.PROCESS_MODE_INHERIT
	var away := Combat.flat(camera.global_position - hero.global_position).normalized()
	var place := Vector3(30, 0, 34)
	var n := 0
	# [peça, onde fica o herói lá dentro (vazio = não se entra)]
	for case: Array in [["downtown/building_small_1", null], ["cidade/casa_laranja_1", null], ["cidade/galpao", Vector3(0, 0.1, 0)], ["cidade/predio_esqueleto", Vector3(3, 0.2, -2)], ["cidade/predio_rasgado", Vector3(5, 0.3, 4)], ["casa_grande", Vector3(0, 0.2, 0)]]:
		var chunk := Node3D.new()
		var piece := (load("res://world/prefabs/%s.tscn" % case[0]) as PackedScene).instantiate() as Node3D
		chunk.add_child(piece)
		FadeOccluder.equip(chunk)
		for spot: Vector3 in [Vector3(1.5, 0.6, 0.5), Vector3(-1.5, 0.6, -1)]:
			var box := MeshInstance3D.new()
			box.mesh = BoxMesh.new()
			var red := StandardMaterial3D.new()
			red.albedo_color = Color.RED
			red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			box.material_override = red
			box.position = spot
			box.add_to_group("containers")
			var inner := MeshInstance3D.new()
			inner.mesh = box.mesh
			inner.material_override = red
			box.mesh = null
			box.add_child(inner)
			chunk.add_child(box)
		chunk.position = place
		get_tree().current_scene.add_child(chunk)
		for inside: bool in [false, true]:
			if inside and case[1] == null:
				continue
			hero.teleport_to(place + (case[1] as Vector3) if inside else place - away * float({"cidade/galpao": 12.5, "casa_grande": 5.8}.get(case[0], 9.5)) + Vector3.UP * 0.2)
			await get_tree().create_timer(2.0).timeout
			n += 1
			get_viewport().get_texture().get_image().save_png("user://bench_atras_%d.png" % n)
			print("ATRAS foto %d: %s %s, sumiu %.2f, fantasma %d" % [n, case[0], "dentro" if inside else "atrás", piece.get("_current") if piece is FadeOccluder else -1.0, camera.find_children("*", "", true, false).map(func(c: Node) -> int: return (c.get("_ghosts") as Dictionary).size() if c is CameraOcclusion else 0).max()])
			if n == 1:
				var eye := camera.find_children("*", "", true, false).filter(func(c: Node) -> bool: return c is CameraOcclusion)[0] as CameraOcclusion
				# Alterna para o aquecimento do PC não pesar só de um lado.
				var spent := {true: 0, false: 0}
				for turn in 6:
					var on := turn % 2 == 0
					eye.set_process(on)
					if not on:
						for player: Player in eye._ghosts:
							eye._ghost_meshes(player, null, null)
					await get_tree().create_timer(0.5).timeout
					var start := Time.get_ticks_usec()
					for k in 90:
						await get_tree().process_frame
					spent[on] += Time.get_ticks_usec() - start
				eye.set_process(true)
				print("ATRAS quadro com o herói aparecendo %.1f ms, sem %.1f ms" % [spent[true] / 270000.0, spent[false] / 270000.0])
		chunk.free()
