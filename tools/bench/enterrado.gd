extends "res://tools/bench/bench.gd"
## Herói posto dentro de cada tipo de prédio: tem que sair sozinho. Rodar: ... run.gd -- enterrado


func _ready() -> void:
	super()
	await get_tree().physics_frame
	for path: String in ["cidade/casa_laranja_1", "cidade/casa_laranja_2", "cidade/casa_laranja_3", "downtown/building_small_1", "downtown/building_large_2"]:
		var piece := (load("res://world/prefabs/%s.tscn" % path) as PackedScene).instantiate() as Node3D
		piece.position = PLACE
		get_tree().root.add_child(piece)
		hero.teleport_to(PLACE + Vector3.UP * 0.2)
		await get_tree().create_timer(2.0).timeout
		print("ENTERRADO %s: saiu %.1f m, y %.2f, ainda dentro: %s" % [path, Combat.flat(hero.global_position - PLACE).length(), hero.global_position.y, hero._traversal._inside_solid()])
		piece.free()
	get_tree().quit()
