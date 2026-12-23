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
const RUBBLE := [["res://assets/props/CinderBlock.glb", 1.0], ["res://assets/props/TrashBag_1.glb", 1.0], ["res://assets/props/nature/Rock_1.glb", 0.25], ["res://assets/props/nature/Rock_3.glb", 0.2],
	["res://assets/props/nature/Bush_Small.glb", 0.45], ["res://assets/props/nature/Bush.glb", 0.35]]
const META := "nature_dressed"
const GROUND_SHADER := preload("res://world/materials/chao.gdshader")
## Peças de entulho por bloco (64 x 64 m), pela qualidade gráfica.
const RUBBLE_PER_CHUNK := {"minima": 8, "baixa": 24, "media": 60, "alta": 120, "ultra": 200}

static var _scenes := {}
static var _ground_materials := {}
## Cor média do chão por bloco (Vector2i -> Color) e o mapa dela que os materiais do chão leem.
static var _chunk_colors := {}
static var _blend_texture: ImageTexture
static var _blend_origin := Vector2i.ZERO
static var _blend_size := Vector2i.ONE
static var _heights := {}


## Veste o bloco (já na árvore de cena). Retorna quantas peças trocou.
static func dress(chunk: Node3D) -> int:
	var count := 0
	for node: Node in chunk.find_children("*", "Node3D", true, false):
		if node.has_meta(META) or not node.is_inside_tree():
			continue
		var node_name := String(node.name)
		if (node_name.begins_with("Tree_") or node_name.begins_with("Arvore")) and node.has_node("Trunk") and node.has_node("Crown"):
			count += int(_dress_tree(node as Node3D))
		elif (node_name.begins_with("Rock_") or node_name.begins_with("Rocha")):
			count += int(_dress_rock(node as Node3D))
		elif node_name.begins_with("Arbusto"):
			count += int(_dress_bush(node as Node3D))
		elif node is MeshInstance3D and ((node as MeshInstance3D).mesh is PlaneMesh or node.has_meta("terrain_plane")):
			count += int(_dress_ground(node as MeshInstance3D))
	return count


## Chão do bloco: o material liso vira o do shader com manchas, misturado nas divisas com o
## chão dos blocos vizinhos; chão verde ganha capim.
static func _dress_ground(ground: MeshInstance3D) -> bool:
	var material := ground.get_active_material(0) as StandardMaterial3D
	if material == null or material.albedo_texture == null or not material.albedo_texture.resource_path.contains("/ground_"):
		return false
	var average := _average_color(material.albedo_texture)
	var cell := Vector2i(floori(ground.global_position.x / 64.0), floori(ground.global_position.z / 64.0))
	_chunk_colors[cell] = _dry(average)
	_rebuild_blend_map()
	var key := material.albedo_texture.resource_path + str(material.uv1_scale)
	if not _ground_materials.has(key):
		var shader := ShaderMaterial.new()
		shader.shader = GROUND_SHADER
		shader.set_shader_parameter("base_texture", material.albedo_texture)
		shader.set_shader_parameter("uv_scale", Vector2(material.uv1_scale.x, material.uv1_scale.y))
		var linear := average.srgb_to_linear()
		shader.set_shader_parameter("own_color", Vector3(linear.r, linear.g, linear.b))
		_ground_materials[key] = shader
	_apply_blend(_ground_materials[key])
	ground.material_override = _ground_materials[key]
	ground.set_meta(META, true)
	_scatter_rubble(ground)
	return true


## Chão seco: verde vira mato morto (não tem água no mundo), puxado para poeira cinza-oliva.
static func _dry(color: Color) -> Color:
	var gray := (color.r + color.g + color.b) / 3.0
	var dust := Color(gray * 1.1, gray * 1.04, gray * 0.88)
	var green := color.g > color.r * 1.1 and color.g > color.b * 1.1
	return dust.lerp(color, 0.12 if green else 0.5)


static func _average_color(texture: Texture2D) -> Color:
	var image := texture.get_image()
	if image == null:
		return Color(0.5, 0.5, 0.5)
	image = image.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.resize(1, 1, Image.INTERPOLATE_BILINEAR)
	return image.get_pixel(0, 0)


## Mapa de cores dos blocos conhecidos; bloco ainda não carregado pega a cor do vizinho
## conhecido mais perto (a divisa com ele não escurece).
static func _rebuild_blend_map() -> void:
	var low := Vector2i(1 << 20, 1 << 20)
	var high := -low
	for cell: Vector2i in _chunk_colors:
		low = Vector2i(mini(low.x, cell.x), mini(low.y, cell.y))
		high = Vector2i(maxi(high.x, cell.x), maxi(high.y, cell.y))
	low -= Vector2i.ONE
	high += Vector2i.ONE
	var size := high - low + Vector2i.ONE
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	for y in size.y:
		for x in size.x:
			var cell := low + Vector2i(x, y)
			var color: Color = _chunk_colors.get(cell, Color(-1, 0, 0))
			if color.r < 0.0:
				var best := INF
				for known: Vector2i in _chunk_colors:
					var dist := Vector2(known - cell).length_squared()
					if dist < best:
						best = dist
						color = _chunk_colors[known]
			image.set_pixel(x, y, color)
	if _blend_texture == null or _blend_size != size:
		_blend_texture = ImageTexture.create_from_image(image)
	else:
		_blend_texture.update(image)
	_blend_origin = low
	_blend_size = size
	for material: ShaderMaterial in _ground_materials.values():
		_apply_blend(material)


static func _apply_blend(material: ShaderMaterial) -> void:
	material.set_shader_parameter("blend_map", _blend_texture)
	material.set_shader_parameter("blend_origin", Vector2(_blend_origin))
	material.set_shader_parameter("blend_size", Vector2(_blend_size))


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
		var scene := load(String(kind[0])) as PackedScene
		if scene == null:
			continue
		var sample := scene.instantiate() as Node3D
		var meshes := sample.find_children("*", "MeshInstance3D", true, false)
		if meshes.is_empty():
			sample.free()
			continue
		var source := meshes[0] as MeshInstance3D
		var source_mesh := source.mesh
		var base := source.transform
		var node := source.get_parent()
		while node != sample and node is Node3D:
			base = (node as Node3D).transform * base
			node = node.get_parent()
		sample.free()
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


## Áreas (no chão, em x/z) ocupadas por peças com colisão do bloco: casas, muros, carros,
## calçadas, ruas. O entulho não nasce dentro delas.
static func _blocked_areas(ground: MeshInstance3D) -> Array[Rect2]:
	var areas: Array[Rect2] = []
	var chunk := ground.get_parent().get_parent()
	for shape_node in chunk.find_children("*", "CollisionShape3D", true, false):
		var collision := shape_node as CollisionShape3D
		if collision.shape == null or collision.get_parent() == ground.get_parent():
			continue
		var box := collision.global_transform * collision.shape.get_debug_mesh().get_aabb()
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
