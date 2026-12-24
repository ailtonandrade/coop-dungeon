class_name ItemVisuals
extends RefCounted
## Peças visuais dos itens: o modelo 3D da ficha (ItemDef.model) ou, sem ele, um modelo
## feito em código pelo tipo (look). O mesmo modelo serve para o item no chão (loot).
##
## Vestir no herói (dress) é com os montadores de items/wearing/: um script por tipo de peça
## (roupa feita da pele, capacete sob medida, arma, chip, dispositivo de pulso, acessório),
## tentados na ordem de items/wearing/mounters.gd. Os encaixes padrão por tipo ficam em
## items/wearing/mount_points.gd.

const METAL := Color(0.72, 0.74, 0.78)
## Tinta de ferramenta de obra, gasta, e peças das armas improvisadas.
const TOOL_YELLOW := Color(0.74, 0.58, 0.16)
const TOOL_RED := Color(0.62, 0.2, 0.12)
const RUBBER := Color(0.12, 0.12, 0.13)
const GUNMETAL := Color(0.3, 0.31, 0.33)
const BRASS := Color(0.72, 0.56, 0.28)
const TAPE := Color(0.22, 0.24, 0.27)
const WOOD := Color(0.5, 0.33, 0.18)
const ATTACH_META := DressContext.ATTACH_META

const DressContext := preload("res://items/wearing/dress_context.gd")
const Mounters := preload("res://items/wearing/mounters.gd")
const MountPoints := preload("res://items/wearing/mount_points.gd")
const SkinGlue := preload("res://items/skin_glue.gd")
const Headgear := preload("res://items/headgear.gd")
const Gadgets := preload("res://items/gadgets.gd")
const RigProfile := preload("res://characters/rig_profile.gd")


