extends RefCounted
## Roupa/armadura feita da PRÓPRIA PELE do boneco: pega os triângulos do corpo da região
## (tronco, pernas, pés), empurra para fora um pouco (a espessura da peça) e usa a mesma pele
## (ossos e pesos) do corpo. Resultado: a peça tem o formato do corpo, não atravessa e dobra
## exatamente igual a ele em qualquer animação, sem ajuste por item ou por boneco.
##
## Carregado por caminho (preload), sem class_name.

const ATTACH_META := "equipment_piece"

## Região -> ossos que a cobrem. "max_y"/"min_y" limitam pela altura na pose do modelo (m).
const REGIONS := {
	"vest": {"bones": ["Abdomen", "Torso", "Chest", "Hips"], "min_y": 0.95},
	"plate": {"bones": ["Abdomen", "Torso", "Chest", "Hips", "Shoulder.L", "Shoulder.R", "Neck"], "min_y": 0.9},
	"legs": {"bones": ["UpperLeg.L", "UpperLeg.R", "LowerLeg.L", "LowerLeg.R", "Hips", "Body", "Root"], "max_y": 1.0, "min_y": 0.16},
	"boots": {"bones": ["Foot.L", "Foot.R", "LowerLeg.L", "LowerLeg.R", "Root"], "max_y": 0.3},
}
## Peso mínimo da região num vértice para ele entrar.
const MIN_WEIGHT := 0.5


## Cria a peça da região `look` com `thickness` (m) e `material`. Null se o modelo não tem pele.
static func make(skeleton: Skeleton3D, look: String, thickness: float, material: Material) -> MeshInstance3D:
	var region: Dictionary = REGIONS.get(look, {})
	if region.is_empty():
		return null
	var wanted: Array = region.bones
	var built: ArrayMesh = null
	var skin: Skin = null
	var source_transform := Transform3D.IDENTITY
	for body: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false, false):
		if body.has_meta(ATTACH_META) or body.skin == null or body.mesh == null:
			continue
		var lower := String(body.name).to_lower()
		if not (lower.ends_with("body") or lower.ends_with("legs") or lower.ends_with("feet")):
			continue
		# Uma pele só por peça: junta as superfícies da malha do corpo que mais cobre a região.
		var mesh := _shell_of(body, skeleton, wanted, region, thickness)
		if mesh == null:
			continue
		if built == null:
			built = mesh
			skin = body.skin
			source_transform = body.transform
		elif body.skin == skin:
			for surface in mesh.get_surface_count():
				built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(surface))
		else:
			# Outra pele (pés à parte): vira outra malha irmã.
			var extra := _instance(mesh, body.skin, body.transform, material)
			skeleton.add_child(extra)
			extra.skeleton = NodePath("..")
	if built == null:
		return null
	var shell := _instance(built, skin, source_transform, material)
	skeleton.add_child(shell)
	shell.skeleton = NodePath("..")
	return shell


static func _instance(mesh: ArrayMesh, skin: Skin, transform: Transform3D, material: Material) -> MeshInstance3D:
	for surface in mesh.get_surface_count():
		mesh.surface_set_material(surface, material)
	var shell := MeshInstance3D.new()
	shell.name = "Veste"
	shell.mesh = mesh
	shell.skin = skin
	shell.transform = transform
	shell.set_meta(ATTACH_META, true)
	return shell


