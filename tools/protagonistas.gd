extends SceneTree
## Monta as peças dos protagonistas a partir dos pacotes "Ultimate Modular Men/Women" do
## Quaternius (CC0, mesmo esqueleto modular):
##  - assets/characters/Woman.scn: corpo feminino básico (camiseta e calça) com os ossos
##    renomeados para os nomes do nosso esqueleto masculino (Body, Wrist, Index2..4), assim
##    equipamento, mira, golpe e chip funcionam igual; as animações dela vêm de
##    assets/animations/ual_humanoid_f.res (tools/retarget_ual.gd com UAL_TARGET).
##  - assets/characters/looks/*.res: cabeças com cada cabelo (a cabeça de outro modelo do
##    pacote, que é modular) e barbas (pedaços das cabeças do pacote), com a pele (Skin) junto.
##
## godot --headless --path . -s tools/protagonistas.gd -- <pasta modular_women com os .glb>

const LegsOnPelvis := preload("res://tools/pernas_na_bacia.gd")
const OUT := "res://assets/characters/looks/"
const WOMAN := "res://assets/characters/Woman.scn"
const WOMAN_SOURCE := "res://assets/characters/Woman_Casual.glb"
## Cabelos masculinos: id -> modelo de onde vem a cabeça.
const MALE_HAIR := {
	"m_curto": "res://assets/characters/Adventurer.glb",
	"m_surfista": "res://assets/characters/Beach.glb",
	"m_social": "res://assets/characters/Suit.glb",
	"m_topete": "res://assets/characters/Casual_Hoodie.glb",
	"m_raspado": "res://assets/characters/Casual_2.glb",
	"m_moicano": "res://assets/characters/Punk.glb",
}
## Cabelos femininos: id -> arquivo do pacote feminino; superfícies (material) que saem.
const FEMALE_HAIR := {
	"f_longo": ["Casual.glb", []],
	"f_rabo": ["Adventurer.glb", []],
	"f_solto": ["Soldier.glb", []],
	"f_chanel": ["SciFi.glb", ["Blue", "Black"]],
	"f_coque": ["Formal.glb", []],
	"f_punk": ["Punk.glb", []],
	"f_franja": ["Witch.glb", ["Purple", "Gold"]],
}
## Ossos do pacote feminino -> nomes do nosso esqueleto.
const RENAME := {
	"Hips": "Body", "Hand.L": "Wrist.L", "Hand.R": "Wrist.R",
	"Index3.L": "Index4.L", "Index2.L": "Index3.L", "Index1.L": "Index2.L",
	"Middle3.L": "Middle4.L", "Middle2.L": "Middle3.L", "Middle1.L": "Middle2.L",
	"Ring3.L": "Ring4.L", "Ring2.L": "Ring3.L", "Ring1.L": "Ring2.L",
	"Pinky3.L": "Pinky4.L", "Pinky2.L": "Pinky3.L", "Pinky1.L": "Pinky2.L",
	"Index3.R": "Index4.R", "Index2.R": "Index3.R", "Index1.R": "Index2.R",
	"Middle3.R": "Middle4.R", "Middle2.R": "Middle3.R", "Middle1.R": "Middle2.R",
	"Ring3.R": "Ring4.R", "Ring2.R": "Ring3.R", "Ring1.R": "Ring2.R",
	"Pinky3.R": "Pinky4.R", "Pinky2.R": "Pinky3.R", "Pinky1.R": "Pinky2.R",
}


## Correção da amarração da pele de cada osso (por nome) depois de deixar o esqueleto
## feminino em metros e em pé (o pacote vem em centímetros, deitado, com escala 100 no nó).
var _bind_fix := {}
## Transformação do nó do esqueleto feminino original (centímetros, deitado): vai para os vértices.
var _lift := Transform3D.IDENTITY


func _initialize() -> void:
	var women_dir := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ""
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_make_woman()
	for id: String in MALE_HAIR:
		var model: Node = (load(MALE_HAIR[id]) as PackedScene).instantiate()
		_save_head(id, _head_of(model), [], false)
		model.free()
	for id: String in FEMALE_HAIR:
		var model := _open_gltf(women_dir.path_join(FEMALE_HAIR[id][0]))
		if model == null:
			continue
		_save_head(id, _head_of(model), FEMALE_HAIR[id][1], true)
		model.free()
	_make_beards()
	quit()


func _open_gltf(path: String) -> Node:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		push_error("Não abriu " + path)
		return null
	return doc.generate_scene(state)


func _head_of(model: Node) -> MeshInstance3D:
	for node in model.find_children("*_Head", "MeshInstance3D", true, false):
		return node as MeshInstance3D
	return null


