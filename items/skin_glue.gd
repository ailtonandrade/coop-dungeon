extends RefCounted
## Cola as peças de armadura na PELE do boneco, não em um osso só.
##
## Peça presa num osso é rígida: o corpo dobra (joelho, tornozelo, cintura) e a peça não,
## e fica uma fresta ou ela atravessa a perna. Aqui cada peça vira malha com pele: cada vértice
## copia os pesos dos ossos dos pontos do corpo mais perto dele (a mesma conta que deforma o
## corpo). Assim a peça dobra junto, igual uma roupa do próprio modelo.
##
## Carregado por caminho (preload), sem class_name.

const ATTACH_META := "equipment_piece"
## Malha nova da armadura colada (para tirar na próxima troca de roupa).
const GLUE_NAME := "ArmaduraColada"
## Pontos do corpo usados para cada vértice da peça (média pelos mais perto).
const NEAREST := 4
## Tamanho da célula da grade de busca (m).
const CELL := 0.06
## Fatias por metro nas caixas: a peça precisa de vértices no meio para dobrar.
const SLICES_PER_M := 18.0


## `pieces`: nós (BoneAttachment3D ou FootFit) feitos pela armadura nesta troca.
## `pose`: pose de referência (a mesma usada para montar as peças).
## Armaduras já coladas (mesmo corpo + mesmas peças): trocar de roupa de novo é instantâneo.
static var _cache := {}


static func glue(skeleton: Skeleton3D, pose: Array[Transform3D], pieces: Array[Node]) -> MeshInstance3D:
	if pieces.is_empty():
		return null
	var materials: Array = []
	var key := _signature(skeleton, pose, pieces, materials)
	if _cache.has(key):
		return _place(skeleton, _cache[key][0], _cache[key][1], materials, pieces)
	var body := _body_points(skeleton, pose)
	if body.positions.is_empty():
		return null
	var memo := {}
	var grids := {}  # família de ossos -> [pontos filtrados, grade]
	var used_bones := {}
	var surfaces: Array = []  # [material, vertices, normals, bones(skeleton), weights]
	for piece in pieces:
		var piece_frame := _frame_at_pose(skeleton, pose, piece)
		# Cada peça só puxa pesos da região dela: o colete não pega o braço que fica ao lado
		# do tronco, a calça de uma perna não pega a outra perna.
		var family := _family(skeleton, piece)
		if not grids.has(family):
			var only := _filter(skeleton, body, family)
			grids[family] = [only, _grid(only.positions)]
		var region: Dictionary = grids[family][0]
		var grid: Dictionary = grids[family][1]
		for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			var box := mesh.mesh as BoxMesh
			if box == null:
				continue
			var shaped: BoxMesh = box.duplicate()
			shaped.subdivide_width = clampi(int(box.size.x * SLICES_PER_M * 0.5), 0, 2)
			shaped.subdivide_height = clampi(int(box.size.y * SLICES_PER_M), 1, 10)
			shaped.subdivide_depth = clampi(int(box.size.z * SLICES_PER_M * 0.5), 0, 2)
			var arrays := shaped.surface_get_arrays(0)
			var to_skeleton := piece_frame * _local_to(piece, mesh)
			var vertices := PackedVector3Array()
			var normals := PackedVector3Array()
			var bones := PackedInt32Array()
			var weights := PackedFloat32Array()
			for i in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
				var at: Vector3 = to_skeleton * (arrays[Mesh.ARRAY_VERTEX][i] as Vector3)
				vertices.append(at)
				normals.append((to_skeleton.basis * (arrays[Mesh.ARRAY_NORMAL][i] as Vector3)).normalized())
				# Cantos e quinas repetem a mesma posição em faces diferentes: conta uma vez só.
				var spot := Vector3i((at * 1000.0).round())
				var cache_key := [family, spot]
				if not memo.has(cache_key):
					memo[cache_key] = _blend(at, region, grid)
				var mix: Dictionary = memo[cache_key]
				var slot := 0
				for bone: int in mix:
					if slot == 4:
						break
					bones.append(bone)
					weights.append(mix[bone])
					used_bones[bone] = true
					slot += 1
				for k in range(slot, 4):
					bones.append(0)
					weights.append(0.0)
			surfaces.append([mesh.material_override, vertices, normals, bones, weights, arrays[Mesh.ARRAY_INDEX], arrays[Mesh.ARRAY_TEX_UV]])
	if surfaces.is_empty():
		return null
	# Pele: uma ligação por osso usado, pose de ligação = inverso da pose de referência.
	var skin := Skin.new()
	var bind_of := {}
	for bone: int in used_bones:
		bind_of[bone] = skin.get_bind_count()
		skin.add_named_bind(skeleton.get_bone_name(bone), pose[bone].affine_inverse())
	var mesh := ArrayMesh.new()
	for surface: Array in surfaces:
		var remapped := PackedInt32Array()
		var weights: PackedFloat32Array = surface[4]
		for i in (surface[3] as PackedInt32Array).size():
			remapped.append(bind_of.get(surface[3][i], 0) if weights[i] > 0.0 else 0)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = surface[1]
		arrays[Mesh.ARRAY_NORMAL] = surface[2]
		arrays[Mesh.ARRAY_TEX_UV] = surface[6]
		arrays[Mesh.ARRAY_BONES] = remapped
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		arrays[Mesh.ARRAY_INDEX] = surface[5]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, surface[0])
	if _cache.size() > 48:
		_cache.clear()
	_cache[key] = [mesh, skin]
	return _place(skeleton, mesh, skin, materials, pieces)


