extends "res://tools/bench/bench.gd"
## Quem pesa quando um bloco entra na cena: cada peça entra sozinha e é cronometrada (soma por arquivo de cena).
## Rodar com janela: Godot --path . -s tools/bench/run.gd -- entrar qualidade=minima

const TerrainShape := preload("res://world/terrain.gd")


func _ready() -> void:
	super()
	await get_tree().create_timer(3.0).timeout
	var streamer := WorldStreamer.of(self)
	streamer.set_physics_process(false)
	var sums := {}
	for coords: Vector2i in streamer.world_map.chunks.keys().slice(0, 14):
		var chunk := (load(streamer.world_map.chunks[coords]) as PackedScene).instantiate() as Node3D
		chunk.position = Vector3(3000 + coords.x * 64, 0, coords.y * 64)
		TerrainShape.shape_chunk(chunk)
		var total := 0.0
		var holder := Node3D.new()
		holder.position = chunk.position
		streamer.add_child(holder)
		for part in _leaves(chunk):
			part.owner = null
			part.get_parent().remove_child(part)
			var start := Time.get_ticks_usec()
			holder.add_child(part)
			var ms := (Time.get_ticks_usec() - start) / 1000.0
			total += ms
			var key := part.scene_file_path.get_file() if part.scene_file_path else part.get_class() + (" " + (part.get_script() as Script).resource_path.get_file() if part.get_script() else "")
			var old: Array = sums.get(key, [0.0, 0, 0.0])
			sums[key] = [old[0] + ms, old[1] + 1, maxf(old[2], ms)]
		print("ENTRAR %s: %.0f ms" % [coords, total])
		await get_tree().process_frame
		holder.free()
		chunk.free()
	var keys := sums.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return sums[a][0] > sums[b][0])
	for key: String in keys.slice(0, 22):
		print("ENTRAR %-34s soma %.0f ms em %d, pior %.1f" % [key, sums[key][0], sums[key][1], sums[key][2]])
	get_tree().quit()


## Peças do bloco: desce pelas pastas (nós simples) até achar uma cena ou algo que não é pasta.
func _leaves(node: Node) -> Array[Node]:
	var found: Array[Node] = []
	for child in node.get_children():
		if child.scene_file_path.is_empty() and child.get_script() == null and child.get_class() in ["Node3D", "NavigationRegion3D"]:
			found.append_array(_leaves(child))
		else:
			found.append(child)
	return found
