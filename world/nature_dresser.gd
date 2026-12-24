class_name NatureDresser
extends RefCounted
## Paisagem do fim do mundo no lugar das caixas: ao carregar um bloco do mapa, cada árvore
## feita de caixas (tronco + copa: "Tree_*", prefab "Arvore") vira uma árvore SECA, pedra
## ("Rock_*", "RochaAlta/Baixa") vira pedra de verdade e moita de bolas ("Arbusto*") vira mato
## queimado (modelos do pacote de natureza do Quaternius, CC0). Não tem água nesse mundo: nada
## de verde vivo. O chão verde do mapa vira mato morto e ganha entulho espalhado. As caixas ficam escondidas e a colisão delas continua valendo, então o mapa,
## a navegação e o editor não mudam. A escolha do modelo vem da posição: igual em todo mundo.

## Classes novas pelo caminho (não pelo class_name): funciona mesmo com o editor ainda sem
## registrar as classes depois de um git pull.
const TerrainShape := preload("res://world/terrain.gd")
const DIR := "res://assets/props/nature/"
const DEAD_TREES := ["DeadTree_1", "DeadTree_3", "DeadTree_6"]
const ROCKS := ["Rock_1", "Rock_2", "Rock_3", "Rock_4", "Rock_5"]
const BUSHES := ["Bush", "Bush_Large", "Bush_Small"]
## Mato queimado (multiplica a cor das folhas das moitas).
const DRY_TINT := Color(1.0, 0.68, 0.36)
## Entulho espalhado no chão aberto: concreto, lixo e pedrisco (modelo, escala).
const RUBBLE := [["res://assets/proprios/bloco.tscn", 1.0], ["res://assets/proprios/saco_1.tscn", 1.0], ["res://assets/props/nature/Rock_1.glb", 0.25], ["res://assets/props/nature/Rock_3.glb", 0.2],
	["res://assets/props/nature/Bush_Small.glb", 0.45], ["res://assets/props/nature/Bush.glb", 0.35]]
const META := "nature_dressed"
const GROUND_SHADER := preload("res://world/materials/chao.gdshader")
## Peças de entulho por bloco (64 x 64 m), pela qualidade gráfica.
const RUBBLE_PER_CHUNK := {"minima": 8, "baixa": 24, "media": 60, "alta": 120, "ultra": 200}

static var _scenes := {}
static var _ground_material: ShaderMaterial
static var _heights := {}
## Os números do chão (ver chao.gdshader) e a textura que os leva.
static var _ground_data := {"limites": Vector4(-64, -64, 384, 256), "wet": 0.0, "mar": -6.0}
static var _ground_texture: ImageTexture
static var _rubble := {}
static var _shape_boxes := {}


## Veste o bloco (já na árvore de cena). Retorna quantas peças trocou.
static func dress(chunk: Node3D) -> int:
	var count := 0
	for node: Node in chunk.find_children("*", "Node3D", true, false):
		count += int(dress_node(node))
	return count


## Uma peça só (o carregador de blocos faz aos poucos, um pedaço por quadro).
static func dress_node(node: Node) -> bool:
	if node.has_meta(META) or not node.is_inside_tree():
		return false
	var node_name := String(node.name)
	if (node_name.begins_with("Tree_") or node_name.begins_with("Arvore")) and node.has_node("Trunk") and node.has_node("Crown"):
		return _dress_tree(node as Node3D)
	if node_name.begins_with("Rock_") or node_name.begins_with("Rocha"):
		return _dress_rock(node as Node3D)
	if node_name.begins_with("Arbusto"):
		return _dress_bush(node as Node3D)
	if node is MeshInstance3D and ((node as MeshInstance3D).mesh is PlaneMesh or node.has_meta("terrain_plane")):
		return _dress_ground(node as MeshInstance3D)
	return false


