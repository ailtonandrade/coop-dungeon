extends "res://tools/bench/bench.gd"
## Provador: cada corte de cabelo com cada capacete (ou corpo inteiro com cada roupa), lado a lado,
## e o tamanho do casco contra o do crânio. Fotos em user://bench_<tag>_<vista>.png.
## Opções: pecas=cabeca|corpo corpo= tag=

const GAP := 0.62
const HEAD_LOOKS := ["", "hood", "helmet", "hardhat", "gasmask", "riot"]
const BODY_LOOKS := ["", "vest", "plate", "legs", "boots"]
const VIEWS := {"frente": 25.0, "lado": 100.0}

var stage: Node3D
var _camera: Camera3D
var _queue: Array = []
var _wait := 0
var _center := Vector3.ZERO


func _ready() -> void:
	super()
	for layer: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	var heads: bool = options.get("pecas", "cabeca") == "cabeca"
	var looks: Array = HEAD_LOOKS if heads else BODY_LOOKS
	var body := String(options.get("corpo", "Adventurer"))
	var hairs: int = Characters.hairs_for(body).size() if heads else 2
	var row_gap := 0.62 if heads else 2.1
	var column_gap := GAP if heads else 1.1
	stage = Node3D.new()
	stage.position = PLACE + Vector3.UP * 60.0
	get_tree().current_scene.add_child(stage)
	for row in looks.size():
		var id := _item_with(looks[row])
		for column in (hairs if heads else VIEWS.size() * 2):
			var data := {"model": body if heads or column < 2 else "Woman", "look": {"hair": column if heads else 0, "beard": 0, "skin": 1, "hair_color": 0}}
			var model := Characters.build_model(data)
			stage.add_child(model)
			model.position = Vector3(column * column_gap, -row * row_gap, 0.0)
			model.rotation_degrees.y = VIEWS.values()[column % 2] if not heads else 0.0
			if id != "":
				ItemVisuals.dress(model, [{"id": id, "uid": 1, "power": 1, "rarity": "common"}])
			if heads:
				_only_head(model)
				_report(model, looks[row], column)
	var columns := hairs if heads else 4
	_center = stage.position + Vector3((columns - 1) * column_gap * 0.5, (1.72 if heads else 0.95) - (looks.size() - 1) * row_gap * 0.5, 0.0)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = looks.size() * row_gap
	get_tree().current_scene.add_child(_camera)
	_queue = VIEWS.keys() if heads else ["corpo"]


func _process(_delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		finish()
		return
	if _queue.is_empty():
		finish()
		return
	_camera.current = true
	_camera.global_position = _center + Vector3.BACK * 6.0
	_camera.look_at(_center)
	if _wait == 0 and VIEWS.has(_queue[0]):
		for model in stage.get_children():
			(model as Node3D).rotation_degrees.y = VIEWS[_queue[0]]
	_wait += 1
	if _wait == 12:
		var path := "user://bench_%s_%s.png" % [options.get("tag", "x"), _queue.pop_front()]
		get_viewport().get_texture().get_image().save_png(path)
		print("FOTOS ", ProjectSettings.globalize_path(path))
		_wait = 0


func _item_with(look: String) -> String:
	for id: String in ItemDB.ids():
		var def := ItemDB.def({"id": id})
		if look != "" and def.get("look", "") == look and not def.has("model"):
			return id
	return ""


## Só a cabeça e o que está nela (as linhas de cima não cobrem as de baixo).
func _only_head(model: Node3D) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_parent() is Skeleton3D and mesh.skin and not mesh.name.contains("Head") and mesh.name != "Barba":
			mesh.visible = false


func _report(model: Node3D, look: String, column: int) -> void:
	var gear := model.find_child("Capacete", true, false) as Node3D
	if gear == null:
		return
	var box := AABB()
	for mesh: MeshInstance3D in gear.get_children():
		box = mesh.get_aabb() if box.size == Vector3.ZERO else box.merge(mesh.get_aabb())
	print("VESTIR %s cabelo %d | largura %.0f cm, altura %.0f cm, fundo %.0f cm" % [look, column, box.size.x * 100.0, box.size.y * 100.0, box.size.z * 100.0])