## Modelo 3D do item (centrado na origem; armas com o cabo na origem e a ponta para +Y).
static func build(item: Dictionary) -> Node3D:
	var def := ItemDB.def(item)
	var look: String = def.get("look", "")
	var color: Color = def.get("color", METAL)
	var shine := ItemDB.rarity_color(item) if item.get("rarity", "common") != "common" else Color.BLACK
	var root := Node3D.new()
	if def.get("model") is PackedScene:
		var model: Node3D = def.model.instantiate()
		model.scale = Vector3.ONE * float(def.get("model_scale", 1.0))
		model.rotation_degrees = def.get("model_rotation", Vector3.ZERO)
		model.position = def.get("model_offset", Vector3.ZERO)
		root.add_child(model)
		if shine != Color.BLACK:
			DressContext.glow(model, shine)
		return root
	match look:
		"sword":
			_box(root, Vector3(0.07, 0.72, 0.02), Vector3(0, 0.5, 0), METAL, shine)
			_box(root, Vector3(0.24, 0.04, 0.06), Vector3(0, 0.13, 0), WOOD.darkened(0.3))
			_box(root, Vector3(0.045, 0.2, 0.045), Vector3(0, 0.02, 0), WOOD)
		"dagger":
			_box(root, Vector3(0.06, 0.36, 0.02), Vector3(0, 0.3, 0), METAL, shine)
			_box(root, Vector3(0.16, 0.035, 0.05), Vector3(0, 0.11, 0), WOOD.darkened(0.3))
			_box(root, Vector3(0.04, 0.16, 0.04), Vector3(0, 0.02, 0), WOOD)
		"axe":
			_box(root, Vector3(0.05, 0.8, 0.05), Vector3(0, 0.3, 0), WOOD)
			_box(root, Vector3(0.28, 0.24, 0.035), Vector3(0.12, 0.6, 0), METAL, shine)
		"hammer":
			_box(root, Vector3(0.05, 0.8, 0.05), Vector3(0, 0.3, 0), WOOD)
			_box(root, Vector3(0.34, 0.18, 0.18), Vector3(0, 0.66, 0), METAL.darkened(0.15), shine)
		# Armas de longe: ferramentas de obra viradas arma. Cabo (onde a mão segura) na origem,
		# cano para +Y e o cabo descendo para +Z (na mão, com o giro do encaixe, o cano aponta
		# para a frente e o cabo para baixo).
		"bow":
			_nail_gun(root, shine)
		"longbow":
			_rivet_rifle(root, shine)
		"crossbow":
			_nail_launcher(root, shine)
		"pistol":
			_pistol(root, shine)
		"rifle":
			_hunting_rifle(root, shine)
		"shotgun":
			_sawed_off(root, shine)
		"ammo_box":
			_ammo_box(root, color)
		"grenade":
			_grenade(root)
		"material":
			_material_pile(root, String(def.get("ammo_type", "metal")), color)
		"book":
			# Caderno de capa dura com as folhas aparecendo e um elástico.
			_box(root, Vector3(0.16, 0.035, 0.22), Vector3(0, 0.018, 0), color, shine)
			_box(root, Vector3(0.15, 0.025, 0.205), Vector3(0.006, 0.018, 0), Color(0.9, 0.86, 0.75))
			_box(root, Vector3(0.012, 0.04, 0.225), Vector3(0.06, 0.018, 0), Color(0.12, 0.1, 0.09))
		# Capuz, capacetes e máscara: no chão e na vitrine, numa cabeça padrão (vestido, cada um
		# é montado sob medida para a cabeça do corpo; ver Headgear).
		"hood", "helmet", "hardhat", "gasmask", "riot":
			root.add_child(Headgear.build(look, Headgear.DEFAULT_FIT, color, shine))
		"vest":
			_box(root, Vector3(0.31, 0.36, 0.21), Vector3.ZERO, color, shine)
		"plate":
			# No herói só as ombreiras são peça; o resto pinta o corpo.
			_box(root, Vector3(0.14, 0.08, 0.2), Vector3(0.2, 0.0, 0), color.darkened(0.1), shine)
			_box(root, Vector3(0.14, 0.08, 0.2), Vector3(-0.2, 0.0, 0), color.darkened(0.1), shine)
		"legs":
			_box(root, Vector3(0.11, 0.34, 0.11), Vector3.ZERO, color, shine)
		"boots":
			_box(root, Vector3(0.12, 0.1, 0.2), Vector3(0, 0.04, 0.05), color, shine)
		"amulet":
			_box(root, Vector3(0.09, 0.09, 0.03), Vector3.ZERO, color, color)
		"ring":
			_box(root, Vector3(0.08, 0.08, 0.02), Vector3.ZERO, color, color)
		"chip":
			root.add_child(Gadgets.chip(color, shine))
		"wristdev":
			root.add_child(Gadgets.wrist_device(Vector2(0.03, 0.026), color, shine))
		"pouch":
			_box(root, Vector3(0.16, 0.18, 0.12), Vector3.ZERO, color, shine)
		"coins":
			_coins(root, color, int(item.get("amount", 10)))
		"backpack":
			var size: float = 1.15 if def.get("capacity", 0) > 12 else 1.0
			_box(root, Vector3(0.36, 0.4, 0.2) * size, Vector3.ZERO, color, shine)
			_box(root, Vector3(0.38, 0.1, 0.22) * size, Vector3(0, 0.18, 0.01) * size, color.darkened(0.2))
	return root


