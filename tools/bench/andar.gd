extends "res://tools/bench/bench.gd"
## Anda de verdade pela cidade: sobe no meio-fio, corre a avenida inteira, entra no mar e encosta no
## fogo. Diz onde chegou, se travou e quanto de vida perdeu. Rodar SEM --fixed-fps.

const WALKS := [
	["meio-fio", Vector3(70, 0.3, 84), Vector3(-1, 0, 0), 1.6],
	["avenida oeste", Vector3(-56, 0.3, 40.5), Vector3(1, 0, 0), 9.0],
	["avenida leste", Vector3(70, 0.3, 40.5), Vector3(1, 0, 0), 9.0],
	["rua das ruínas", Vector3(-28.5, 0.3, -10), Vector3(0, 0, 1), 9.0],
	["mar", Vector3(-72, 0.3, 30), Vector3(-1, 0, 0), 9.0],
	["voltar do mar", Vector3(-86, -3.0, 30), Vector3(1, 0, 0), 8.0],
]


func _ready() -> void:
	super()
	set_process(false)
	for walk_plan: Array in WALKS:
		await _walk(walk_plan[0], walk_plan[1], walk_plan[2], walk_plan[3])
	var fires := get_tree().root.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool:
		return n.get_script() and (n.get_script() as Script).resource_path.ends_with("world/fire.gd"))
	print("ANDAR fogos carregados: %d" % fires.size())
	if not fires.is_empty():
		var at: Vector3 = (fires[0] as Node3D).global_position
		await _walk("fogo", at + Vector3(0, 0.2, 1.6), Vector3(0, 0, -1), 4.0)
	get_tree().quit()


func _walk(title: String, from: Vector3, way: Vector3, time: float) -> void:
	hero.teleport_to(from)
	hero.health.hp = 100.0
	get_viewport().get_camera_3d().set("_yaw", atan2(-way.x, -way.z))
	await get_tree().create_timer(3.0).timeout
	var start := hero.global_position
	var life: float = hero.health.hp
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	var slow := 0
	var high := 0.0
	var before := start
	var lap := 0.0
	while lap < time:
		await get_tree().create_timer(0.25).timeout
		lap += 0.25
		var step_size := Combat.flat(hero.global_position - before).length()
		if step_size < 0.15:
			slow += 1
		high = maxf(high, hero.global_position.y)
		before = hero.global_position
	key(KEY_W, false)
	key(KEY_SHIFT, false)
	print("ANDAR %s: de %.1v a %.1v (%.1f m), parado %d de %d, mais alto %.2f, vida -%.1f" % [title, start, hero.global_position,
			Combat.flat(hero.global_position - start).length(), slow, int(time / 0.25), high, life - hero.health.hp])