## Chão do bloco: o material liso vira o do shader (terra, laje e as ruas do plano da cidade), que
## sai da posição do mundo: um material só para todos os blocos.
static func _dress_ground(ground: MeshInstance3D) -> bool:
	var material := ground.get_active_material(0) as StandardMaterial3D
	if material == null or material.albedo_texture == null or not material.albedo_texture.resource_path.contains("/ground_"):
		return false
	ground.material_override = ground_material()
	ground.set_meta(META, true)
	_scatter_rubble(ground)
	return true


static func ground_material() -> ShaderMaterial:
	if _ground_material == null:
		_ground_material = ShaderMaterial.new()
		_ground_material.shader = GROUND_SHADER
		for kind: String in ["terra", "laje", "asfalto"]:
			for map: String in ["cor", "normal"]:
				_ground_material.set_shader_parameter("%s_%s" % [kind, map], load("res://assets/proprios/chao_%s_%s.png" % [kind, map]))
		for map: String in ["ruido", "plano"]:
			_ground_material.set_shader_parameter(map, load("res://assets/proprios/chao_%s.png" % map))
		_send_ground()
	return _ground_material


## Muda um número do chão: "limites", "wet" (chuva) ou "mar".
static func set_ground(key: String, value: Variant) -> void:
	if value is float and is_equal_approx(value, _ground_data[key]):
		return
	_ground_data[key] = value
	if _ground_material:
		_send_ground()


static func _send_ground() -> void:
	var image := Image.create(2, 1, false, Image.FORMAT_RGBAF)
	var limits: Vector4 = _ground_data.limites
	image.set_pixel(0, 0, Color(limits.x, limits.y, limits.z, limits.w))
	image.set_pixel(1, 0, Color(_ground_data.wet, _ground_data.mar, 0.0, 0.0))
	if _ground_texture == null:
		_ground_texture = ImageTexture.create_from_image(image)
	else:
		_ground_texture.update(image)
	_ground_material.set_shader_parameter("dados", _ground_texture)


## Entulho espalhado no chão do bloco (cada tipo é uma malha só com várias cópias: poucas
## chamadas de desenho). A posição vem do bloco: igual em todas as máquinas.
static func _scatter_rubble(ground: MeshInstance3D) -> void:
	var count: int = RUBBLE_PER_CHUNK.get(Settings.graphics_quality, 60)
	if count <= 0:
		return
	var plane: PlaneMesh = ground.get_meta("terrain_plane", ground.mesh)
	var size := plane.size
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(Vector2i(roundi(ground.global_position.x), roundi(ground.global_position.z))))
	var blocked := _blocked_areas(ground)
	for kind: Array in RUBBLE:
		var piece := _rubble_piece(String(kind[0]))
		if piece.is_empty():
			continue
		var source_mesh: Mesh = piece[0]
		var base: Transform3D = piece[1]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = source_mesh
		multimesh.instance_count = count / RUBBLE.size()
		var placed: Array[Transform3D] = []
		for i in multimesh.instance_count:
			var at := Vector3(rng.randf_range(-0.5, 0.5) * size.x, 0.0, rng.randf_range(-0.5, 0.5) * size.y)
			var spot := ground.global_transform * at
			at.y = TerrainShape.height(spot.x, spot.z)
			if _is_blocked(ground.global_transform * at, blocked):
				continue
			var grow := rng.randf_range(0.6, 1.2) * float(kind[1])
			var tilt := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))
			placed.append(Transform3D(tilt.scaled(Vector3.ONE * grow), at) * base)
		multimesh.instance_count = placed.size()
		for i in placed.size():
			multimesh.set_instance_transform(i, placed[i])
		var field := MultiMeshInstance3D.new()
		field.name = "Entulho"
		field.multimesh = multimesh
		field.visibility_range_end = 80.0
		ground.add_child(field)