static func _place(skeleton: Skeleton3D, mesh: ArrayMesh, skin: Skin, materials: Array, pieces: Array[Node]) -> MeshInstance3D:
	var glued := MeshInstance3D.new()
	glued.name = GLUE_NAME
	glued.mesh = mesh
	glued.skin = skin
	for i in mini(materials.size(), mesh.get_surface_count()):
		glued.set_surface_override_material(i, materials[i])
	glued.set_meta(ATTACH_META, true)
	skeleton.add_child(glued, true)
	glued.skeleton = NodePath("..")
	# As peças rígidas saem: a colada fica no lugar delas.
	for piece in pieces:
		piece.queue_free()
		if piece.get_parent():
			piece.get_parent().remove_child(piece)
	return glued


## Chave do corpo e das peças (onde estão e o tamanho); `materials` recebe o material de cada malha.
static func _signature(skeleton: Skeleton3D, pose: Array[Transform3D], pieces: Array[Node], materials: Array) -> String:
	var parts := PackedStringArray()
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false, false):
		if not mesh.has_meta(ATTACH_META) and mesh.mesh:
			parts.append(str(mesh.mesh.get_instance_id()))
	for piece in pieces:
		var frame := _frame_at_pose(skeleton, pose, piece)
		for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh is BoxMesh:
				materials.append(mesh.material_override)
				parts.append("%s|%s" % [(mesh.mesh as BoxMesh).size, (frame * _local_to(piece, mesh)).origin.snapped(Vector3.ONE * 0.001)])
	return ";".join(parts)


## Pontos do corpo na pose de referência (espaço do esqueleto) e os pesos deles.
static func _body_points(skeleton: Skeleton3D, pose: Array[Transform3D]) -> Dictionary:
	var positions := PackedVector3Array()
	var influences: Array = []  # por ponto: {osso: peso}
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false, false):
		if mesh.has_meta(ATTACH_META) or mesh.skin == null or mesh.mesh == null:
			continue
		var skin := mesh.skin
		var bind_bone := []
		for b in skin.get_bind_count():
			var bone := skin.get_bind_bone(b)
			if bone < 0:
				bone = skeleton.find_bone(String(skin.get_bind_name(b)))
			bind_bone.append(bone)
		var to_skeleton := mesh.transform
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: Variant = arrays[Mesh.ARRAY_BONES]
			var weights: Variant = arrays[Mesh.ARRAY_WEIGHTS]
			if bones == null or weights == null or vertices.is_empty():
				continue
			var per: int = (bones as PackedInt32Array).size() / vertices.size()
			# Malhas densas: um ponto a cada poucos (a grade não precisa de todos).
			var step := maxi(vertices.size() / 1200, 1)
			for i in range(0, vertices.size(), step):
				var at := Vector3.ZERO
				var mix := {}
				for k in per:
					var weight: float = weights[i * per + k]
					if weight <= 0.0:
						continue
					var bind: int = bones[i * per + k]
					var bone: int = bind_bone[bind] if bind < bind_bone.size() else -1
					if bone < 0:
						continue
					at += weight * (pose[bone] * skin.get_bind_pose(bind) * vertices[i])
					mix[bone] = mix.get(bone, 0.0) + weight
				if mix.is_empty():
					continue
				positions.append(to_skeleton * at)
				influences.append(mix)
	return {"positions": positions, "influences": influences}


## Ossos que uma peça pode seguir, pelo osso em que ela foi montada.
static func _family(skeleton: Skeleton3D, piece: Node) -> String:
	var bone := ""
	if piece is BoneAttachment3D:
		bone = (piece as BoneAttachment3D).bone_name
	else:
		# FootFit: o lado sai dos ossos que movem o calcanhar.
		bone = "Foot.R"
		for influence: Array in piece.get("_points")[0][1]:
			if skeleton.get_bone_name(influence[0]).ends_with(".L"):
				bone = "Foot.L"
	var side := bone.get_slice(".", 1) if bone.contains(".") else ""
	if bone.begins_with("UpperLeg") or bone.begins_with("LowerLeg") or bone.begins_with("Foot") or bone.begins_with("Toes"):
		return "leg." + side
	if bone.begins_with("Shoulder") or bone.begins_with("UpperArm"):
		return "shoulder." + side
	return "torso"


