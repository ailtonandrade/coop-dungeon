extends SceneTree
## Travessia e criaturas longe: passa por cima da caçamba e da mureta e fica do outro lado (sem ser
## empurrado de volta), sobe no que é largo, pula a grade alta, sobe e desce escada com um pé por degrau,
## sai de dentro de prédio, e criatura distante dorme e acorda.
## godot --headless --fixed-fps 60 --path . -s tests/movement_test.gd

const PLACE := Vector3(30, 0, 40)
## peça, de onde vem, movimento esperado.
const CASES := [
	["pickup", Vector3(0, 0, -3.1), "passar_por_cima"],
	["pickup", Vector3(1.75, 0, -1.5), "passar_por_cima"],
	["pickup", Vector3(-1.75, 0, -1.5), "passar_por_cima"],
	["mureta", Vector3(0, 0, 0.7), "passar_por_cima"],
	["muro", Vector3(0, 0, 2.6), "subir_baixo"],
	["grade", Vector3(0, 0, 0.7), "subir_alto"],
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
	hero.call("teleport_to", PLACE + Vector3(0, 0.5, 0))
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
		await _frames(150 if case[0] == "grade" else 110)
		var at := hero.global_position - PLACE
		if case[0] == "pickup":
			_check(absf(at.y - ground - 0.72) < 0.08 and absf(at.x) < 0.9 and at.z > -2.45 and at.z < -0.6, "%s: fica dentro da caçamba %s" % [label, at])
		elif case[0] in ["mureta", "grade"]:
			_check(absf(at.y - ground) < 0.1 and at.z < -0.4, "%s: chega do outro lado %s" % [label, at])
		else:
			_check(absf(at.y - ground - 1.2) < 0.1, "%s: fica em cima %s" % [label, at])
		piece.queue_free()
		await _frames(3)
	await _house(hero, ground)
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


## Casa de tijolo: escada de fora (sobe e desce andando) e o miolo maciço (ninguém fica lá dentro).
func _house(hero: Node3D, ground: float) -> void:
	var house := (load("res://world/prefabs/cidade/casa_laranja_1.tscn") as PackedScene).instantiate() as Node3D
	current_scene.add_child(house)
	var place := PLACE + Vector3(0, ground, -6)
	house.global_position = place
	var foot := (house.get_node("Escada1") as Node3D).global_position
	hero.call("teleport_to", foot + Vector3(0, 0.1, 1.2))
	hero.set("_facing", Vector3.FORWARD)
	await _frames(20)
	var slip := await _walk(hero, Vector3.FORWARD, func() -> bool: return hero.global_position.z < foot.z - 3.6)
	_check(absf(hero.global_position.y - foot.y - 3.04) < 0.1, "escada: chega no patamar (y %.2f)" % (hero.global_position.y - foot.y))
	_check(slip.x >= 5.0 and slip.y < 0.12, "subindo: %d passos, pé escorrega %.0f cm" % [slip.x, slip.y * 100.0])
	slip = await _walk(hero, Vector3.BACK, func() -> bool: return hero.global_position.z > foot.z + 0.9)
	_check(absf(hero.global_position.y - foot.y) < 0.1, "escada: volta ao chão (y %.2f)" % (hero.global_position.y - foot.y))
	_check(slip.x >= 5.0 and slip.y < 0.12, "descendo: %d passos, pé escorrega %.0f cm" % [slip.x, slip.y * 100.0])
	hero.call("teleport_to", place + Vector3.UP * 0.2)
	await _frames(120)
	_check(not hero.get("_traversal").call("_inside_solid"), "herói posto dentro da casa sai sozinho (%s)" % (hero.global_position - place))
	house.queue_free()


## Anda para `way` até `arrived`. Devolve (passos dados na escada, maior escorregão de um pé pisando).
func _walk(hero: Node3D, way: Vector3, arrived: Callable) -> Vector2:
	var feel: Node = hero.get("_animator").get("_feel")
	var last := {}
	var result := Vector2.ZERO
	for i in 420:
		if arrived.call():
			break
		var camera := root.get_camera_3d()
		var ahead := Combat.flat(-camera.global_basis.z).normalized()
		var side := Combat.flat(camera.global_basis.x).normalized()
		_key(KEY_W, way.dot(ahead) > 0.38)
		_key(KEY_S, way.dot(ahead) < -0.38)
		_key(KEY_D, way.dot(side) > 0.38)
		_key(KEY_A, way.dot(side) < -0.38)
		await process_frame
		var treads: Dictionary = feel.get("_treads")
		for foot: String in treads:
			var at: Vector3 = feel.get("_ankles")[foot]
			var down: bool = treads[foot].down
			if down and last.get(foot, [false])[0]:
				result.y = maxf(result.y, at.distance_to(last[foot][1]))
			elif down:
				result.x += 1.0
			last[foot] = [down, at]
	for code: Key in [KEY_W, KEY_A, KEY_S, KEY_D]:
		_key(code, false)
	await _frames(20)
	return result


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _place(what: String, ground: float) -> Node3D:
	var node: Node3D
	if what == "pickup":
		node = (load("res://world/prefabs/zombie/vehicle_pickup.tscn") as PackedScene).instantiate()
	else:
		node = StaticBody3D.new()
		(node as StaticBody3D).collision_layer = GameConfig.LAYER_SOLID
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var tall := 2.05 if what == "grade" else 1.2
		box.size = Vector3(4, tall, {"mureta": 0.2, "grade": 0.08}.get(what, 4.0))
		shape.shape = box
		shape.position.y = tall * 0.5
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
