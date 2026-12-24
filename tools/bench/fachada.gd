extends "res://tools/bench/bench.gd"
## Foto de cada prédio com a caixa de colisão medida contra a malha. Rodar com janela: ... run.gd -- fachada


func _ready() -> void:
	super()
	hero.set_physics_process(false)
	var streamer := WorldStreamer.of(self)
	streamer.set_physics_process(false)
	var camera := Camera3D.new()
	get_tree().root.add_child(camera)
	var n := 0
	for path: String in ["cidade/predio_esqueleto", "cidade/predio_rasgado", "cidade/galpao", "downtown/building_large_2", "downtown/building_medium_2_001", "downtown/building_small_1"]:
		var piece := (load("res://world/prefabs/%s.tscn" % path) as PackedScene).instantiate() as Node3D
		get_tree().root.add_child(piece)
		piece.global_position = Vector3(2000 + n * 100, 0, 0)
		var box := AABB()
		for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			var own := piece.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
			box = own if box.size == Vector3.ZERO else box.merge(own)
		var shape := piece.find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
		print("FACHADA %d %s malha %s a %s | colisão %s %s" % [n, path, box.position, box.end, shape.shape.get_class(), piece.global_transform.affine_inverse() * shape.global_transform * shape.shape.get_debug_mesh().get_aabb()])
		camera.current = true
		camera.global_position = piece.global_position + Vector3(box.size.x * 0.9 + 6, 9, box.size.z * 0.9 + 6)
		camera.look_at(piece.global_position + Vector3.UP * 3)
		await get_tree().create_timer(0.7).timeout
		get_viewport().get_texture().get_image().save_png("user://bench_fachada_%d.png" % n)
		n += 1
	get_tree().quit()