static func _allowed(name: String, family: String) -> bool:
	var side := family.get_slice(".", 1)
	match family.get_slice(".", 0):
		"leg":
			return name == "Hips" or (name.ends_with("." + side) and (name.begins_with("UpperLeg") \
					or name.begins_with("LowerLeg") or name.begins_with("Foot") or name.begins_with("Toes")))
		"shoulder":
			return name in ["Chest", "Torso", "Neck"] or name == "Shoulder." + side or name == "UpperArm." + side
	return name in ["Hips", "Abdomen", "Torso", "Chest", "Neck", "Shoulder.L", "Shoulder.R"]


## Só os pontos do corpo que são da família (mais da metade do peso nela), com os pesos de fora tirados.
static func _filter(skeleton: Skeleton3D, body: Dictionary, family: String) -> Dictionary:
	var positions := PackedVector3Array()
	var influences: Array = []
	for i in (body.positions as PackedVector3Array).size():
		var mix: Dictionary = body.influences[i]
		var kept := {}
		var sum := 0.0
		for bone: int in mix:
			if _allowed(skeleton.get_bone_name(bone), family):
				kept[bone] = mix[bone]
				sum += mix[bone]
		if sum < 0.6:
			continue
		for bone: int in kept:
			kept[bone] /= sum
		positions.append(body.positions[i])
		influences.append(kept)
	return {"positions": positions, "influences": influences}


static func _grid(positions: PackedVector3Array) -> Dictionary:
	var grid := {}
	for i in positions.size():
		var key := Vector3i((positions[i] / CELL).floor())
		if not grid.has(key):
			grid[key] = PackedInt32Array()
		grid[key].append(i)
	return grid


## Pesos para um ponto: média dos pontos do corpo mais perto (peso pelo inverso da distância).
static func _blend(at: Vector3, body: Dictionary, grid: Dictionary) -> Dictionary:
	var positions: PackedVector3Array = body.positions
	var center := Vector3i((at / CELL).floor())
	var found: Array = []  # [distância², índice]
	var radius := 1
	while radius <= 8:
		found.clear()
		for x in range(-radius, radius + 1):
			for y in range(-radius, radius + 1):
				for z in range(-radius, radius + 1):
					var cell: Variant = grid.get(center + Vector3i(x, y, z))
					if cell == null:
						continue
					for index: int in cell:
						found.append([at.distance_squared_to(positions[index]), index])
		if found.size() >= NEAREST:
			break
		radius *= 2
	if found.is_empty():
		return {}
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var mix := {}
	var total := 0.0
	for n in mini(NEAREST, found.size()):
		var share := 1.0 / maxf(sqrt(found[n][0]), 0.005)
		for bone: int in body.influences[found[n][1]]:
			mix[bone] = mix.get(bone, 0.0) + share * body.influences[found[n][1]][bone]
		total += share
	# Até 4 ossos, os mais fortes, somando 1.
	var ranked: Array = mix.keys()
	ranked.sort_custom(func(a: int, b: int) -> bool: return mix[a] > mix[b])
	var result := {}
	var sum := 0.0
	for n in mini(4, ranked.size()):
		sum += mix[ranked[n]]
	for n in mini(4, ranked.size()):
		result[ranked[n]] = mix[ranked[n]] / sum
	return result


## Onde a peça estava na pose de referência (espaço do esqueleto).
static func _frame_at_pose(skeleton: Skeleton3D, pose: Array[Transform3D], piece: Node) -> Transform3D:
	if piece is BoneAttachment3D:
		var bone := skeleton.find_bone((piece as BoneAttachment3D).bone_name)
		return pose[bone] if bone >= 0 else Transform3D.IDENTITY
	# FootFit: refaz a conta dele com a pose de referência.
	var points: Array = piece.get("_points")
	if points == null or points.size() < 4:
		return (piece as Node3D).transform
	var to_skeleton: Transform3D = piece.get("_mesh_to_skeleton")
	var skinned := func(point: Array) -> Vector3:
		var out := Vector3.ZERO
		for influence: Array in point[1]:
			out += float(influence[2]) * (pose[influence[0]] * (influence[1] as Transform3D) * (point[0] as Vector3))
		return to_skeleton * out
	var heel: Vector3 = skinned.call(points[0])
	var toe: Vector3 = skinned.call(points[1])
	var across: Vector3 = skinned.call(points[2]) - skinned.call(points[3])
	var forward := (toe - heel).normalized()
	var right := (across - forward * across.dot(forward)).normalized()
	return Transform3D(Basis(right, forward.cross(right), forward).orthonormalized(), (heel + toe) / 2.0)


## Transformação da malha dentro da peça (filhos entre a peça e a malha).
static func _local_to(piece: Node, mesh: Node3D) -> Transform3D:
	var chain := Transform3D.IDENTITY
	var node: Node = mesh
	while node != piece and node != null:
		chain = (node as Node3D).transform * chain
		node = node.get_parent()
	return chain
