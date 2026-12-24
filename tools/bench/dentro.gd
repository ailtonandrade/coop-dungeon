extends "res://tools/bench/bench.gd"
## Ninguém pode acabar dentro de prédio escalando: em volta de cada construção do mapa, do chão e de cada
## beirada, pergunta à escalada onde o herói pararia e vê se é lugar fechado que ele não alcançava.
## Compara com e sem a checagem do caminho. Rodar: Godot --headless --path . -s tools/bench/run.gd -- dentro

const LedgeFinder := preload("res://player/climb/ledge_finder.gd")
const PROFILE := preload("res://player/climb/default.tres")

var _space: PhysicsDirectSpaceState3D


func _ready() -> void:
	super()
	hero.set_physics_process(false)
	hero.global_position = Vector3(0, -50, 0)
	var streamer := WorldStreamer.of(self)
	streamer.set_physics_process(false)
	# Uma construção de cada tipo basta (a colisão é a mesma).
	var pieces := {}
	for coords: Vector2i in streamer.world_map.chunks:
		streamer._load_sync("%d,%d" % [coords.x, coords.y])
	for piece: Node3D in get_tree().get_nodes_in_group("fade_occluders"):
		if not pieces.has(piece.scene_file_path) and piece.scene_file_path:
			pieces[piece.scene_file_path] = piece
	await get_tree().physics_frame
	await get_tree().physics_frame
	_space = hero.get_world_3d().direct_space_state
	for path: String in pieces:
		if options.has("so") and not path.contains(String(options.so)):
			continue
		_around(pieces[path], path.get_file())
	get_tree().quit()


func _around(piece: Node3D, title: String) -> void:
	var box := AABB()
	for shape: CollisionShape3D in piece.find_children("*", "CollisionShape3D", true, false):
		var own := shape.global_transform * shape.shape.get_debug_mesh().get_aabb()
		box = own if box.size == Vector3.ZERO else box.merge(own)
	if box.size == Vector3.ZERO:
		return
	box = box.grow(1.4)
	var tries := 0
	var bad := {true: 0, false: 0}
	var climbs := {true: 0, false: 0}
	var x := box.position.x
	while x < box.end.x:
		var z := box.position.z
		while z < box.end.z:
			# Todos os pisos desta coluna, de cima para baixo.
			var y := box.end.y
			for floor_index in 8:
				var hit := _ray(Vector3(x, y, z), Vector3(x, box.position.y - 2.0, z))
				if hit.is_empty():
					break
				var feet: Vector3 = hit.position + Vector3.UP * 0.02
				y = feet.y - 0.3
				if (hit.normal as Vector3).y < 0.6 or not LedgeFinder.room(_space, feet, 0.35, 1.8, 0.1, GameConfig.LAYER_SOLID, []) or _closed(feet):
					continue
				for turn in 8:
					var facing := Vector3.FORWARD.rotated(Vector3.UP, turn * PI / 4.0 + 0.001)
					tries += 1
					for check: bool in [false, true]:
						LedgeFinder.check_path = check
						var ledge := LedgeFinder.find(_space, feet, facing, PROFILE, 0.35, 1.8, GameConfig.LAYER_SOLID, [])
						for key: String in ["stand", "over"]:
							if not ledge.is_empty() and ledge[key] != Vector3.INF:
								climbs[check] += 1
								if _closed(ledge[key]):
									bad[check] += 1
			z += 0.45
		x += 0.45
	LedgeFinder.check_path = true
	if tries > 0:
		print("DENTRO %-34s %5d tentativas | antes: %d subidas, %d caíam dentro | agora: %d subidas, %d dentro" % [title, tries, climbs[false], bad[false], climbs[true], bad[true]])


## Lugar fechado: parede para todo lado. O raio vem de fora para dentro (casca de um lado só não segura
## o que sai) e tem que parar antes de chegar.
func _closed(feet: Vector3) -> bool:
	for i in 12:
		var way := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12.0)
		if _ray(feet + Vector3.UP + way * 9.0, feet + Vector3.UP).is_empty():
			return false
	return true


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, GameConfig.LAYER_SOLID))
