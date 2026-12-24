class_name Characters
extends RefCounted
## Personagens de cada máquina (até MAX): nome, visual (modelo do corpo e cor do chip pirata),
## inventário e progressão. Ficam no save da máquina (SaveService) e cada um do sofá escolhe o
## seu ao apertar Start no mundo. As regras e listas ficam aqui; o save, no SaveService.

const MAX := 5
## Modelos de corpo que o jogador pode escolher (id do arquivo em assets/characters -> nome).
## Os das criaturas (Punk, Casual_Hoodie, Casual_2) ficam de fora para não confundir, e os que
## já vêm com arma, capacete ou coroa no modelo (Swat, Worker, Farmer, King) também: atrapalham
## o equipamento. Personagem salvo com um deles vira o primeiro da lista (Andarilho).
## "Woman" é o corpo feminino básico (assets/characters/Woman.scn, tools/protagonistas.gd); o
## Andarilho perdeu a mochila que vinha presa no modelo.
const MODELS := {
	"Adventurer": "Homem",
	"Woman": "Mulher",
}
const FEMALE_MODELS := ["Woman"]
const MODEL_FILES := {"Woman": "res://assets/characters/Woman.scn"}
## Animações do corpo feminino (o mesmo da UAL, transferido para as proporções dela).
const FEMALE_ANIMS := "res://assets/animations/ual_humanoid_f.res"
const FEMALE_MIXAMO := "res://assets/animations/mixamo_humanoid_f.res"

## Aparência ("look" na ficha): cabelo, barba, tom de pele e cor do cabelo. Cabelo e barba são
## peças em assets/characters/looks (cabeça com o cabelo, barba presa na cabeça).
const LOOKS := "res://assets/characters/looks/"
const HAIRS_MALE := ["m_curto", "m_raspado", "m_topete", "m_social", "m_surfista", "m_moicano"]
const HAIRS_FEMALE := ["f_longo", "f_rabo", "f_solto", "f_chanel", "f_coque", "f_punk", "f_franja"]
const HAIR_NAMES := {
	"m_curto": "curto", "m_raspado": "coque", "m_topete": "topete", "m_social": "penteado",
	"m_surfista": "médio", "m_moicano": "moicano", "f_longo": "longo", "f_rabo": "rabo de cavalo",
	"f_solto": "solto", "f_chanel": "chanel", "f_coque": "coque", "f_punk": "punk", "f_franja": "franja",
}
const BEARDS := ["", "barba_bigode", "barba_cavanhaque", "barba_cheia"]
const BEARD_NAMES := ["sem barba", "bigode", "cavanhaque", "barba cheia"]
const SKIN_TONES: Array[Color] = [
	Color("#f0cfae"), Color("#d9ab84"), Color("#c08a60"), Color("#9a6842"), Color("#74492c"), Color("#4e2f1d"),
]
const SKIN_NAMES := ["clara", "média clara", "média", "morena", "parda escura", "negra"]
## Cor 0 = a do próprio cabelo do modelo.
const HAIR_COLORS: Array[Color] = [
	Color(0, 0, 0, 0), Color("#1d1a18"), Color("#3a2618"), Color("#6b4426"), Color("#b08a4e"),
	Color("#8a3b1c"), Color("#9a9a96"),
]
const HAIR_COLOR_NAMES := ["natural", "preto", "castanho escuro", "castanho", "loiro", "ruivo", "grisalho"]
## Materiais que contam como cabelo (pintados com a cor do cabelo; só na cabeça e na barba).
const HAIR_MATERIALS := ["Hair", "Hair_Blond", "Hair_Brown", "Hair_Black", "Hair_White", "Eyebrows",
	"Moustache", "Red", "Pink"]
static var _paint_cache := {}
## Cor do chip pirata (luzinha na cabeça do herói).
const CHIP_COLORS: Array[Color] = [
	Color(0.2, 0.95, 1.0), Color(1.0, 0.3, 0.75), Color(1.0, 0.75, 0.2),
	Color(0.4, 1.0, 0.45), Color(1.0, 0.25, 0.2), Color(0.65, 0.4, 1.0),
]
const CHIP_COLOR_NAMES := ["ciano", "magenta", "âmbar", "verde", "vermelho", "roxo"]
## Nomes sugeridos, por corpo.
const NAMES_MALE := [
	"Zé Parafuso", "Tico Fusível", "Biu Gambiarra", "Juca Sucata", "Tonho Prego", "Kiko Rebite",
	"Neno Pistão", "Cris Ferrugem", "Lelo Antena", "Ramón Bujía", "Chico Radiador", "Nico Alicate",
]
const NAMES_FEMALE := [
	"Nina Solda", "Dandara Chip", "Lia Faísca", "Rita Neon", "Mari Curto", "Jussara Cabo",
	"Duda Bateria", "Lola Tornillo", "Inés Válvula", "Tina Bobina", "Bela Resistor", "Carmen Turbina",
]
const NAME_MAX := 20