## Malha e posição dela dentro da cena de um entulho ([] se não tem), lidas uma vez só.
static func _rubble_piece(path: String) -> Array:
	if _rubble.has(path):
		return _rubble[path]
	var found := []
	var scene := load(path) as PackedScene
	if scene:
		var sample := scene.instantiate() as Node3D
		var meshes := sample.find_children("*", "MeshInstance3D", true, false)
		if not meshes.is_empty():
			var source := meshes[0] as MeshInstance3D
			var base := source.transform
			var node := source.get_parent()
			while node != sample and node is Node3D:
				base = (node as Node3D).transform * base
				node = node.get_parent()
			found = [source.mesh, base]
		sample.free()
	_rubble[path] = found
	return found


## Caixa em volta de uma forma de colisão (sem montar a malha de depuração, que é cara).
static func _shape_box(shape: Shape3D) -> AABB:
	if shape is BoxShape3D:
		var size := (shape as BoxShape3D).size
		return AABB(-size * 0.5, size)
	if _shape_boxes.has(shape):
		return _shape_boxes[shape]
	var box := AABB()
	if shape is ConcavePolygonShape3D or shape is ConvexPolygonShape3D:
		var points: PackedVector3Array = (shape as ConcavePolygonShape3D).get_faces() if shape is ConcavePolygonShape3D else (shape as ConvexPolygonShape3D).points
		if not points.is_empty():
			box = AABB(points[0], Vector3.ZERO)
			for point in points:
				box = box.expand(point)
	else:
		box = shape.get_debug_mesh().get_aabb()
	if not shape.resource_path.is_empty():
		_shape_boxes[shape] = box
	return box


## Áreas (no chão, em x/z) ocupadas por peças com colisão do bloco: casas, muros, carros,
## calçadas, ruas. O entulho não nasce dentro delas.
static func _blocked_areas(ground: MeshInstance3D) -> Array[Rect2]:
	var areas: Array[Rect2] = []
	var chunk := ground.get_parent().get_parent()
	for shape_node in chunk.find_children("*", "CollisionShape3D", true, false):
		var collision := shape_node as CollisionShape3D
		if collision.shape == null or collision.get_parent() == ground.get_parent():
			continue
		var box := collision.global_transform * _shape_box(collision.shape)
		if box.end.y < 0.05:
			continue
		areas.append(Rect2(box.position.x - 0.6, box.position.z - 0.6, box.size.x + 1.2, box.size.z + 1.2))
	# Ruas e calçadas (peças visuais grandes sem colisão própria) também ficam limpas.
	for mesh_node in chunk.find_children("*", "MeshInstance3D", true, false):
		var mesh := mesh_node as MeshInstance3D
		if mesh == ground or not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		var box := mesh.global_transform * mesh.get_aabb()
		if box.size.y < 0.6 and maxf(box.size.x, box.size.z) > 2.5 and box.position.y < 0.5:
			areas.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))
	return areas


static func _is_blocked(at: Vector3, areas: Array[Rect2]) -> bool:
	var point := Vector2(at.x, at.z)
	for area in areas:
		if area.has_point(point):
			return true
	return false


static func _dress_tree(tree: Node3D) -> bool:
	var trunk_mesh := tree.get_node_or_null("Trunk/Mesh") as MeshInstance3D
	var crown_mesh := tree.get_node_or_null("Crown/Mesh") as MeshInstance3D
	var crown := tree.get_node("Crown") as Node3D
	if trunk_mesh == null or crown_mesh == null:
		return false
	var top := crown.position.y + 0.8
	var roll := _hash01(tree.global_position)
	var pick: String = DEAD_TREES[int(roll * 97.0) % DEAD_TREES.size()]
	# Um pouco maior que a caixa: galho seco é vazado e parecia menor.
	var model := _place(tree, pick, top * 1.4, roll)
	if model == null:
		return false
	_hide([trunk_mesh, crown_mesh], tree, model)
	return true


