extends Node
## Quanto custa um passo de física e se o relógio do jogo anda na velocidade certa, em tempo real
## (rodar SEM --fixed-fps). Alterna as variações em rodadas, para o ruído do PC cair igual em todas.
## Opções: x= z= segundos=<por medida> rodadas= so=<parte do nome da variação> carga=<ms a mais por quadro, imita PC ocupado>

var options := {}
var _hero: Player
var _sum := {}
var _begin := 0
var _load := 0.0


func _ready() -> void:
	process_priority = 1000
	_hero = get_tree().get_first_node_in_group("players")
	_hero.teleport_to(Vector3(float(options.get("x", 18.77)), 0.2, float(options.get("z", 41.99))))
	_load = float(options.get("carga", 0))
	await get_tree().create_timer(4.0).timeout
	var steps := Engine.max_physics_steps_per_frame
	var variants := {
		"normal": [func() -> void: pass, func() -> void: pass],
		"sem servidor de física": [func() -> void: PhysicsServer3D.set_active(false), func() -> void: PhysicsServer3D.set_active(true)],
		"sem interpolação": [func() -> void: get_tree().physics_interpolation = false, func() -> void: get_tree().physics_interpolation = true],
		"física 30/s": [func() -> void: Engine.physics_ticks_per_second = 30, func() -> void: Engine.physics_ticks_per_second = 60],
		"limite de 3 passos": [func() -> void: Engine.max_physics_steps_per_frame = 3, func() -> void: Engine.max_physics_steps_per_frame = steps],
		"sem inimigos": [_enemies.bind(false), _enemies.bind(true)],
		"inimigo: sem script": [_enemy_part.bind("script", false), _enemy_part.bind("script", true)],
		"inimigo: sem animação": [_enemy_part.bind("animação", false), _enemy_part.bind("animação", true)],
		"inimigo: sem esqueleto": [_enemy_part.bind("esqueleto", false), _enemy_part.bind("esqueleto", true)],
		"3 passos, todos acordados": [_awake.bind(true), _awake.bind(false)],
		"inimigo: longe parado": [_enemy_part.bind("longe", false), _enemy_part.bind("longe", true)],
	}
	var only := String(options.get("so", ""))
	for what: String in variants.keys():
		if only != "" and what != "normal" and not what.contains(only):
			variants.erase(what)
	var near := {15: 0, 30: 0, 60: 0, 999: 0}
	for enemy: Node3D in get_tree().get_nodes_in_group("enemies"):
		for limit: int in near:
			if enemy.global_position.distance_to(_hero.global_position) < limit:
				near[limit] += 1
				break
	var napping := get_tree().get_nodes_in_group("enemies").filter(func(enemy: Node) -> bool: return enemy.get("asleep") == true).size()
	print("PASSO dormindo: ", napping)
	print("PASSO inimigos por distância (até m: quantos) ", near)
	for round_index in int(options.get("rodadas", 4)):
		for what: String in variants:
			(variants[what][0] as Callable).call()
			await _measure(what)
			(variants[what][1] as Callable).call()
	for what: String in _sum:
		var s: Array = _sum[what]
		print("PASSO %-24s quadro %5.1f ms (%4.1f FPS) | passos/quadro %.1f | relógio do jogo a %3.0f%%" % [what, s[0] / s[1], 1000.0 * s[1] / s[0], s[2] / s[1], 100.0 * s[3] * 1000.0 / s[0]])
	get_tree().quit()


func _process(_delta: float) -> void:
	if _load > 0.0:
		OS.delay_usec(int(_load * 1000.0))


## Como era antes: ninguém dorme e no máximo 3 passos por quadro.
func _awake(on: bool) -> void:
	Engine.max_physics_steps_per_frame = 3 if on else 4
	for spawner in get_tree().root.find_children("*", "CreatureSpawner", true, false):
		spawner.set_physics_process(not on)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if on:
			enemy.call("set_asleep", false)


func _enemies(on: bool) -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## Liga e desliga uma parte dos inimigos. "longe" = todos além de 30 m do herói.
func _enemy_part(part: String, on: bool) -> void:
	for enemy: Node3D in get_tree().get_nodes_in_group("enemies"):
		match part:
			"script":
				enemy.set_physics_process(on)
				enemy.set_process(on)
			"animação":
				for player: AnimationPlayer in enemy.find_children("*", "AnimationPlayer", true, false):
					player.active = on
			"esqueleto":
				for skeleton: Skeleton3D in enemy.find_children("*", "Skeleton3D", true, false):
					skeleton.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
			"longe":
				if on or enemy.global_position.distance_to(_hero.global_position) > 30.0:
					enemy.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _measure(what: String) -> void:
	for i in 4:
		await get_tree().process_frame
	var frames := Engine.get_process_frames()
	var steps := Engine.get_physics_frames()
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < float(options.get("segundos", 1.5)) * 1e6:
		await get_tree().process_frame
	var s: Array = _sum.get(what, [0.0, 0.0, 0.0, 0.0])
	var ran := Engine.get_physics_frames() - steps
	s[0] += (Time.get_ticks_usec() - start) / 1000.0
	s[1] += Engine.get_process_frames() - frames
	s[2] += ran
	s[3] += ran / float(Engine.physics_ticks_per_second)
	_sum[what] = s
