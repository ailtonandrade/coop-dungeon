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


func _photos(camera: Camera3D) -> void:
	var seen := {}
	for spot: Vector2 in [Vector2(100, 60), Vector2(200, 40)]:
		hero.teleport_to(Vector3(spot.x, TerrainShape.height(spot.x, spot.y) + 0.2, spot.y))
		await get_tree().create_timer(3.0).timeout
		for found: Variant in get_tree().get_nodes_in_group("fade_occluders"):
			if not is_instance_valid(found):
				continue
			var piece := found as FadeOccluder
			var file := piece.scene_file_path.get_file()
			if not is_instance_valid(piece) or seen.has(file) or not (file.begins_with("building") or file.begins_with("predio")) or seen.size() >= 5:
				continue
			seen[file] = true
			var away := Combat.flat(camera.global_position - hero.global_position).normalized()
			var at := piece.global_position - away * 8.5
			hero.teleport_to(Vector3(at.x, TerrainShape.height(at.x, at.z) + 0.2, at.z))
			await get_tree().create_timer(2.5).timeout
			get_viewport().get_texture().get_image().save_png("user://bench_atras_%d.png" % seen.size())
			print("ATRAS foto %d: %s sumiu %.2f" % [seen.size(), file, piece._current])
