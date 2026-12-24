extends "res://tools/bench/bench.gd"
## Cada arma na mão do herói: parada, mirando (ou no golpe) e andando, fotografada de perto.
## Uma linha por arma. Opções: armas=<ids separados por vírgula> tag=

const TURN := 130
const SIDE := 360

var _ids: PackedStringArray = "pistola_9mm,escopeta,rifle_de_caca,dagger,sword,axe,hammer".split(",")
var _portrait: Camera3D
var _photos: Array[Image] = []


func _ready() -> void:
	super()
	if options.has("armas"):
		_ids = String(options.armas).split(",")
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	_portrait = Camera3D.new()
	_portrait.fov = 34
	add_child(_portrait)


func step() -> void:
	var row := floori(frame / float(TURN))
	if row >= _ids.size():
		_finish_sheet()
		return
	var ranged := String(ItemDB.def({"id": _ids[row]}).slot) == "ranged"
	match frame % TURN:
		1:
			walk_way = Vector3.ZERO
			hero.teleport_to(PLACE)
			give(_ids[row])
			if ranged:
				hero.inventory.ammo = {String(ItemDB.def({"id": _ids[row]}).get("ammo", "")): 40}
		40:
			_photo()
			_mouse(MOUSE_BUTTON_RIGHT if ranged else MOUSE_BUTTON_LEFT, true)
		44:
			if not ranged:
				_mouse(MOUSE_BUTTON_LEFT, false)
		50:
			if not ranged:
				_photo()
		75:
			if ranged:
				_photo()
			_mouse(MOUSE_BUTTON_RIGHT, false)
		80:
			walk_way = Vector3.FORWARD
		118:
			_photo()
	if walk_way != Vector3.ZERO:
		walk()
	else:
		for code: Key in _held.keys():
			key(code, false)


func _mouse(button: MouseButton, down: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = button
	click.pressed = down
	click.position = get_viewport().get_visible_rect().size * 0.5
	Input.parse_input_event(click)


func _photo() -> void:
	var game := get_viewport().get_camera_3d()
	var front := -hero.global_basis.z if hero.get("_facing") == null else hero._facing as Vector3
	var center := hero.global_position + Vector3.UP * 1.05
	_portrait.look_at_from_position(center + front.rotated(Vector3.UP, -0.9) * 3.4 + Vector3.UP * 0.25, center)
	_portrait.make_current()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var side := image.get_height()
	image = image.get_region(Rect2i(floori((image.get_width() - side) * 0.5), 0, side, side))
	image.resize(SIDE, SIDE)
	image.convert(Image.FORMAT_RGB8)
	_photos.append(image)
	game.make_current()


func _finish_sheet() -> void:
	set_process(false)
	var sheet := Image.create(SIDE * 6, SIDE * ceili(_photos.size() / 6.0), false, Image.FORMAT_RGB8)
	for i in _photos.size():
		sheet.blit_rect(_photos[i], Rect2i(0, 0, SIDE, SIDE), Vector2i(i % 6, floori(i / 6.0)) * SIDE)
	sheet.save_png("user://bench_%s.png" % options.get("tag", "arsenal"))
	finish()
