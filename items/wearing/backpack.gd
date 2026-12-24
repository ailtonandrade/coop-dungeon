extends RefCounted
## Montador: mochila nas costas. O modelo (tools/escultor/modelos/mochila_*.py) encosta nas costas
## medidas do corpo, reto na coluna; as alças são feitas aqui, sob medida: contornam o ombro, o
## peito e a cintura de cada corpo (homem, mulher, com ou sem colete) e dobram junto com ele.
##
## Tudo na pose da malha (ctx.bind): a pose de parado torce o peito, e a mochila encaixada nela
## ficava puxada para a direita.

const DressContext := preload("res://items/wearing/dress_context.gd")
const RigProfile := preload("res://characters/rig_profile.gd")

const BONE := "Chest"
## Ossos do tronco: as alças só seguem estes (nunca o braço).
const TRUNK := ["Hips", "Abdomen", "Torso", "Chest", "Neck", "Shoulder.L", "Shoulder.R"]
## Folga entre as costas e o painel da mochila (m).
const BACK_GAP := 0.004
## Folga entre o corpo e a alça (m): a alça tem espessura para os dois lados.
const STRAP_GAP := 0.009
## Distância do meio do corpo até a alça, no ombro e na altura da cintura (m).
const SHOULDER_X := 0.095
const WAIST_X := 0.125
## Alturas a partir do osso do peito (m): onde a alça sai da mochila, desce até a cintura e volta.
const TOP_Y := 0.085
const FRONT_LOW_Y := -0.13
const BASE_Y := -0.225
const CHEST_STRAP_Y := 0.035
## Meia largura e meia espessura da alça: acolchoada no ombro, fita fina embaixo do braço.
const PAD := Vector2(0.024, 0.0085)
const WEBBING := Vector2(0.0125, 0.0045)
## Pontos do contorno da fita, na largura e na espessura (-1..1), e se é a beirada (mais escura).
const SECTION := [Vector3(-1, -0.4, 1), Vector3(-0.8, -1, 0), Vector3(0.8, -1, 0), Vector3(1, -0.4, 1),
		Vector3(1, 0.4, 1), Vector3(0.8, 1, 0), Vector3(-0.8, 1, 0), Vector3(-1, 0.4, 1)]
const BUCKLE := Color(0.34, 0.33, 0.31)

## Corpo + mochila -> [malha das alças, pele, z das costas]: trocar de roupa de novo é instantâneo.
static var _cache := {}
## Corpo + roupa -> pontos do tronco (a mochila e a arma das costas usam os mesmos).
static var _trunks := {}


static func handles(ctx: DressContext, def: Dictionary) -> bool:
	return def.get("look", "") == "backpack" and not def.has("mount") and ctx.has_bone(BONE)


static func dress(ctx: DressContext, def: Dictionary, entry: Dictionary) -> bool:
	var color: Color = (def.get("color", Color(0.2, 0.15, 0.1)) as Color).darkened(0.25)
	var made := _tailor(ctx, color)
	if made.is_empty():
		return false
	var chest := ctx.bind()[ctx.skeleton.find_bone(BONE)].origin
	var pack := ctx.build(entry)
	var back := Vector3(chest.x, chest.y, float(made[2]) - BACK_GAP)
	var model_depth := 0.0
	if not def.has("model"):
		# Provisória de blocos: centrada na origem.
		model_depth = 0.1
	var attachment := ctx.mount_at(BONE, pack, Transform3D(Basis.IDENTITY, back + Vector3(0, 0, -model_depth)))
	attachment.name = "Mochila"
	var straps := MeshInstance3D.new()
	straps.name = "Alcas"
	straps.mesh = made[0]
	straps.skin = made[1]
	straps.set_meta(DressContext.ATTACH_META, true)
	ctx.skeleton.add_child(straps)
	straps.skeleton = NodePath("..")
	ctx.pack = {"id": String(entry.get("id", "")), "piece": pack, "at": Transform3D(Basis.IDENTITY, back + Vector3(0, 0, -model_depth))}
	return true