## Veste o modelo com os itens de `visual` ([{id, rarity}]), trocando o que havia antes.
## Cada peça vai para o montador do tipo dela (items/wearing/mounters.gd); aqui só prepara o
## esqueleto e, no fim, esconde as partes cobertas e cola as peças na pele.
static func dress(model: Node, visual: Array) -> void:
	var skeletons := model.find_children("*", "Skeleton3D", true, false) if model else []
	if skeletons.is_empty():
		return
	var skeleton: Skeleton3D = skeletons[0]
	RigProfile.normalize(skeleton)
	for child in skeleton.get_children():
		if child.has_meta(ATTACH_META):
			child.queue_free()
	DressContext.Headgear.release_hair(skeleton)
	hide_model_weapons(model)
	# A mochila do próprio modelo dá lugar à mochila equipada.
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false, false):
		if mesh.name.to_lower().contains("backpack"):
			mesh.visible = false
	var ctx := DressContext.new(skeleton, _reference_pose(model, skeleton))
	for entry: Dictionary in _dressing_order(visual):
		var def := ItemDB.def(entry)
		for part: String in def.get("hide_body", []):
			ctx.hidden[part] = true
		Mounters.dress(ctx, def, entry)
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false, false):
		if mesh.has_meta(ATTACH_META):
			continue
		# Parte do corpo pelos pesos da pele (vale para qualquer modelo, não só pelo nome da malha).
		var part := RigProfile.body_part(mesh, skeleton)
		if part in ["body", "legs", "feet"]:
			# Tira a pintura de armadura de versões antigas (hoje armadura é peça).
			mesh.material_overlay = null
			mesh.visible = not ctx.hidden.has(part)
	# Peças presas em osso coladas na pele: dobram junto com o corpo (joelho, tornozelo, cintura).
	SkinGlue.glue(skeleton, ctx.pose, ctx.glued)
	WeaponCarry.set_drawn(model, model.get_meta("drawn_weapon", "melee"))


## Roupa primeiro, depois a mochila (as alças passam por cima do colete) e por fim as armas (a das
## costas vai para o lado da mochila).
static func _dressing_order(visual: Array) -> Array:
	var stages: Array = [[], [], []]
	for entry: Dictionary in visual:
		if not ItemDB.has(entry.get("id", "")):
			continue
		var slot: String = ItemDB.def(entry).get("slot", "")
		(stages[1 if slot == "bag" else (2 if WeaponCarry.WEAPON_SLOTS.has(slot) else 0)] as Array).append(entry)
	return stages[0] + stages[1] + stages[2]


## Encaixe no corpo [osso, posição, rotação] (MountPoints): o da ficha, se ligado, senão o
## padrão do tipo. Vazio = não vai preso no corpo.
static func mount_of(def: Dictionary) -> Array:
	return MountPoints.of(def)


## Pose de cada osso no 1º quadro da animação "Idle" (a pose em que as peças foram ajustadas).
## Sem "Idle", usa a pose de descanso do esqueleto.
static func _reference_pose(model: Node, skeleton: Skeleton3D) -> Array[Transform3D]:
	var anim: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var previous := ""
	var position := 0.0
	var use_idle := anim != null and anim.has_animation("Idle") and anim.is_inside_tree()
	if use_idle:
		previous = anim.current_animation
		position = anim.current_animation_position if previous else 0.0
		anim.play("Idle")
		anim.seek(0.0, true)
	var pose: Array[Transform3D] = []
	for i in skeleton.get_bone_count():
		pose.append(skeleton.get_bone_global_pose(i) if use_idle else skeleton.get_bone_global_rest(i))
	if use_idle:
		if previous:
			anim.play(previous)
			anim.seek(position, true)
		else:
			anim.stop()
	return pose


## Esconde armas que já vêm no modelo do personagem (WeaponCarry.MODEL_WEAPON_MESHES).
static func hide_model_weapons(model: Node) -> void:
	if model == null:
		return
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.has_meta(ATTACH_META) or mesh.get_parent() is BoneAttachment3D:
			continue
		var lower := String(mesh.name).to_lower()
		for word: String in WeaponCarry.MODEL_WEAPON_MESHES:
			if lower == word or lower.begins_with(word + "_") or lower.ends_with("_" + word):
				mesh.visible = false


## Montinho de parafusos (o dinheiro do jogo): mais moedas quanto maior a quantia, umas
## empilhadas e outras espalhadas em volta. Sempre igual para a mesma quantia.
static func _coins(root: Node3D, color: Color, amount: int) -> void:
	var count := clampi(3 + int(sqrt(float(maxi(amount, 1)))), 4, 14)
	var rng := RandomNumberGenerator.new()
	rng.seed = amount
	var coin := CylinderMesh.new()
	coin.top_radius = 0.055
	coin.bottom_radius = 0.055
	coin.height = 0.018
	coin.radial_segments = 14
	coin.rings = 1
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.9
	material.roughness = 0.3
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.25
	coin.material = material
	var stack := mini(count / 2, 5)
	for i in count:
		var mesh := MeshInstance3D.new()
		mesh.mesh = coin
		if i < stack:
			# Pilha no meio, meio torta.
			mesh.position = Vector3(rng.randf_range(-0.012, 0.012), 0.009 + i * 0.019, rng.randf_range(-0.012, 0.012))
			mesh.rotation = Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.06, 0.06))
		else:
			var angle := rng.randf() * TAU
			var radius := rng.randf_range(0.1, 0.2)
			mesh.position = Vector3(cos(angle) * radius, 0.012, sin(angle) * radius)
			mesh.rotation = Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
		root.add_child(mesh)


