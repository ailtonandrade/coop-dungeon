extends "res://tools/bench/bench.gd"
## Cada arma guardada nas costas, sem mochila e com cada mochila: foto de trás e de lado, e a folga
## medida entre a arma e o corpo (cm). Opções: roupa=leather_vest correndo=1 jogo=1 (câmera do jogo)

const BackRest := preload("res://items/wearing/back_rest.gd")
const DressContext := preload("res://items/wearing/dress_context.gd")
const ItemVisuals := preload("res://items/item_visuals.gd")
const WEAPONS := ["rifle_de_caca", "escopeta", "longbow", "crossbow", "sword", "hammer"]
const BAGS := ["", "backpack", "mochila_tatica"]
const WAIT := 26

var _index := -1
var _since := WAIT
var _camera: Camera3D
var _live: Array[Transform3D] = []


func _ready() -> void:
	super()
	shot_half = 230 if not options.has("jogo") else 130
	subject = Node3D.new()
	add_child(subject)
	if not options.has("correndo"):
		InputService.set_blocked(0, true)  # o controle ligado no PC não mexe no herói
	if not options.has("jogo"):
		_camera = Camera3D.new()
		_camera.fov = 32
		add_child(_camera)
	if options.has("roupa"):
		hero.inventory.equipment["chest"] = {"id": options.roupa, "uid": 993, "power": 1, "rarity": "common"}


func step() -> void:
	_since += 1
	subject.global_position = hero.global_position + Vector3.UP * (0.0 if options.has("jogo") else 0.45)
	if options.has("correndo"):
		key(KEY_W, true)
	if _camera:
		_camera.current = true
		var way := hero_back() if _since < WAIT - 6 else hero_back().rotated(Vector3.UP, PI * 0.5)
		_camera.global_position = hero.global_position + Vector3(0, 1.25, 0) + way * 3.4
		_camera.look_at(hero.global_position + Vector3(0, 1.05, 0))
		if _since == WAIT - 8:
			shoot()
	if _since == WAIT - 1:
		shoot()
		if options.has("grande") and DisplayServer.get_name() != "headless":
			get_viewport().get_texture().get_image().save_png("user://coldre_%s%02d.png" % [options.get("nome", ""), _index])
	if _since < WAIT:
		return
	_since = 0
	_index += 1
	var total := WEAPONS.size() * (1 if options.has("sem_mochila") else BAGS.size())
	if _index >= total:
		finish()
		return
	var id: String = WEAPONS[_index % WEAPONS.size()]
	var bag: String = BAGS[_index / WEAPONS.size()]
	var slot := String(ItemDB.def({"id": id}).slot)
	give(id)
	if bag == "":
		hero.inventory.equipment.erase("bag")
	else:
		hero.inventory.equipment["bag"] = {"id": bag, "uid": 992, "power": 1, "rarity": "common"}
	var other := "melee" if slot == "ranged" else "ranged"
	hero.inventory.equipment[other] = {"id": "dagger" if other == "melee" else "pistola_9mm", "uid": 994, "power": 1, "rarity": "common"}
	var t := Time.get_ticks_usec()
	hero.inventory.changed.emit()
	print("COLDRE vestir %.0f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	hero.draw_weapon(other)
	await get_tree().process_frame
	await get_tree().process_frame
	_measure(id, bag, slot)


func sample() -> void:
	_live.clear()
	for b in skeleton.get_bone_count():
		_live.append(skeleton.get_bone_global_pose(b))


func hero_back() -> Vector3:
	return -(skeleton.global_transform.basis.orthonormalized().z)


func _profile() -> void:
	var ctx := DressContext.new(skeleton, ItemVisuals._reference_pose(hero._model, skeleton))
	var bind := ctx.bind()
	var chest := skeleton.find_bone("Chest")
	for title: String in ["malha", "agora"]:
		var pose: Array[Transform3D] = bind if title == "malha" else _live
		var wall := BackRest.surface("perfil" + title, func() -> PackedVector3Array: return BackRest.body_points(ctx, "Chest", pose), Basis.IDENTITY)
		var text := ""
		for y in range(-14, 12):
			var cell := Vector2i(0, floori(bind[chest].origin.y / BackRest.CELL) + y)
			text += "%s " % ("%.0f" % ((float(wall[cell]) - bind[chest].origin.z) * 1000.0) if wall.has(cell) else "-")
		print("COLDRE perfil ", title, " ", text)
		for b: String in ["Hips", "Abdomen", "Torso", "Chest", "Neck"]:
			var i := skeleton.find_bone(b)
			print("COLDRE osso ", title, " ", b, " giro x ", snappedf(rad_to_deg((pose[i].basis.orthonormalized() * bind[i].basis.orthonormalized().inverse()).get_euler().x), 0.1), " y ", snappedf(pose[i].origin.y, 0.01), " z ", snappedf(pose[i].origin.z, 0.01))


func _measure(id: String, bag: String, slot: String) -> void:
	if _index == 1 and options.has("perfil"):
		_profile()
	var ctx := DressContext.new(skeleton, ItemVisuals._reference_pose(hero._model, skeleton))
	for piece: BoneAttachment3D in skeleton.find_children("*", "BoneAttachment3D", false, false):
		if piece.is_queued_for_deletion() or piece.get_meta("weapon_slot", "") != slot or piece.get_meta("weapon_pose", "") != "holster":
			continue
		var model := piece.get_child(0) as Node3D
		var at := ctx.bind()[skeleton.find_bone(piece.bone_name)] * model.transform
		var points := BackRest.points_of(id, model)
		var view := Basis.IDENTITY
		var wall := {}
		if bag == "":
			# Na postura de verdade deste instante.
			var live: Array[Transform3D] = []
			for b in skeleton.get_bone_count():
				live.append(_live[b] if _live.size() > b else skeleton.get_bone_global_pose(b))
			wall = BackRest.surface("agora%d" % _index, func() -> PackedVector3Array: return BackRest.body_points(ctx, piece.bone_name, live), view)
		else:
			view = Basis(Vector3.UP, WeaponCarry.side_of(ItemDB.def({"id": id})) * PI * 0.5)
			for pack: BoneAttachment3D in skeleton.find_children("Mochila*", "BoneAttachment3D", false, false):
				if not pack.is_queued_for_deletion():
					var spot := ctx.bind()[skeleton.find_bone("Chest")] * (pack.get_child(0) as Node3D).transform
					var bag_points := spot * BackRest.points_of(bag, pack.get_child(0))
					wall = BackRest.surface("banco" + bag + str(view), func() -> PackedVector3Array: return bag_points, view)
		var room := BackRest.gap(wall, points, Transform3D(view, Vector3.ZERO) * at)
		print("COLDRE %s mochila=%s menor=%.1f cm média=%.1f cm" % [id, bag, room[0] * 100.0, room[1] * 100.0])