static func _tailor(ctx: DressContext, color: Color) -> Array:
	var key := color.to_html()
	for mesh in _worn_meshes(ctx.skeleton):
		key += "|%d" % mesh.mesh.get_instance_id()
	if _cache.has(key):
		return _cache[key]
	var body := _trunk_points(ctx)
	var points: PackedVector3Array = body[0]
	if points.size() < 50:
		return []
	var bind := ctx.bind()
	var chest := bind[ctx.skeleton.find_bone(BONE)].origin
	var back := INF
	for p in points:
		if absf(p.x - chest.x) < 0.1 and p.y > chest.y - 0.2 and p.y < chest.y + 0.12:
			back = minf(back, p.z)
	if back == INF:
		return []
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var writer := {"tool": tool, "count": 0, "body": body, "chest": ctx.skeleton.find_bone(BONE), "back": back}
	var core := Vector3(chest.x, chest.y - 0.03, chest.z)
	var fronts: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		var path := _strap_path(points, core, chest, back, side)
		if path.size() < 6:
			return []
		_ribbon(writer, path, core, color)
		var buckle := path[0]
		var clip := path[0]
		for p in path:
			if p.z > core.z and absf(p.y - (chest.y - 0.03)) < absf(buckle.y - (chest.y - 0.03)):
				buckle = p
			if p.z > core.z and absf(p.y - (chest.y + CHEST_STRAP_Y)) < absf(clip.y - (chest.y + CHEST_STRAP_Y)):
				clip = p
		_block(writer, buckle + Vector3(0, 0, 0.006), Vector3(0.021, 0.015, 0.008), BUCKLE)
		fronts.append(clip)
	# Fita do peito, de uma alça à outra, com o fecho no meio.
	var across: Array[Vector3] = []
	var slab := _hull(points, func(p: Vector3) -> bool: return absf(p.y - fronts[0].y) < 0.03, false, core)
	for i in 9:
		var x := lerpf(fronts[0].x, fronts[1].x, i / 8.0)
		var z := _edge_at(slab, Vector2(0, 0), Vector2(x - core.x, 0.13).normalized())
		var out := Vector2(x - core.x, 0.13).normalized() * (z + STRAP_GAP)
		across.append(Vector3(core.x + out.x, fronts[0].y, core.z + out.y))
	_ribbon(writer, across, core, color, true)
	_block(writer, across[4] + Vector3(0, 0, 0.005), Vector3(0.019, 0.014, 0.007), Color(0.05, 0.05, 0.055))
	tool.generate_tangents()
	var mesh := tool.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.88
	mesh.surface_set_material(0, material)
	var skin := Skin.new()
	for bone in ctx.skeleton.get_bone_count():
		skin.add_named_bind(ctx.skeleton.get_bone_name(bone), bind[bone].affine_inverse())
	if _cache.size() > 32:
		_cache.clear()
	_cache[key] = [mesh, skin, back]
	return _cache[key]


## Caminho de uma alça: sai do alto da mochila, passa o ombro, desce o peito e volta por baixo do
## braço até a base da mochila.
static func _strap_path(points: PackedVector3Array, core: Vector3, chest: Vector3, back: float, side: float) -> Array[Vector3]:
	var path: Array[Vector3] = []
	path.append(Vector3(chest.x + side * SHOULDER_X * 0.85, chest.y + TOP_Y, back - 0.03))
	var over := _hull(points, func(p: Vector3) -> bool:
		return absf((p.x - core.x) * side - SHOULDER_X) < 0.035 and p.y > chest.y + FRONT_LOW_Y - 0.12, true, core)
	if over.size() < 3:
		return path
	# Do alto das costas (z-, y+) por cima até a frente embaixo (z+, y-).
	var from := Vector2(back - core.z, TOP_Y + 0.045 + chest.y - core.y).angle()
	var to := Vector2(0.14, FRONT_LOW_Y + chest.y - core.y).angle()
	for i in 19:
		var t := i / 18.0
		var dir := Vector2.from_angle(lerpf(from, to, t))
		var reach := _edge_at(over, Vector2.ZERO, dir) + STRAP_GAP
		var x := lerpf(SHOULDER_X, WAIST_X, smoothstep(0.55, 1.0, t))
		path.append(Vector3(core.x + side * x, core.y + dir.y * reach, core.z + dir.x * reach))
	# Em volta da cintura, descendo até a base.
	var around := _hull(points, func(p: Vector3) -> bool:
		return p.y > chest.y + BASE_Y - 0.03 and p.y < chest.y + FRONT_LOW_Y + 0.02, false, core)
	if around.size() < 3:
		return path
	var last: Vector3 = path[-1]
	var start := Vector2((last.x - core.x) * side, last.z - core.z).angle()
	var stop := Vector2(0.105, back - core.z).angle()
	for i in range(1, 13):
		var t := i / 12.0
		var dir := Vector2.from_angle(lerpf(start, stop, t))
		var reach := _edge_at(around, Vector2.ZERO, Vector2(dir.x * side, dir.y)) + STRAP_GAP
		path.append(Vector3(core.x + side * dir.x * reach, lerpf(last.y, chest.y + BASE_Y, smoothstep(0.0, 1.0, t)), core.z + dir.y * reach))
	path.append(Vector3(chest.x + side * 0.09, chest.y + BASE_Y - 0.005, back - 0.03))
	return _smooth(path)