static func _dress_rock(rock: Node3D) -> bool:
	var mesh := rock.get_node_or_null("Mesh") as MeshInstance3D
	if mesh == null:
		mesh = rock.get_node_or_null("Stone/Mesh") as MeshInstance3D
	if mesh == null or not (mesh.mesh is BoxMesh):
		return false
	var box := (mesh.mesh as BoxMesh).size
	var roll := _hash01(rock.global_position)
	var holder := Node3D.new()
	holder.name = "Natureza"
	mesh.get_parent().add_child(holder)
	holder.position = mesh.position - Vector3(0, box.y * 0.5, 0)
	var model := _place(holder, ROCKS[int(roll * 53.0) % ROCKS.size()], box.y * 1.15, roll)
	if model == null:
		holder.queue_free()
		return false
	# Pedra também alarga: a caixa é larga e baixa, o modelo é mais alto que largo.
	var width := maxf(box.x, box.z)
	model.scale.x = model.scale.y * clampf(width / box.y, 0.8, 1.8)
	model.scale.z = model.scale.x
	_hide([mesh], rock, holder)
	return true


static func _dress_bush(bush: Node3D) -> bool:
	var balls: Array = []
	var height := 0.0
	for child in bush.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh is SphereMesh:
			balls.append(child)
			height = maxf(height, (child as Node3D).position.y + ((child as MeshInstance3D).mesh as SphereMesh).height * 0.5)
	if balls.is_empty():
		return false
	var roll := _hash01(bush.global_position)
	var model := _place(bush, BUSHES[int(roll * 71.0) % BUSHES.size()], maxf(height, 0.6) * 1.2, roll)
	if model == null:
		return false
	# Mato queimado (a "seca" mais ainda).
	_tint(model, DRY_TINT * (0.8 if String(bush.name).begins_with("ArbustoSeco") else 1.0))
	_hide(balls, bush, model)
	return true


## Põe o modelo `pick` em `parent`, com a altura `height` e um giro sorteado pela posição.
static func _place(parent: Node3D, pick: String, height: float, roll: float) -> Node3D:
	var scene := _scene(pick)
	if scene == null:
		return null
	var model := scene.instantiate() as Node3D
	model.name = "Modelo"
	parent.add_child(model)
	var natural: float = _heights.get(pick, 0.0)
	if natural <= 0.0:
		natural = _height_of(model)
		_heights[pick] = natural
	var factor := height / natural if natural > 0.01 else 1.0
	model.scale = Vector3.ONE * factor * lerpf(0.9, 1.1, fposmod(roll * 7.0, 1.0))
	model.rotation.y = roll * TAU * 13.0
	return model


static func _hide(meshes: Array, owner_node: Node3D, model: Node3D) -> void:
	for mesh: Node in meshes:
		(mesh as Node3D).visible = false
	owner_node.set_meta(META, true)
	# Árvore que fica transparente na frente da câmera: passa a apagar o modelo novo.
	var occluder: FadeOccluder = owner_node as FadeOccluder
	if occluder == null:
		var parent := owner_node.get_parent()
		occluder = parent as FadeOccluder
	if occluder:
		occluder.replace_meshes(meshes, model)


static func _tint(model: Node3D, color: Color) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if material and material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				var copy := material.duplicate() as BaseMaterial3D
				copy.albedo_color = material.albedo_color * color
				mesh.set_surface_override_material(surface, copy)


static func _scene(pick: String) -> PackedScene:
	if not _scenes.has(pick):
		var path := DIR + pick + ".glb"
		_scenes[pick] = load(path) if ResourceLoader.exists(path) else null
	return _scenes[pick]


static func _height_of(model: Node3D) -> float:
	var top := 0.0
	var inverse := model.global_transform.affine_inverse()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var aabb := inverse * mesh.global_transform * mesh.get_aabb()
		top = maxf(top, aabb.end.y)
	return top


## Número de 0 a 1 que só depende da posição (igual em todas as máquinas).
static func _hash01(at: Vector3) -> float:
	var h := absi(hash(Vector3i(roundi(at.x * 10.0), roundi(at.y * 10.0), roundi(at.z * 10.0))))
	return float(h % 100003) / 100003.0