static func _shell_of(body: MeshInstance3D, skeleton: Skeleton3D, wanted: Array, region: Dictionary, thickness: float) -> ArrayMesh:
	var skin := body.skin
	var bind_in_region := PackedByteArray()
	bind_in_region.resize(skin.get_bind_count())
	for bind in skin.get_bind_count():
		var bone_name := String(skin.get_bind_name(bind))
		if bone_name.is_empty() and skin.get_bind_bone(bind) >= 0:
			bone_name = skeleton.get_bone_name(skin.get_bind_bone(bind))
		bind_in_region[bind] = 1 if wanted.has(bone_name) else 0
	var result: ArrayMesh = null
	for surface in body.mesh.get_surface_count():
		var arrays := body.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: Variant = arrays[Mesh.ARRAY_BONES]
		var weights: Variant = arrays[Mesh.ARRAY_WEIGHTS]
		if bones == null or weights == null or vertices.is_empty():
			continue
		var per: int = (bones as PackedInt32Array).size() / vertices.size()
		var inside := PackedByteArray()
		inside.resize(vertices.size())
		for i in vertices.size():
			var y: float = (body.transform * vertices[i]).y
			if y < float(region.get("min_y", -INF)) or y > float(region.get("max_y", INF)):
				continue
			var share := 0.0
			for k in per:
				var bind: int = bones[i * per + k]
				if bind < bind_in_region.size() and bind_in_region[bind] == 1:
					share += float(weights[i * per + k])
			inside[i] = 1 if share >= MIN_WEIGHT else 0
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vertices.size()))
		var kept := PackedInt32Array()
		for t in range(0, indices.size() - 2, 3):
			if inside[indices[t]] == 1 and inside[indices[t + 1]] == 1 and inside[indices[t + 2]] == 1:
				kept.append_array([indices[t], indices[t + 1], indices[t + 2]])
		if kept.is_empty():
			continue
		# Empurra para fora pela normal média de cada posição (malha de faces chapadas repete o
		# vértice por face; com a média as faces continuam emendadas, sem fresta).
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var summed := {}
		for i in vertices.size():
			var key := Vector3i((vertices[i] * 2000.0).round())
			summed[key] = summed.get(key, Vector3.ZERO) + normals[i]
		var pushed := PackedVector3Array()
		pushed.resize(vertices.size())
		for i in vertices.size():
			var normal: Vector3 = summed[Vector3i((vertices[i] * 2000.0).round())]
			pushed[i] = vertices[i] + (normal.normalized() if normal.length() > 0.0001 else normals[i]) * thickness
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = pushed
		out[Mesh.ARRAY_NORMAL] = normals
		out[Mesh.ARRAY_BONES] = bones
		out[Mesh.ARRAY_WEIGHTS] = weights
		out[Mesh.ARRAY_INDEX] = kept
		if arrays[Mesh.ARRAY_TEX_UV] != null:
			out[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV]
		if result == null:
			result = ArrayMesh.new()
		var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, flags)
	return result


## Pose em que a malha foi feita (ligação da pele) por osso, no espaço do esqueleto; osso sem
## pele fica com `fallback`. É a pose "certa" para encaixar acessório no corpo: cabeça reta,
## peito sem a inclinação da animação de parado.
static func bind_pose(skeleton: Skeleton3D, fallback: Array[Transform3D]) -> Array[Transform3D]:
	var pose: Array[Transform3D] = fallback.duplicate()
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false, false):
		if mesh.has_meta(ATTACH_META) or mesh.skin == null:
			continue
		for bind in mesh.skin.get_bind_count():
			var bone := mesh.skin.get_bind_bone(bind)
			if String(mesh.skin.get_bind_name(bind)) != "":
				bone = skeleton.find_bone(String(mesh.skin.get_bind_name(bind)))
			if bone >= 0 and bone < pose.size():
				pose[bone] = mesh.transform * mesh.skin.get_bind_pose(bind).affine_inverse()
	return pose


## Ponto da frente do peito (superfície do corpo, na pose da malha) na altura `height`.
static func chest_front(skeleton: Skeleton3D, height: float) -> Vector3:
	var best := Vector3(0.0, height, -INF)
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false, false):
		if mesh.has_meta(ATTACH_META) or mesh.mesh == null or not String(mesh.name).to_lower().ends_with("body"):
			continue
		for surface in mesh.mesh.get_surface_count():
			for vertex: Vector3 in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var at := mesh.transform * vertex
				if absf(at.x) < 0.06 and absf(at.y - height) < 0.05 and at.z > best.z:
					best = at
	return best if best.z > -INF else Vector3(0.0, height, 0.12)