## Média com os vizinhos (as pontas ficam): tira os bicos do contorno do corpo.
static func _smooth(path: Array[Vector3]) -> Array[Vector3]:
	for turn in 2:
		var next: Array[Vector3] = path.duplicate()
		for i in range(1, path.size() - 1):
			next[i] = path[i] * 0.6 + (path[i - 1] + path[i + 1]) * 0.2
		path = next
	return path


## Contorno (envoltória) dos pontos que passam em `wanted`, em volta de `core`: visto de lado
## (z, y) ou de cima (x, z).
static func _hull(points: PackedVector3Array, wanted: Callable, from_side: bool, core: Vector3) -> PackedVector2Array:
	var flat := PackedVector2Array()
	for p in points:
		if wanted.call(p):
			flat.append(Vector2(p.z - core.z, p.y - core.y) if from_side else Vector2(p.x - core.x, p.z - core.z))
	return Geometry2D.convex_hull(flat) if flat.size() >= 3 else PackedVector2Array()


## Distância de `from` até a borda do contorno na direção `dir`.
static func _edge_at(hull: PackedVector2Array, from: Vector2, dir: Vector2) -> float:
	var best := 0.0
	for i in hull.size() - 1:
		var hit: Variant = Geometry2D.segment_intersects_segment(from, from + dir * 2.0, hull[i], hull[i + 1])
		if hit is Vector2:
			best = maxf(best, from.distance_to(hit))
	return best if best > 0.0 else 0.12


## Fita ao longo de `path`, com a face virada para fora do corpo.
static func _ribbon(writer: Dictionary, path: Array[Vector3], core: Vector3, color: Color, thin := false) -> void:
	var tool: SurfaceTool = writer.tool
	var first: int = writer.count
	var sides := SECTION.size()
	for i in path.size():
		var along := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var out := path[i] - core
		out = (out - along * out.dot(along)).normalized()
		var wide := along.cross(out).normalized()
		var t := float(i) / (path.size() - 1)
		var size := WEBBING if thin else PAD.lerp(WEBBING, smoothstep(0.42, 0.56, t))
		var weights := _weights(writer, path[i], 1.0 if not thin and (i < 2 or i > path.size() - 3) else 0.0)
		for k in sides:
			var corner: Vector3 = SECTION[k]
			tool.set_bones(weights[0])
			tool.set_weights(weights[1])
			tool.set_color(color.darkened(0.35) if corner.z > 0.5 else color)
			tool.set_uv(Vector2(float(k) / sides, t))
			tool.set_normal((wide * corner.x * 0.5 + out * corner.y).normalized())
			tool.add_vertex(path[i] + wide * corner.x * size.x + out * corner.y * size.y)
			writer.count += 1
	for i in path.size() - 1:
		for k in sides:
			var a := first + i * sides + k
			var b := first + i * sides + (k + 1) % sides
			for index: int in [a, a + sides, b, b, a + sides, b + sides]:
				tool.add_index(index)