## Pistola 9mm velha: ferrolho escuro gasto, cabo com fita.
static func _pistol(root: Node3D, shine: Color) -> void:
	_part(root, Vector3(0.04, 0.2, 0.05), Vector3(0, 0.07, -0.06), GUNMETAL.darkened(0.2), shine)
	_part(root, Vector3(0.036, 0.19, 0.03), Vector3(0, 0.065, -0.025), GUNMETAL)
	_part(root, Vector3(0.016, 0.02, 0.016), Vector3(0, 0.175, -0.065), RUBBER)
	_part(root, Vector3(0.038, 0.05, 0.12), Vector3(0, -0.005, 0.03), RUBBER, Color.BLACK, -14.0)
	_part(root, Vector3(0.042, 0.025, 0.04), Vector3(0, -0.01, 0.06), TAPE, Color.BLACK, -14.0)
	_part(root, Vector3(0.01, 0.05, 0.035), Vector3(0, 0.035, 0.0), GUNMETAL.darkened(0.3))


## Rifle de caça: cano longo, ferrolho, luneta remendada e coronha de madeira.
static func _hunting_rifle(root: Node3D, shine: Color) -> void:
	_part(root, Vector3(0.05, 0.3, 0.06), Vector3(0, 0.08, -0.06), WOOD, shine)
	_part(root, Vector3(0.028, 0.46, 0.028), Vector3(0, 0.44, -0.08), GUNMETAL)
	_part(root, Vector3(0.045, 0.14, 0.05), Vector3(0, 0.1, -0.1), GUNMETAL.darkened(0.2))
	_part(root, Vector3(0.03, 0.16, 0.03), Vector3(0, 0.12, -0.15), RUBBER)
	_part(root, Vector3(0.012, 0.03, 0.03), Vector3(0.03, 0.06, -0.1), GUNMETAL)
	_part(root, Vector3(0.045, 0.05, 0.11), Vector3(0, -0.01, 0.02), WOOD.darkened(0.15), Color.BLACK, -12.0)
	_part(root, Vector3(0.05, 0.26, 0.08), Vector3(0, -0.18, -0.04), WOOD, Color.BLACK, -5.0)
	_part(root, Vector3(0.055, 0.03, 0.1), Vector3(0, -0.31, -0.03), RUBBER)
	_part(root, Vector3(0.035, 0.04, 0.035), Vector3(0, 0.3, -0.08), TAPE)


## Escopeta de cano serrado: dois canos curtos lado a lado, coronha cortada.
static func _sawed_off(root: Node3D, shine: Color) -> void:
	_part(root, Vector3(0.06, 0.12, 0.06), Vector3(0, 0.06, -0.06), GUNMETAL.darkened(0.15), shine)
	_part(root, Vector3(0.028, 0.3, 0.028), Vector3(0.015, 0.26, -0.075), GUNMETAL)
	_part(root, Vector3(0.028, 0.3, 0.028), Vector3(-0.015, 0.26, -0.075), GUNMETAL)
	_part(root, Vector3(0.05, 0.16, 0.035), Vector3(0, 0.2, -0.045), WOOD.darkened(0.1))
	_part(root, Vector3(0.045, 0.06, 0.12), Vector3(0, -0.02, 0.02), WOOD, Color.BLACK, -14.0)
	_part(root, Vector3(0.05, 0.1, 0.07), Vector3(0, -0.07, -0.03), WOOD.darkened(0.2), Color.BLACK, -8.0)
	_part(root, Vector3(0.06, 0.03, 0.065), Vector3(0, 0.13, -0.065), TAPE)