## Cópia da malha só com as superfícies (e triângulos) aceitos.
static func _copy_mesh(source: Mesh, skip_materials: Array, keep_triangle := Callable(), xform := Transform3D.IDENTITY) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for i in source.get_surface_count():
		var material := source.surface_get_material(i)
		if material and material.resource_name in skip_materials:
			continue
		var arrays := source.surface_get_arrays(i)
		if keep_triangle.is_valid():
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var kept := PackedInt32Array()
			for t in range(0, indices.size(), 3):
				if keep_triangle.call(verts[indices[t]], verts[indices[t + 1]], verts[indices[t + 2]], material):
					kept.append_array([indices[t], indices[t + 1], indices[t + 2]])
			if kept.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = kept
		if xform != Transform3D.IDENTITY:
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for v in points.size():
				points[v] = xform * points[v]
			arrays[Mesh.ARRAY_VERTEX] = points
			var turn := xform.basis.orthonormalized()
			if arrays[Mesh.ARRAY_NORMAL] != null:
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				for v in normals.size():
					normals[v] = turn * normals[v]
				arrays[Mesh.ARRAY_NORMAL] = normals
			if arrays[Mesh.ARRAY_TANGENT] != null:
				var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
				for v in range(0, tangents.size(), 4):
					var t := turn * Vector3(tangents[v], tangents[v + 1], tangents[v + 2])
					tangents[v] = t.x
					tangents[v + 1] = t.y
					tangents[v + 2] = t.z
				arrays[Mesh.ARRAY_TANGENT] = tangents
		var flags: int = (source as ArrayMesh).surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if source is ArrayMesh else 0
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh


func _renamed_skin(skin: Skin, source: Skeleton3D = null) -> Skin:
	var copy := skin.duplicate() as Skin
	for i in copy.get_bind_count():
		# Arquivo aberto em tempo de execução liga os ossos só pelo número: pega o nome no
		# esqueleto de origem (senão a correção por nome abaixo não pega e a cabeça sai do lugar).
		if String(copy.get_bind_name(i)).is_empty() and source and copy.get_bind_bone(i) >= 0:
			copy.set_bind_name(i, source.get_bone_name(copy.get_bind_bone(i)))
			copy.set_bind_bone(i, -1)
		var bind := String(copy.get_bind_name(i))
		if RENAME.has(bind):
			bind = RENAME[bind]
			copy.set_bind_name(i, bind)
		if _bind_fix.has(bind):
			copy.set_bind_pose(i, (_bind_fix[bind] as Transform3D) * copy.get_bind_pose(i) * _lift.affine_inverse())
	return copy


func _save_head(id: String, head: MeshInstance3D, skip: Array, female: bool) -> void:
	if head == null:
		push_error("Sem cabeça: " + id)
		return
	# Cabeças masculinas: sem a barba que vem no modelo (a barba é escolhida à parte).
	var keep := Callable() if female else _no_beard(head.mesh)
	var mesh := _copy_mesh(head.mesh, skip, keep, _lift if female else Transform3D.IDENTITY)
	mesh.set_meta("skin", _renamed_skin(head.skin, head.get_node_or_null(head.skeleton) as Skeleton3D) if female else head.skin.duplicate())
	print(id, ": ", ResourceSaver.save(mesh, OUT + id + ".res", ResourceSaver.FLAG_COMPRESS))


func _make_woman() -> void:
	var woman: Node3D = (load(WOMAN_SOURCE) as PackedScene).instantiate()
	woman.name = "Woman"
	var skeleton: Skeleton3D = woman.find_children("*", "Skeleton3D", true, false)[0]
	for old: String in RENAME:
		var bone := skeleton.find_bone(old)
		if bone != -1:
			skeleton.set_bone_name(bone, RENAME[old])
	# Em metros e em pé: o nó do esqueleto (CharacterArmature) vira identidade e cada osso
	# recebe a posição/rotação final, sem escala.
	var armature := skeleton.get_parent() as Node3D
	var lift := armature.transform
	_lift = lift
	var fixed: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		var old := lift * skeleton.get_bone_global_rest(bone)
		var clean := Transform3D(old.basis.orthonormalized(), old.origin)
		fixed.append(clean)
		_bind_fix[skeleton.get_bone_name(bone)] = clean.affine_inverse() * old
	for bone in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		skeleton.set_bone_rest(bone, (fixed[parent].affine_inverse() if parent != -1 else Transform3D.IDENTITY) * fixed[bone])
	skeleton.reset_bone_poses()
	LegsOnPelvis.fix_skeleton(skeleton)
	armature.transform = Transform3D.IDENTITY
	for node in woman.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.skin:
			mesh_node.skin = _renamed_skin(mesh_node.skin)
			mesh_node.mesh = _copy_mesh(mesh_node.mesh, [], Callable(), lift)
	if woman.find_child("AnimationPlayer", true, false) == null:
		var player := AnimationPlayer.new()
		player.name = "AnimationPlayer"
		woman.add_child(player)
		player.owner = woman
	_own(woman, woman)
	var packed := PackedScene.new()
	packed.pack(woman)
	print("Woman: ", ResourceSaver.save(packed, WOMAN, ResourceSaver.FLAG_COMPRESS), " cabeça y=%.2f" % skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin.y)
	woman.free()