static func _block(writer: Dictionary, at: Vector3, half: Vector3, color: Color) -> void:
	var tool: SurfaceTool = writer.tool
	var weights := _weights(writer, at, 0.0)
	var box := BoxMesh.new()
	box.size = half * 2.0
	var arrays := box.get_mesh_arrays()
	var first: int = writer.count
	for i in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		tool.set_bones(weights[0])
		tool.set_weights(weights[1])
		tool.set_color(color)
		tool.set_uv(arrays[Mesh.ARRAY_TEX_UV][i])
		tool.set_normal(arrays[Mesh.ARRAY_NORMAL][i])
		tool.add_vertex(at + arrays[Mesh.ARRAY_VERTEX][i])
		writer.count += 1
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		tool.add_index(first + index)


## Ossos e pesos de um ponto da alça: os do corpo mais perto; `rigid` = preso só na mochila.
static func _weights(writer: Dictionary, at: Vector3, rigid: float) -> Array:
	var mix := {}
	if rigid < 1.0:
		var points: PackedVector3Array = writer.body[0]
		var influences: Array = writer.body[1]
		var total := 0.0
		for i in points.size():
			var share := 1.0 / maxf(points[i].distance_squared_to(at), 0.0004)
			if share < 60.0:
				continue
			share *= share
			total += share
			for bone: int in influences[i]:
				mix[bone] = mix.get(bone, 0.0) + share * influences[i][bone]
		for bone: int in mix:
			mix[bone] /= total
	if mix.is_empty():
		mix[writer.chest] = 1.0
	var ranked: Array = mix.keys()
	ranked.sort_custom(func(a: int, b: int) -> bool: return mix[a] > mix[b])
	var bones := PackedInt32Array([0, 0, 0, 0])
	var weights := PackedFloat32Array([0, 0, 0, 0])
	var sum := 0.0
	for n in mini(4, ranked.size()):
		sum += mix[ranked[n]]
	for n in mini(4, ranked.size()):
		bones[n] = ranked[n]
		weights[n] = mix[ranked[n]] / sum
	return [bones, weights]


## Corpo e roupa com pele (o colete engorda o tronco); cabeça e cabelo ficam de fora.
static func _worn_meshes(skeleton: Skeleton3D) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false, false):
		if mesh.is_queued_for_deletion() or mesh.skin == null or mesh.mesh == null or mesh.name.begins_with("Alcas"):
			continue
		if mesh.has_meta(DressContext.ATTACH_META) or RigProfile.body_part(mesh, skeleton) == "body":
			found.append(mesh)
	return found


## Pontos do tronco na pose da malha e os ossos que mexem cada um: [pontos, [{osso: peso}]].
static func _trunk_points(ctx: DressContext) -> Array:
	var key := ""
	for mesh in _worn_meshes(ctx.skeleton):
		key += "|%d" % mesh.mesh.get_instance_id()
	if not _trunks.has(key):
		if _trunks.size() > 12:
			_trunks.clear()
		_trunks[key] = _read_trunk(ctx)
	return _trunks[key]


static func _read_trunk(ctx: DressContext) -> Array:
	var points := PackedVector3Array()
	var influences: Array = []
	for mesh in _worn_meshes(ctx.skeleton):
		var bones_of := []
		for bind in mesh.skin.get_bind_count():
			var bone := ctx.skeleton.find_bone(String(mesh.skin.get_bind_name(bind)))
			bones_of.append(bone if bone >= 0 else mesh.skin.get_bind_bone(bind))
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			if arrays[Mesh.ARRAY_BONES] == null:
				continue
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / vertices.size()
			for i in vertices.size():
				var mix := {}
				var kept := 0.0
				for k in per:
					var weight := weights[i * per + k]
					var bone: int = bones_of[bones[i * per + k]] if weight > 0.0 else -1
					if bone >= 0 and TRUNK.has(ctx.skeleton.get_bone_name(bone)):
						mix[bone] = mix.get(bone, 0.0) + weight
						kept += weight
				if kept < 0.5:
					continue
				for bone: int in mix:
					mix[bone] /= kept
				points.append(mesh.transform * vertices[i])
				influences.append(mix)
	return [points, influences]
