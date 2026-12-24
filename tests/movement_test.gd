extends SceneTree
## Travessia e criaturas longe: passa por cima da caçamba e da mureta e fica do outro lado (sem ser
## empurrado de volta), sobe no que é largo, e criatura distante dorme e acorda.
## godot --headless --fixed-fps 60 --path . -s tests/movement_test.gd

const PLACE := Vector3(30, 0, 34)
## peça, de onde vem, movimento esperado.
const CASES := [
	["pickup", Vector3(0, 0, -3.1), "passar_por_cima"],
	["pickup", Vector3(1.75, 0, -1.5), "passar_por_cima"],
	["pickup", Vector3(-1.75, 0, -1.5), "passar_por_cima"],
	["mureta", Vector3(0, 0, 0.7), "passar_por_cima"],
	["muro", Vector3(0, 0, 2.6), "subir_baixo"],
]

var _failed := false


func _initialize() -> void:
	root.get_node("Settings").set("read_only", true)
	var saves := root.get_node("SaveService")
	saves.call("use_test_storage", "test_saves_movement")
	saves.call("save_character", {"id": "teste", "name": "Teste", "model": "Adventurer", "chip_color": 0, "look": {}, "created_at": 1.0})
	set_meta("auto_pick_character", true)
	Engine.set_meta("auto_pick_character", true)
	change_scene_to_file("res://world/world.tscn")
	_run()


func _run() -> void:
	await _frames(90)
	var hero: Node3D = get_first_node_in_group("players")
	hero.call("teleport_to", PLACE + Vector3(0, 0.5, 6))
	await _frames(30)
	var ground := hero.global_position.y
	for case: Array in CASES:
		var piece := _place(String(case[0]), ground)
		var from: Vector3 = case[1]
		var label := "%s vindo de %s" % [case[0], from]
		hero.call("teleport_to", PLACE + from + Vector3.UP * (ground + 0.1))
		var side := Vector3(from.x, 0, 0) if absf(from.x) > 0.5 else Vector3(0, 0, from.z)
		hero.set("_facing", -side.normalized())
		await _frames(20)
		var traversal: RefCounted = hero.get("_traversal")
		var began: bool = traversal.call("try_mantle")
		var move: Resource = traversal.call("current_move")
		_check(began and move and move.get("id") == case[2], "%s: %s (veio %s)" % [label, case[2], move.get("id") if move else "nada"])
		await _frames(110)
		var at := hero.global_position - PLACE
		if case[0] == "pickup":
			_check(absf(at.y - ground - 0.72) < 0.08 and absf(at.x) < 0.9 and at.z > -2.45 and at.z < -0.6, "%s: fica dentro da caçamba %s" % [label, at])
		elif case[0] == "mureta":
			_check(absf(at.y - ground) < 0.1 and at.z < -0.4, "%s: chega do outro lado %s" % [label, at])
		else:
			_check(absf(at.y - ground - 1.2) < 0.1, "%s: fica em cima %s" % [label, at])
		piece.queue_free()
		await _frames(3)
	await _naps(hero)
	print("MOVIMENTO: %s" % ("FALHOU" if _failed else "OK"))
	quit(1 if _failed else 0)


func _naps(hero: Node3D) -> void:
	var far: Array = get_nodes_in_group("enemies").filter(func(e: Node3D) -> bool:
		return e.global_position.distance_to(hero.global_position) > GameConfig.CREATURE_SLEEP_AT + 2.0)
	# Quem está voltando para casa só dorme quando chega: espera até 10 s.
	var sleeping := func(e: Node) -> bool: return e.get("asleep") == true
	for i in 60:
		if far.all(sleeping):
			break
		await _frames(10)
	_check(not far.is_empty() and far.all(sleeping), "criaturas longe dormem (%d)" % far.size())
	if far.is_empty():
		return
	# A mais perto das que dormem: o bloco dela já está carregado.
	far.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(hero.global_position) < b.global_position.distance_squared_to(hero.global_position))
	var one: Node3D = far[0]
	hero.call("teleport_to", one.global_position + Vector3(0, 0.5, 30))
	await _frames(60)
	_check(is_instance_valid(one) and one.get("asleep") == false and one.can_process(), "criatura acorda quando o herói chega a 30 m")


func _place(what: String, ground: float) -> Node3D:
	var node: Node3D
	if what == "pickup":
		node = (load("res://world/prefabs/zombie/vehicle_pickup.tscn") as PackedScene).instantiate()
	else:
		node = StaticBody3D.new()
		(node as StaticBody3D).collision_layer = GameConfig.LAYER_SOLID
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(4, 1.2, 0.2 if what == "mureta" else 4.0)
		shape.shape = box
		shape.position.y = 0.6
		node.add_child(shape)
	current_scene.add_child(node)
	node.global_position = PLACE + Vector3.UP * ground
	return node


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	_failed = _failed or not ok
