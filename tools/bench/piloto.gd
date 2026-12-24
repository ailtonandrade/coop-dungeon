extends "res://tools/bench/bench.gd"
## Piloto dos modelos próprios: a mesma cena com os modelos de hoje (novo=0) ou os esculpidos
## (novo=1): rua, carros, herói vestido, rifle. Tira a tela inteira nos momentos marcados, ou mede FPS.
## jogar=1 deixa a cena aberta, com HUD, para jogar (sem inimigos; save de teste).
## Opções: novo=0|1 cam=behind|iso tag= medir (roda SEM --fixed-fps) arma=rifle_de_caca|sword

const OWN := "res://assets/proprios/"
const SPOT := PLACE
const SIZE := Vector2i(960, 540)

var _new := false
var _views: Array[Image] = []
var _portrait: Camera3D
var _game_camera: Camera3D


func _ready() -> void:
	_new = String(options.get("novo", "1")) == "1"
	if _new:
		var def: Dictionary = ItemDB.catalog()["rifle_de_caca"]
		def.model = _packed("rifle_ferrolho")
		def.model_scale = 1.0
	options["arma"] = String(options.get("arma", "rifle_de_caca"))
	super()
	_build()
	if _new:
		_dress()
	hero.teleport_to(SPOT + Vector3(0.5, 0.6, 7.5))
	hero._facing = Vector3.FORWARD
	for slot: String in hero.inventory.equipment.keys():
		if slot not in ["melee", "ranged"]:
			hero.inventory.equipment.erase(slot)
	hero.inventory.changed.emit()
	if options.has("jogar"):
		_arm()
		return
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	_game_camera = get_viewport().get_camera_3d()
	_portrait = Camera3D.new()
	_portrait.fov = 40
	add_child(_portrait)
	if options.has("medir"):
		set_process(false)
		_measure()


func step() -> void:
	if _new:
		_undress()
	if options.has("jogar"):
		if frame == int(options.get("sair", "-1")):
			_shot()
			_views[0].save_png("user://bench_jogar.png")
			finish()
		return
	if frame == 40:
		walk_way = Vector3.FORWARD
	if frame > 40 and frame < 130:
		walk()
	if frame == 130:
		for code: Key in _held.keys():
			key(code, false)
	if frame in [38, 85]:
		_shot()
	if frame == 100:
		_look(Vector3(0.9, 1.45, -2.6), 0.95)
	if frame == 104:
		_shot()
		_game_camera.make_current()
	if frame == 150:
		_mouse(MOUSE_BUTTON_RIGHT, true)
	if frame == 185:
		_mouse(MOUSE_BUTTON_LEFT, true)
	if frame == 190:
		_shot()
		_mouse(MOUSE_BUTTON_LEFT, false)
		_mouse(MOUSE_BUTTON_RIGHT, false)
		give("sword")
	if frame == 240:
		_mouse(MOUSE_BUTTON_LEFT, true)
	if frame == 246:
		_mouse(MOUSE_BUTTON_LEFT, false)
	if frame == 254:
		_shot()
	if frame == 350:
		_look(Vector3(0.35, 1.72, -0.95), 1.62)
	if frame == 354:
		_shot()
	if frame == 358:
		var sheet := Image.create(SIZE.x * 2, SIZE.y * 3, false, Image.FORMAT_RGB8)
		for i in _views.size():
			sheet.blit_rect(_views[i], Rect2i(Vector2i.ZERO, SIZE), Vector2i(i % 2, floori(i / 2.0)) * SIZE)
		var path := "user://bench_%s.png" % options.get("tag", "piloto")
		sheet.save_png(path)
		print("FOTOS ", ProjectSettings.globalize_path(path))
		finish()


## Câmera de retrato, na frente do herói.
func _look(from: Vector3, height: float) -> void:
	var front := Basis(Vector3.UP, atan2(-hero._facing.x, -hero._facing.z))
	_portrait.global_position = hero.global_position + front * from
	_portrait.look_at(hero.global_position + Vector3.UP * height)
	_portrait.make_current()


## Rifle com munição e espada, para testar à vontade.
func _arm() -> void:
	hero.inventory.equipment["melee"] = {"id": "sword", "uid": 991, "power": 2, "rarity": "common"}
	hero.inventory.ammo = {"rifle": 120}
	hero.inventory.changed.emit()


func _shot() -> void:
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.resize(SIZE.x, SIZE.y)
	_views.append(image)


func _mouse(button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)


## Rua de 24 m com dois carros.
func _build() -> void:
	var ground := hero.global_position.y
	# A rua própria é uma peça só; a antiga era feita de pedaços do mesmo tamanho.
	for i in 4:
		_piece("rua_reta", "street_straight", Vector3(0, 0.03, 12 - i * 8), 0.0)
	_piece("seda_abandonado", "vehicle_sports", Vector3(1.9, 0.05, -0.5), 8.0)
	_piece("seda_abandonado", "vehicle_sports", Vector3(-2.6, 0.08, -8.5), 160.0)
	print("PILOTO chão ", ground)


func _piece(own: String, old: String, at: Vector3, turn: float) -> void:
	var node: Node3D
	if _new:
		node = _packed(own).instantiate()
		(node.get_child(0) as MeshInstance3D).create_trimesh_collision()
		for body in node.find_children("*", "StaticBody3D", true, false):
			(body as StaticBody3D).collision_layer = GameConfig.LAYER_SOLID
	else:
		node = (load("res://world/prefabs/zombie/%s.tscn" % old) as PackedScene).instantiate()
	get_tree().current_scene.add_child(node)
	node.global_position = SPOT + at
	node.rotation_degrees.y = turn


func _packed(id: String) -> PackedScene:
	var top := Node3D.new()
	var mesh := MeshInstance3D.new()
	mesh.mesh = load(OWN + id + ".res")
	top.add_child(mesh)
	mesh.owner = top
	var scene := PackedScene.new()
	scene.pack(top)
	top.free()
	return scene


## Troca as malhas do corpo pelas esculpidas, na mesma pele e no mesmo esqueleto.
func _dress() -> void:
	var skin: Skin
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin and mesh.name.begins_with("Adventurer"):
			skin = mesh.skin
	for id: String in ["catador_corpo", "catador_cabeca"]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = load(OWN + id + ".res")
		mesh.skin = skin
		mesh.add_to_group("piloto")
		skeleton.add_child(mesh)
		mesh.skeleton = NodePath("..")


## A roupa do jogo se remonta a cada troca de item: esconde de novo o que é do corpo de hoje.
func _undress() -> void:
	for mesh in skeleton.get_children():
		if mesh is MeshInstance3D and not mesh.is_in_group("piloto"):
			(mesh as MeshInstance3D).visible = false


func _measure() -> void:
	if _new:
		_undress()
	await get_tree().create_timer(5.0).timeout
	var frames := Engine.get_process_frames()
	var start := Time.get_ticks_usec()
	await get_tree().create_timer(12.0).timeout
	var spent := (Time.get_ticks_usec() - start) / 1000.0 / (Engine.get_process_frames() - frames)
	print("PILOTO novo=%s cam=%s quadro %.1f ms (%.0f FPS) | primitivas %d | desenhos %d | vídeo %.0f MB" % [_new, options.get("cam", "behind"), spent, 1000.0 / spent,
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	get_tree().quit()