## Testes e mundos sem tela de escolha: entra direto com o último personagem da vaga.
static func auto_pick() -> bool:
	return Engine.get_meta("auto_pick_character", false)


static func set_auto_pick(on: bool) -> void:
	Engine.set_meta("auto_pick_character", on)


## Ficha nova (ainda sem inventário: o jogo dá o kit inicial ao nascer).
static func create(name := "", model := "", chip_color := -1) -> Dictionary:
	var body: String = model if model else String(MODELS.keys().pick_random())
	return sanitize({
		"id": "%08x%06x" % [Time.get_unix_time_from_system(), randi() % 0x1000000],
		"name": name if name else random_name(body),
		"model": body,
		"chip_color": chip_color if chip_color >= 0 else randi() % CHIP_COLORS.size(),
		"look": {"hair": randi() % 32, "beard": randi() % BEARDS.size(), "skin": randi() % SKIN_TONES.size(), "hair_color": 0},
		"created_at": Time.get_unix_time_from_system(),
	})


## Confere a ficha (vinda do save ou da rede): nome limpo, modelo e cor que existem.
static func sanitize(data: Dictionary) -> Dictionary:
	var clean := data.duplicate()
	var name := String(data.get("name", "")).strip_edges().left(NAME_MAX)
	clean["name"] = name if name else "Herói"
	if not MODELS.has(data.get("model", "")):
		clean["model"] = MODELS.keys()[0]
	clean["chip_color"] = clampi(int(data.get("chip_color", 0)), 0, CHIP_COLORS.size() - 1)
	clean["look"] = sanitize_look(clean.model, data.get("look", {}))
	return clean


## Aparência dentro do que existe para o corpo escolhido (o cabelo dá a volta na lista).
static func sanitize_look(model: String, look: Variant) -> Dictionary:
	var raw: Dictionary = look if look is Dictionary else {}
	return {
		"hair": wrapi(int(raw.get("hair", 0)), 0, hairs_for(model).size()),
		"beard": 0 if is_female(model) else clampi(int(raw.get("beard", 0)), 0, BEARDS.size() - 1),
		"skin": clampi(int(raw.get("skin", 1)), 0, SKIN_TONES.size() - 1),
		"hair_color": clampi(int(raw.get("hair_color", 0)), 0, HAIR_COLORS.size() - 1),
	}


static func is_female(model: String) -> bool:
	return model in FEMALE_MODELS


static func hairs_for(model: String) -> Array:
	return HAIRS_FEMALE if is_female(model) else HAIRS_MALE


## Texto curto da aparência ("cabelo longo · pele morena · ...").
static func look_text(data: Dictionary) -> String:
	var model := String(data.get("model", ""))
	var look := sanitize_look(model, data.get("look", {}))
	var parts := [Txt.t("cabelo %s") % Txt.t(HAIR_NAMES[hairs_for(model)[look.hair]])]
	if not is_female(model):
		parts.append(Txt.t(BEARD_NAMES[look.beard]))
	parts.append(Txt.t("pele %s") % Txt.t(SKIN_NAMES[look.skin]))
	parts.append(Txt.t("cor %s") % Txt.t(HAIR_COLOR_NAMES[look.hair_color]))
	return " · ".join(parts)


## Modelo pronto do personagem: corpo, cabelo, barba e cores (sem chip na cabeça).
static func build_model(data: Dictionary) -> Node3D:
	var clean := sanitize(data)
	var model := model_scene(clean.model).instantiate() as Node3D
	apply_look(model, clean.model, clean.look)
	return model


