extends Node
## Base dos cenários de banco: herói pronto num lugar vazio, sem criaturas, teclas de verdade,
## leitura do esqueleto a cada quadro e folha de fotos. O cenário implementa step() (cada quadro)
## e sample() (cada pose pronta).

const PLACE := Vector3(30, 0, 40)
const CELL := 200

var options := {}
var hero: Player
var skeleton: Skeleton3D
var frame := 0
## Para onde walk() leva o herói.
var walk_way := Vector3.ZERO
## Quem sai na foto (vazio = o herói) e metade do recorte, em pixels da tela.
var subject: Node3D
var shot_half := 170
var _held := {}
var _shots: Array[Image] = []


func _ready() -> void:
	hero = get_tree().get_first_node_in_group("players")
	for group: String in ["enemies", "wave_spawner"]:
		for node in get_tree().get_nodes_in_group(group):
			node.process_mode = Node.PROCESS_MODE_DISABLED
			if node is Node3D:
				(node as Node3D).visible = false
	Settings.set_choice("camera_mode", String(options.get("cam", "behind")))
	hero.teleport_to(PLACE)
	give(String(options.get("arma", "sword")))
	skeleton = hero.find_child("Skeleton3D", true, false)
	skeleton.skeleton_updated.connect(sample)


func _process(_delta: float) -> void:
	frame += 1
	step()


func step() -> void:
	pass


func sample() -> void:
	pass


## Só este item equipado ("nada" = mãos vazias) e na mão, sem munição.
func give(id: String) -> void:
	hero.inventory.ammo = {}
	hero.inventory.equipment.erase("melee")
	hero.inventory.equipment.erase("ranged")
	if id != "nada":
		var item := {"id": id, "uid": 990, "power": 2, "rarity": "common"}
		var slot := String(ItemDB.def(item).slot)
		hero.inventory.equipment[slot] = item
		hero.draw_weapon(slot)
	hero.inventory.changed.emit()


func key(code: Key, down: bool) -> void:
	if bool(_held.get(code, false)) == down:
		return
	_held[code] = down
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func bone(bone_name: String) -> Transform3D:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name))


## Põe uma peça (prefab de zombie, "muro<altura>" de 4 m de fundo ou "mureta<altura>" de 20 cm) 6 m à frente do lugar do banco.
func place(id: String, x: float) -> Node3D:
	var node: Node3D
	if id.begins_with("mur"):
		var box := CSGBox3D.new()
		var tall := float(id.trim_prefix("mureta").trim_prefix("muro"))
		box.size = Vector3(4, tall, 0.2 if id.begins_with("mureta") else 4.0)
		box.position.y = tall * 0.5
		box.use_collision = true
		box.collision_layer = GameConfig.LAYER_SOLID
		node = Node3D.new()
		node.add_child(box)
	else:
		node = (load("res://world/prefabs/%s.tscn" % (id if "/" in id else "zombie/" + id)) as PackedScene).instantiate()
	get_tree().current_scene.add_child(node)
	node.global_position = PLACE + Vector3(x, 0, -6)
	return node


## Aperta as teclas que, nesta câmera, levam para `walk_way`.
func walk() -> void:
	var camera := get_viewport().get_camera_3d()
	var ahead := Combat.flat(-camera.global_basis.z).normalized()
	var side := Combat.flat(camera.global_basis.x).normalized()
	key(KEY_W, walk_way.dot(ahead) > 0.38)
	key(KEY_S, walk_way.dot(ahead) < -0.38)
	key(KEY_D, walk_way.dot(side) > 0.38)
	key(KEY_A, walk_way.dot(side) < -0.38)


## Uma foto de quem está em `subject` recortada da tela (nada sem janela).
func shoot() -> void:
	if DisplayServer.get_name() == "headless" or _shots.size() >= 40:
		return
	var image := get_viewport().get_texture().get_image()
	var camera := get_viewport().get_camera_3d()
	var at := camera.unproject_position((subject if is_instance_valid(subject) else hero as Node3D).global_position + Vector3.UP * 0.7) * Vector2(image.get_size()) / get_viewport().get_visible_rect().size
	var half := shot_half
	var corner := Vector2i(clampi(int(at.x) - half, 0, image.get_width() - half * 2), clampi(int(at.y) - half, 0, image.get_height() - half * 2))
	var crop := image.get_region(Rect2i(corner, Vector2i(half, half) * 2))
	crop.resize(CELL, CELL)
	crop.convert(Image.FORMAT_RGBA8)
	_shots.append(crop)


## Solta as teclas, salva a folha de fotos (user://bench_<tag>.png) e fecha.
func finish() -> void:
	for code: Key in _held.keys():
		key(code, false)
	if not _shots.is_empty():
		var rows := ceili(_shots.size() / 8.0)
		var sheet := Image.create(CELL * 8, CELL * rows, false, Image.FORMAT_RGBA8)
		for i in _shots.size():
			sheet.blit_rect(_shots[i], Rect2i(0, 0, CELL, CELL), Vector2i(i % 8, floori(i / 8.0)) * CELL)
		var path := "user://bench_%s.png" % options.get("tag", "x")
		sheet.save_png(path)
		print("FOTOS ", ProjectSettings.globalize_path(path))
	set_process(false)
	get_tree().quit()
