extends "res://tools/bench/bench.gd"
## Herói de pé embaixo de cada lona: a cabeça passa? Raio do alto da cabeça até o pano (malha) e foto.


func _ready() -> void:
	super()
	hero.set_physics_process(false)
	shot_half = 260
	for spot: Array in [["bar", Vector3(50, 0, 18.5)], ["bar de lado", Vector3(49.2, 0, 18.75)]]:
		hero.teleport_to(spot[1])
		await get_tree().create_timer(3.0).timeout
		var head := bone("Head").origin.y + 0.28
		var lowest := INF
		for awning: Node3D in get_tree().root.find_children("Toldo_Bar", "", true, false):
			for part: MeshInstance3D in awning.find_children("*", "MeshInstance3D", true, false):
				lowest = minf(lowest, (part.global_transform * part.get_aabb()).position.y)
		print("LONA %s cabeça até %.2f, parte mais baixa da lona %.2f" % [spot[0], head, lowest])
		shoot()
	finish()