## Caixa de munição: caixinha de papelão/metal com a cor do tipo e uma faixa escura.
static func _ammo_box(root: Node3D, color: Color) -> void:
	_box(root, Vector3(0.2, 0.1, 0.13), Vector3(0, 0.05, 0), color)
	_box(root, Vector3(0.205, 0.03, 0.135), Vector3(0, 0.07, 0), color.darkened(0.45))
	_box(root, Vector3(0.06, 0.012, 0.04), Vector3(0.05, 0.105, 0), BRASS)


## Punhado de material da base: chapas tortas (metal), tábuas (madeira) ou placas
## esverdeadas (fibra de vidro).
static func _material_pile(root: Node3D, type: String, color: Color) -> void:
	match type:
		"madeira":
			_box(root, Vector3(0.42, 0.04, 0.09), Vector3(0, 0.02, -0.05), color, Color.BLACK, Vector3(0, 12, 0))
			_box(root, Vector3(0.4, 0.04, 0.08), Vector3(0, 0.06, 0.04), color.darkened(0.15), Color.BLACK, Vector3(0, -8, 0))
			_box(root, Vector3(0.38, 0.04, 0.08), Vector3(0.02, 0.1, 0.0), color.lightened(0.08), Color.BLACK, Vector3(0, 25, 0))
		"fibra":
			_box(root, Vector3(0.3, 0.02, 0.24), Vector3(0, 0.02, 0), color, Color.BLACK, Vector3(0, 10, 4))
			_box(root, Vector3(0.28, 0.02, 0.22), Vector3(0.02, 0.05, 0.02), color.lightened(0.1), Color.BLACK, Vector3(0, -15, -3))
		_:
			_box(root, Vector3(0.3, 0.015, 0.22), Vector3(0, 0.02, 0), color, Color.BLACK, Vector3(0, 0, 6))
			_box(root, Vector3(0.26, 0.015, 0.2), Vector3(0.02, 0.05, 0.01), color.darkened(0.2), Color.BLACK, Vector3(8, 30, -5))
			_box(root, Vector3(0.05, 0.05, 0.24), Vector3(-0.08, 0.08, 0), color.darkened(0.35))


## Granada caseira: lata verde com fita, pavio e anel.
static func _grenade(root: Node3D) -> void:
	_box(root, Vector3(0.08, 0.11, 0.08), Vector3(0, 0.055, 0), Color(0.3, 0.4, 0.25))
	_box(root, Vector3(0.085, 0.025, 0.085), Vector3(0, 0.05, 0), TAPE)
	_box(root, Vector3(0.03, 0.035, 0.03), Vector3(0, 0.125, 0), GUNMETAL)
	_box(root, Vector3(0.006, 0.05, 0.006), Vector3(0.012, 0.16, 0), Color(0.6, 0.5, 0.35))
	_box(root, Vector3(0.035, 0.035, 0.006), Vector3(-0.025, 0.135, 0), METAL)


## Peça de arma no espaço dela: tamanho e posição em (lado, frente, baixo).
static func _part(root: Node3D, size: Vector3, pos: Vector3, color: Color, glow := Color.BLACK, tilt := 0.0) -> void:
	_box(root, size, pos, color, glow, Vector3(tilt, 0, 0))


