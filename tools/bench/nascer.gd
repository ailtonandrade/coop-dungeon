extends "res://tools/bench/bench.gd"
## Quanto custa (ms) fazer nascer um inimigo: a criação e o quadro seguinte (animação, desenho).
## Rodar com janela: Godot --path . -s tools/bench/run.gd -- nascer qualidade=minima

const EnemyLook := preload("res://enemies/enemy_look.gd")
var _mark := 0
var _spent := {}


func _ready() -> void:
	super()
	for spawner in get_tree().root.find_children("*", "CreatureSpawner", true, false):
		spawner.set_physics_process(false)
	get_tree().physics_frame.connect(func() -> void: _mark = Time.get_ticks_usec())
	get_tree().process_frame.connect(func() -> void: _lap("física"))
	RenderingServer.frame_pre_draw.connect(func() -> void: _lap("processo"))
	RenderingServer.frame_post_draw.connect(func() -> void: _lap("desenho"))
	await get_tree().create_timer(4.0).timeout
	var at := hero.global_position + Vector3(3, 0, 3)
	var model := func(animator: bool, matching: bool, play: bool) -> Node:
		var made := EnemyLook.build(Enemy.STATS[0].look, "m")
		made.position = at
		if animator:
			var mind := CharacterAnimator.new(made, AnimSets.get_set(Enemy.STATS[0].anims), Enemy.ANIM_ACTIONS)
			if matching:
				mind.enable_matching()
			if play:
				mind.play("idle")
			made.set_meta("mind", mind)
		return made
	for i in 3:
		await _case("nada", func() -> Node: return Node3D.new())
	for i in 3:
		await _case("modelo", model.bind(false, false, false))
	for i in 3:
		await _case("modelo + animador", model.bind(true, false, false))
	for i in 3:
		await _case("modelo + animador + matching", model.bind(true, true, false))
	for i in 3:
		await _case("modelo + animador + matching + tocar", model.bind(true, true, true))
	for i in 3:
		await _case("agente de navegação", func() -> Node:
			var body := CharacterBody3D.new()
			body.add_child(NavigationAgent3D.new())
			body.position = at
			return body)
	for i in 3:
		await _case("modelo + arma", func() -> Node:
			var made := EnemyLook.build(Enemy.STATS[1].look, "m")
			made.position = at
			made.set_meta("drawn_weapon", "ranged")
			ItemVisuals.dress(made, [ItemDB.make(Enemy.STATS[1].gun)])
			return made)
	get_tree().quit()


func _lap(title: String) -> void:
	_spent[title] = float(_spent.get(title, 0.0)) + (Time.get_ticks_usec() - _mark) / 1000.0
	_mark = Time.get_ticks_usec()


func _case(title: String, make: Callable) -> void:
	await RenderingServer.frame_post_draw
	_mark = Time.get_ticks_usec()
	_spent = {}
	var start := Time.get_ticks_usec()
	var node: Node = make.call()
	get_tree().root.add_child(node)
	var birth := (Time.get_ticks_usec() - start) / 1000.0
	_mark = Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	var line := []
	for key: String in _spent:
		line.append("%s %.1f" % [key, _spent[key]])
	print("NASCER %s: criar %.1f | %s" % [title, birth, ", ".join(line)])
	node.queue_free()
	for i in 5:
		await get_tree().process_frame