static func apply_look(model: Node3D, model_id: String, look: Dictionary) -> void:
	# A mochila presa no Andarilho atrapalha o equipamento: sai.
	for node in model.find_children("Backpack*", "MeshInstance3D", true, false):
		node.get_parent().remove_child(node)
		node.free()
	if is_female(model_id):
		model.set_meta("anim_libraries", {"ual": FEMALE_ANIMS, "mixamo": FEMALE_MIXAMO})
	var head: MeshInstance3D = null
	for node in model.find_children("*_Head", "MeshInstance3D", true, false):
		head = node
		break
	var painted: Array[MeshInstance3D] = []
	if head:
		var hair := load(LOOKS + String(hairs_for(model_id)[look.hair]) + ".res") as ArrayMesh
		if hair:
			head.mesh = hair
			head.skin = hair.get_meta("skin")
		painted.append(head)
		var beard_id: String = BEARDS[look.beard]
		if not beard_id.is_empty():
			var beard_mesh := load(LOOKS + beard_id + ".res") as ArrayMesh
			if beard_mesh:
				var beard := MeshInstance3D.new()
				beard.name = "Barba"
				beard.mesh = beard_mesh
				beard.skin = beard_mesh.get_meta("skin")
				head.get_parent().add_child(beard)
				beard.skeleton = head.skeleton
				painted.append(beard)
	var skin_color := SKIN_TONES[look.skin]
	var hair_color := HAIR_COLORS[look.hair_color]
	# Cor "natural": a do cabelo da cabeça escolhida, e a barba acompanha (ela vem de outro
	# modelo, com a cor dele).
	if hair_color.a == 0.0 and head and head.mesh:
		var best := 99
		for i in head.mesh.get_surface_count():
			var hair := head.mesh.surface_get_material(i) as StandardMaterial3D
			if hair == null or not hair.resource_name in HAIR_MATERIALS:
				continue
			# Prefere o cabelo (Hair*), depois outra cor de cabelo (Red do moicano), por fim a sobrancelha.
			var rank := 0 if hair.resource_name.begins_with("Hair") else (2 if hair.resource_name == "Eyebrows" else 1)
			if rank < best:
				best = rank
				hair_color = hair.albedo_color
	var natural := HAIR_COLORS[look.hair_color].a == 0.0
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		for i in mesh_node.mesh.get_surface_count():
			var base := mesh_node.mesh.surface_get_material(i) as StandardMaterial3D
			if base == null:
				continue
			var color := Color(0, 0, 0, 0)
			if base.resource_name == "Skin":
				color = skin_color
			elif base.resource_name == "Skin_Darker":
				color = skin_color.darkened(0.12)
			elif hair_color.a > 0.0 and mesh_node in painted and base.resource_name in HAIR_MATERIALS \
					and (not natural or mesh_node.name == "Barba"):
				color = hair_color
			# Todo material do corpo sai fosco (o original vinha liso e brilhava como plástico).
			mesh_node.set_surface_override_material(i, _painted(base, color))


## Fosco por tipo: pele com um tiquinho de brilho e luz de borda; cabelo e roupa quase sem reflexo.
const SKIN_ROUGHNESS := 0.78
const HAIR_ROUGHNESS := 0.9
const CLOTH_ROUGHNESS := 0.95


static func _painted(base: StandardMaterial3D, color: Color) -> StandardMaterial3D:
	var key := "%d|%s" % [base.get_instance_id(), color.to_html()]
	if not _paint_cache.has(key):
		var material := base.duplicate() as StandardMaterial3D
		if color.a > 0.0:
			material.albedo_color = color
		var skin := base.resource_name.begins_with("Skin")
		material.metallic = 0.0
		material.metallic_specular = 0.25 if skin else 0.12
		material.roughness = SKIN_ROUGHNESS if skin else (HAIR_ROUGHNESS if base.resource_name in HAIR_MATERIALS else CLOTH_ROUGHNESS)
		material.clearcoat_enabled = false
		if skin:
			# Luz atravessando a borda (orelha, nariz contra a luz): tira a cara de boneco.
			material.rim_enabled = true
			material.rim = 0.25
			material.rim_tint = 0.6
		_paint_cache[key] = material
	return _paint_cache[key]


static func names_for(model: String) -> Array:
	return NAMES_FEMALE if is_female(model) else NAMES_MALE


static func random_name(model: String) -> String:
	return names_for(model).pick_random()


## Trocou o corpo: o nome sugerido troca junto. O que o jogador escreveu fica como está.
static func name_after_swap(name: String, model: String) -> String:
	var other := NAMES_MALE if is_female(model) else NAMES_FEMALE
	return random_name(model) if name in other else name


static func model_scene(model: String) -> PackedScene:
	var id := model if MODELS.has(model) else String(MODELS.keys()[0])
	return load(MODEL_FILES.get(id, "res://assets/characters/%s.glb" % id))


static func chip_color(index: int) -> Color:
	return CHIP_COLORS[clampi(index, 0, CHIP_COLORS.size() - 1)]


## Nível salvo do personagem (para mostrar na lista).
static func level_of(data: Dictionary) -> int:
	return int(data.get("progress", {}).get("level", 1))


## Próximo/anterior modelo da lista (para as setas da personalização).
static func step_model(model: String, step: int) -> String:
	var keys := MODELS.keys()
	return keys[wrapi(keys.find(model) + step, 0, keys.size())]


## Chip pirata: luzinha na têmpora do herói, presa no osso da cabeça.
static func attach_chip(model: Node, color: Color) -> void:
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var skeleton: Skeleton3D = skeletons[0]
	var old := skeleton.get_node_or_null("ChipPirata")
	if old:
		old.free()
	var attachment := BoneAttachment3D.new()
	attachment.name = "ChipPirata"
	attachment.bone_name = "Head"
	skeleton.add_child(attachment)
	var chip := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 0.035, 0.07)
	chip.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 3.0
	chip.material_override = material
	chip.position = Vector3(0.13, 0.12, 0.02)
	attachment.add_child(chip)