static func _own(node: Node, root: Node) -> void:
	for child in node.get_children():
		if child.owner == null or child.owner != root:
			child.owner = root
		_own(child, root)


## Filtro que tira do cabelo os triângulos abaixo da linha dos olhos e na frente do rosto
## (barba e bigode embutidos); costeletas, nuca e coque ficam.
func _no_beard(mesh: Mesh) -> Callable:
	var eye := Vector3.ZERO
	var skin_z := 0.0
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i)
		var verts: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		var center := Vector3.ZERO
		for v in verts:
			center += v
		center /= maxf(verts.size(), 1)
		if material and material.resource_name == "Eye":
			eye = center
		elif material and material.resource_name == "Skin":
			skin_z = center.z
	var forward := signf(eye.z - skin_z)
	var below := eye.y - 0.04
	return func(a: Vector3, b: Vector3, c: Vector3, material: Material) -> bool:
		if material == null or not (material.resource_name.begins_with("Hair") or material.resource_name == "Moustache"):
			return true
		for v: Vector3 in [a, b, c]:
			if v.y > below or (v.z - skin_z) * forward < 0.0:
				return true
		return false


## Barbas: o bigode do Worker e, da cabeça do King (cabelo e barba brancos numa peça só), os
## triângulos abaixo da linha dos olhos e na frente do rosto.
func _make_beards() -> void:
	var worker: Node = (load("res://assets/characters/Worker.glb") as PackedScene).instantiate()
	var head := _head_of(worker)
	var keep_moustache := func(_a: Vector3, _b: Vector3, _c: Vector3, material: Material) -> bool:
		return material != null and material.resource_name == "Moustache"
	var moustache := _copy_mesh(head.mesh, [], keep_moustache)
	moustache.set_meta("skin", head.skin.duplicate())
	print("barba_bigode: ", ResourceSaver.save(moustache, OUT + "barba_bigode.res", ResourceSaver.FLAG_COMPRESS))
	worker.free()

	var king: Node = (load("res://assets/characters/King.glb") as PackedScene).instantiate()
	head = _head_of(king)
	var eye_y := 0.0
	var eye_z := 0.0
	var skin_z := 0.0
	var skin_min_y := INF
	for i in head.mesh.get_surface_count():
		var material := head.mesh.surface_get_material(i)
		var verts: PackedVector3Array = head.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		var center := Vector3.ZERO
		for v in verts:
			center += v
		center /= maxf(verts.size(), 1)
		if material and material.resource_name == "Eye":
			eye_y = center.y
			eye_z = center.z
		elif material and material.resource_name == "Skin":
			skin_z = center.z
			for v in verts:
				skin_min_y = minf(skin_min_y, v.y)
	var forward := signf(eye_z - skin_z)
	var below := eye_y - 0.05
	print("barba: olhos y=%.3f z=%.3f, pele z=%.3f, queixo y=%.3f, frente %+.0f" % [eye_y, eye_z, skin_z, skin_min_y, forward])
	for style: Array in [["barba_cheia", 1.0], ["barba_cavanhaque", 0.4]]:
		var width: float = style[1]
		var keep_beard := func(a: Vector3, b: Vector3, c: Vector3, material: Material) -> bool:
			if material == null or material.resource_name != "Hair_White":
				return false
			for v: Vector3 in [a, b, c]:
				if v.y > below or (v.z - skin_z) * forward < 0.0 or absf(v.x) > 0.1 * width:
					return false
			return true
		var beard := _copy_mesh(head.mesh, [], keep_beard)
		beard.set_meta("skin", head.skin.duplicate())
		print(style[0], ": ", beard.get_surface_count(), " ", ResourceSaver.save(beard, OUT + String(style[0]) + ".res", ResourceSaver.FLAG_COMPRESS))
	king.free()