## Pistola de pregos (pregador pneumático): corpo amarelo gasto, bico de aço, pente de pregos
## em fita e a mangueira de ar cortada atrás.
static func _nail_gun(root: Node3D, shine: Color) -> void:
	_part(root, Vector3(0.065, 0.24, 0.085), Vector3(0, 0.06, -0.075), TOOL_YELLOW, shine)
	_part(root, Vector3(0.07, 0.07, 0.07), Vector3(0, -0.06, -0.07), TOOL_YELLOW.darkened(0.25))
	_part(root, Vector3(0.04, 0.09, 0.045), Vector3(0, 0.22, -0.09), GUNMETAL)
	_part(root, Vector3(0.05, 0.02, 0.06), Vector3(0, 0.27, -0.08), GUNMETAL.darkened(0.3))
	_part(root, Vector3(0.05, 0.06, 0.13), Vector3(0, -0.01, 0.02), RUBBER, Color.BLACK, -12.0)
	_part(root, Vector3(0.055, 0.03, 0.05), Vector3(0, 0.0, 0.07), TAPE, Color.BLACK, -12.0)
	_part(root, Vector3(0.022, 0.2, 0.035), Vector3(0, 0.09, -0.015), BRASS, Color.BLACK, 8.0)
	_part(root, Vector3(0.012, 0.03, 0.04), Vector3(0, 0.035, -0.02), GUNMETAL)
	_part(root, Vector3(0.025, 0.07, 0.025), Vector3(0, -0.11, -0.06), RUBBER, Color.BLACK, 20.0)


## Rifle de rebites: rebitadeira com cano de cano d'água, coronha de madeira e fita isolante.
static func _rivet_rifle(root: Node3D, shine: Color) -> void:
	_part(root, Vector3(0.07, 0.26, 0.09), Vector3(0, 0.08, -0.08), TOOL_RED, shine)
	_part(root, Vector3(0.036, 0.34, 0.036), Vector3(0, 0.36, -0.1), GUNMETAL)
	_part(root, Vector3(0.05, 0.04, 0.05), Vector3(0, 0.5, -0.1), GUNMETAL.darkened(0.3))
	_part(root, Vector3(0.045, 0.05, 0.045), Vector3(0, 0.3, -0.1), TAPE)
	_part(root, Vector3(0.05, 0.06, 0.12), Vector3(0, -0.01, 0.02), RUBBER, Color.BLACK, -12.0)
	_part(root, Vector3(0.055, 0.24, 0.07), Vector3(0, -0.17, -0.06), WOOD, Color.BLACK, -6.0)
	_part(root, Vector3(0.06, 0.04, 0.1), Vector3(0, -0.29, -0.04), WOOD.darkened(0.3))
	_part(root, Vector3(0.024, 0.16, 0.04), Vector3(0, 0.12, -0.02), BRASS, Color.BLACK, 6.0)
	_part(root, Vector3(0.03, 0.06, 0.03), Vector3(0, 0.12, -0.14), GUNMETAL)


## Lança-pregos: pregador grande com cilindro de gás (botijão verde) amarrado embaixo do cano.
static func _nail_launcher(root: Node3D, shine: Color) -> void:
	_part(root, Vector3(0.085, 0.3, 0.1), Vector3(0, 0.08, -0.085), TOOL_YELLOW.darkened(0.15), shine)
	_part(root, Vector3(0.05, 0.16, 0.05), Vector3(0, 0.3, -0.1), GUNMETAL)
	_part(root, Vector3(0.065, 0.03, 0.065), Vector3(0, 0.38, -0.1), GUNMETAL.darkened(0.3))
	_part(root, Vector3(0.075, 0.22, 0.075), Vector3(0, 0.17, 0.0), Color(0.22, 0.4, 0.26))
	_part(root, Vector3(0.08, 0.025, 0.08), Vector3(0, 0.12, 0.0), TAPE)
	_part(root, Vector3(0.08, 0.025, 0.08), Vector3(0, 0.23, 0.0), TAPE)
	_part(root, Vector3(0.05, 0.06, 0.13), Vector3(0, -0.02, 0.03), RUBBER, Color.BLACK, -12.0)
	_part(root, Vector3(0.03, 0.16, 0.03), Vector3(0, -0.13, -0.06), GUNMETAL, Color.BLACK, -10.0)
	_part(root, Vector3(0.06, 0.03, 0.09), Vector3(0, -0.21, -0.05), RUBBER)


static func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, glow := Color.BLACK,
		rotation_deg := Vector3.ZERO) -> void:
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if glow != Color.BLACK:
		material.emission_enabled = true
		material.emission = glow
		material.emission_energy_multiplier = 0.6
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = pos
	mesh.rotation_degrees = rotation_deg
	parent.add_child(mesh)
