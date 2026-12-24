extends "res://tools/bench/bench.gd"
## Desfile: cada peça vestida no homem e na mulher, vista de costas, de lado e de frente, com luz de
## dia. Uma linha por peça. Foto em user://bench_<tag>.png.
## Opções: ids=backpack-big_backpack com=leather_vest-rifle_de_caca pose=Idle tempo=0.4
##         corpos=Adventurer-Woman foco=corpo|cabeca

const TURNS := [180.0, 140.0, 90.0, 0.0]

var _stage: Node3D
var _camera: Camera3D
var _ticks := 0


func _ready() -> void:
	super()
	for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	var ids: PackedStringArray = String(options.get("ids", "backpack")).split("-")
	var extra: PackedStringArray = String(options.get("com", "")).split("-", false)
	var bodies: PackedStringArray = String(options.get("corpos", "Adventurer-Woman")).split("-")
	var head: bool = options.get("foco", "corpo") == "cabeca"
	var gap := Vector2(0.52, 0.56) if head else Vector2(0.86, 1.95)
	_stage = Node3D.new()
	_stage.position = PLACE + Vector3.UP * 60.0
	get_tree().current_scene.add_child(_stage)
	for row in ids.size():
		for column in bodies.size() * TURNS.size():
			var model := Characters.build_model({"model": bodies[column / TURNS.size()], "look": {}})
			_stage.add_child(model)
			model.position = Vector3(column * gap.x, -row * gap.y, -row * 3.0)
			model.rotation_degrees.y = TURNS[column % TURNS.size()]
			var worn := []
			for id in PackedStringArray([ids[row]]) + extra:
				if ItemDB.has(id):
					worn.append({"id": id, "uid": worn.size() + 1, "power": 1, "rarity": "common"})
			ItemVisuals.dress(model, worn)
			var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
			var clip := String(options.get("pose", "Idle"))
			for found in player.get_animation_list():
				if found.get_slice("|", found.get_slice_count("|") - 1) == clip and not player.has_animation(clip):
					clip = found
			if player.has_animation(clip):
				player.play(clip)
				player.seek(float(options.get("tempo", 0.4)), true)
				player.pause()
	var columns := bodies.size() * TURNS.size()
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = Vector3(-35, 25, 0)
	lamp.light_energy = 1.1
	get_tree().current_scene.add_child(lamp)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = ids.size() * gap.y
	get_tree().current_scene.add_child(_camera)
	_camera.global_position = _stage.position + Vector3((columns - 1) * gap.x * 0.5, (1.68 if head else 0.95) - (ids.size() - 1) * gap.y * 0.5, 6.0)
	_camera.far = 200.0


func _process(_delta: float) -> void:
	_camera.current = true
	_ticks += 1
	if _ticks == 20:
		var path := "user://bench_%s.png" % options.get("tag", "desfile")
		get_viewport().get_texture().get_image().save_png(path)
		print("MAPA foto ", ProjectSettings.globalize_path(path))
		get_tree().quit()
