extends RefCounted
## Perfil de esqueleto: deixa QUALQUER boneco humanoide (Quaternius, Mixamo, Unreal, Unity/
## humanoide genérico) com os nomes de osso do jogo ("Foot.L", "UpperArm.R"...). Renomeia os
## ossos do esqueleto e os nomes de ligação das peles na carga — assim animações, pés grudados,
## roupa, armas e IK funcionam sem código por modelo.
##
## Também diz que parte do corpo cada malha é (corpo, pernas, pés, cabeça) pelos pesos da pele,
## não pelo nome da malha.
##
## Carregado por caminho (preload), sem class_name.

## Nome do jogo -> apelidos conhecidos (sem prefixo; comparação sem maiúsculas, "_", "." e "-").
const ALIASES := {
	"Body": ["Hips", "pelvis", "Bip01Pelvis", "hip"],
	"Abdomen": ["Spine", "spine01", "Spine_01"],
	"Torso": ["Spine1", "spine02", "Chest"],
	"Chest": ["Spine2", "spine03", "UpperChest"],
	"Neck": ["Neck", "neck01"],
	"Head": ["Head"],
	"Shoulder.L": ["LeftShoulder", "claviclel", "shoulderl", "LeftCollar"],
	"UpperArm.L": ["LeftArm", "upperarml", "LeftUpperArm", "arml"],
	"LowerArm.L": ["LeftForeArm", "lowerarml", "LeftLowerArm", "forearml"],
	"Wrist.L": ["LeftHand", "handl"],
	"Shoulder.R": ["RightShoulder", "clavicler", "shoulderr", "RightCollar"],
	"UpperArm.R": ["RightArm", "upperarmr", "RightUpperArm", "armr"],
	"LowerArm.R": ["RightForeArm", "lowerarmr", "RightLowerArm", "forearmr"],
	"Wrist.R": ["RightHand", "handr"],
	"UpperLeg.L": ["LeftUpLeg", "thighl", "LeftUpperLeg", "upperlegl"],
	"LowerLeg.L": ["LeftLeg", "calfl", "LeftLowerLeg", "shinl", "lowerlegl"],
	"Foot.L": ["LeftFoot", "footl"],
	"UpperLeg.R": ["RightUpLeg", "thighr", "RightUpperLeg", "upperlegr"],
	"LowerLeg.R": ["RightLeg", "calfr", "RightLowerLeg", "shinr", "lowerlegr"],
	"Foot.R": ["RightFoot", "footr"],
}
## Prefixos comuns que somem antes de comparar.
const PREFIXES := ["mixamorig", "bip01", "def", "cc_base_", "armature"]

## Ossos de cada parte do corpo (para achar a parte de uma malha pelos pesos).
const PARTS := {
	"feet": ["Foot.L", "Foot.R"],
	"legs": ["UpperLeg.L", "UpperLeg.R", "LowerLeg.L", "LowerLeg.R"],
	"head": ["Head", "Neck"],
}
const NORMALIZED_META := "rig_normalized"


## Renomeia os ossos de `skeleton` para os nomes do jogo (uma vez por esqueleto).
static func normalize(skeleton: Skeleton3D) -> void:
	if skeleton == null or skeleton.has_meta(NORMALIZED_META):
		return
	skeleton.set_meta(NORMALIZED_META, true)
	var renames := {}
	for game_name: String in ALIASES:
		if skeleton.find_bone(game_name) != -1:
			continue
		var wanted := [_plain(game_name)]
		for alias: String in ALIASES[game_name]:
			wanted.append(_plain(alias))
		for bone in skeleton.get_bone_count():
			var current := skeleton.get_bone_name(bone)
			if renames.has(current) or ALIASES.has(current):
				continue
			if _plain(current) in wanted:
				renames[current] = game_name
				break
	if renames.is_empty():
		return
	for old: String in renames:
		skeleton.set_bone_name(skeleton.find_bone(old), renames[old])
	# A pele liga pelos nomes: troca nas ligações também (cópia, para não mexer no recurso salvo).
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null:
			continue
		var skin := mesh.skin.duplicate() as Skin
		for bind in skin.get_bind_count():
			var bind_name := String(skin.get_bind_name(bind))
			if renames.has(bind_name):
				skin.set_bind_name(bind, renames[bind_name])
		mesh.skin = skin


## Normaliza todos os esqueletos dentro de `model`.
static func normalize_model(model: Node) -> void:
	if model == null:
		return
	for skeleton: Skeleton3D in model.find_children("*", "Skeleton3D", true, false):
		normalize(skeleton)


## Parte do corpo de uma malha com pele: "feet", "legs", "head" ou "body" (maior soma de pesos).
## Guarda o resultado na malha.
static func body_part(mesh: MeshInstance3D, skeleton: Skeleton3D) -> String:
	if mesh.has_meta("body_part"):
		return mesh.get_meta("body_part")
	var part := "body"
	# Na malha também: a mesma serve a muitos corpos, e lê-la de volta da placa de vídeo é caro.
	if mesh.mesh and mesh.skin and mesh.mesh.has_meta("body_part"):
		part = mesh.mesh.get_meta("body_part")
	elif mesh.mesh and mesh.skin:
		var totals := {"feet": 0.0, "legs": 0.0, "head": 0.0, "body": 0.0}
		var bind_part := []
		for bind in mesh.skin.get_bind_count():
			var bone_name := String(mesh.skin.get_bind_name(bind))
			if bone_name.is_empty() and mesh.skin.get_bind_bone(bind) >= 0:
				bone_name = skeleton.get_bone_name(mesh.skin.get_bind_bone(bind))
			var found := "body"
			for key: String in PARTS:
				if bone_name in PARTS[key]:
					found = key
			bind_part.append(found)
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			if arrays[Mesh.ARRAY_BONES] == null:
				continue
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			for i in bones.size():
				if bones[i] < bind_part.size():
					totals[bind_part[bones[i]]] += weights[i]
		var best := 0.0
		for key: String in totals:
			if totals[key] > best:
				best = totals[key]
				part = key
		mesh.mesh.set_meta("body_part", part)
	# Nome da malha ainda vale como dica quando os pesos empatam com o corpo (modelos simples).
	var lower := String(mesh.name).to_lower()
	for key: String in ["feet", "legs", "head"]:
		if lower.ends_with(key):
			part = key
	mesh.set_meta("body_part", part)
	return part


static func _plain(bone_name: String) -> String:
	var plain := bone_name.to_lower()
	for prefix: String in PREFIXES:
		if plain.begins_with(prefix):
			plain = plain.substr(prefix.length())
	for mark in ["_", ".", "-", ":", " "]:
		plain = plain.replace(mark, "")
	return plain
