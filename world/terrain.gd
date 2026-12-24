class_name Terrain
## Relevo do chão: aclive e declive suaves e contínuos entre os blocos (o mesmo valor em
## qualquer máquina, sai de uma função do mundo, não do bloco). Plano na vila, no laboratório
## e na caverna. O chão só desce (altura <= 0): o que nasce em y = 0 cai no chão, nunca fica
## preso embaixo dele.
##
## Ao carregar um bloco (WorldStreamer), `shape_chunk` troca o chão plano por uma malha com
## relevo e colisão de mapa de altura, e desce cada peça para a altura do chão onde ela está.

## Profundidade máxima dos vales (m) e tamanho das ondulações (m).
const DEPTH := 4.5
const WAVELENGTH := 150.0
## Lugares planos: [centro x, centro z, raio plano, raio da transição] (mundo, m).
const FLAT := [[32.0, 32.0, 40.0, 75.0], [152.0, 168.0, 26.0, 50.0], [160.0, 92.0, 14.0, 34.0], [288.0, 96.0, 42.0, 70.0],
	[-14.0, 26.0, 9.0, 24.0], [70.0, 14.0, 9.0, 22.0]]
## Lado da célula da malha do chão (m).
const STEP := 2.0
const CHUNK := 64.0
## Grupos do bloco cujas peças descem uma a uma (o grupo em si fica parado).
const GROUPS := ["Cenario", "Escombros", "Cidade", "Lojas", "Laboratorio", "LabDemolido", "Placas", "Bloqueio", "Achados"]

static var _noise: FastNoiseLite
## Chão adiantado por `prepare` (canto do bloco -> {data}).
static var _ready_ground := {}


static func height(x: float, z: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = 7342
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 1.0 / WAVELENGTH
		_noise.fractal_octaves = 3
		_noise.fractal_gain = 0.4
	var n := _noise.get_noise_2d(x, z) * 0.5 + 0.5   # 0..1
	var flat := 1.0
	for spot: Array in FLAT:
		var d := Vector2(x - float(spot[0]), z - float(spot[1])).length()
		flat = minf(flat, smoothstep(float(spot[2]), float(spot[3]), d))
	return -DEPTH * n * n * flat


static func normal(x: float, z: float) -> Vector3:
	var e := 1.0
	return Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized()


## Relevo no bloco recém-instanciado (posição do bloco já definida, antes das edições do mundo).
static func shape_chunk(chunk: Node3D) -> void:
	var nav := chunk.get_node_or_null("Navigation")
	if nav == null:
		return
	var origin := chunk.position
	var ground := nav.get_node_or_null("Ground") as StaticBody3D
	if ground:
		_shape_ground(ground, origin)
	for child in nav.get_children():
		if child == ground or child is GridMap:
			continue
		if child.scene_file_path.is_empty() and child.get_child_count() > 0 and not (child is CollisionObject3D) \
				and GROUPS.has(String(child.name)):
			for piece in child.get_children():
				_drop(piece as Node3D, origin)
		else:
			_drop(child as Node3D, origin)
	for title in ["Capricho", "Caminho_Lab4"]:
		var extra := chunk.get_node_or_null(title)
		if extra:
			for piece in extra.get_children():
				_drop(piece as Node3D, origin)


## Desce a peça até o chão; rua e calçada também deitam na inclinação.
static func _drop(piece: Node3D, origin: Vector3) -> void:
	if piece == null:
		return
	var at := origin + piece.position
	var dy := height(at.x, at.z)
	if dy == 0.0:
		return
	piece.position.y += dy
	if piece.scene_file_path.contains("street") or piece.scene_file_path.contains("sidewalk") \
			or piece.scene_file_path.contains("calcada"):
		var up := normal(at.x, at.z)
		var tilt := Quaternion(Vector3.UP, up)
		piece.basis = Basis(tilt) * piece.basis


## Alturas e malha do chão do bloco com canto em `base`, só conta (roda em outra thread enquanto o
## arquivo do bloco carrega). {} = plano.
static func ground_data(base: Vector3) -> Dictionary:
	var cells := int(CHUNK / STEP)
	var count := cells + 1
	var heights := PackedFloat32Array()
	heights.resize(count * count)
	var flat := true
	for j in count:
		for i in count:
			var h := height(base.x + i * STEP, base.z + j * STEP)
			heights[j * count + i] = h
			flat = flat and h == 0.0
	if flat:
		return {}
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := CHUNK * 0.5
	for j in count:
		for i in count:
			var corner := base + Vector3(i * STEP, 0, j * STEP)
			tool.set_uv(Vector2(float(i) / cells, float(j) / cells))
			tool.set_normal(normal(corner.x, corner.z))
			tool.add_vertex(Vector3(i * STEP - half, heights[j * count + i], j * STEP - half))
	for j in cells:
		for i in cells:
			var a := j * count + i
			tool.add_index(a)
			tool.add_index(a + 1)
			tool.add_index(a + count)
			tool.add_index(a + 1)
			tool.add_index(a + count + 1)
			tool.add_index(a + count)
	tool.generate_tangents()
	return {"heights": heights, "arrays": tool.commit_to_arrays()}


## Adianta o chão do bloco na origem `origin` em outra thread. Devolve a tarefa (quem pediu espera).
static func prepare(origin: Vector3) -> int:
	height(0.0, 0.0)   # o ruído nasce aqui, fora da thread
	var base := origin
	var slot := {}
	_ready_ground[Vector2i(roundi(base.x), roundi(base.z))] = slot
	return WorkerThreadPool.add_task(func() -> void: slot["data"] = ground_data(base))


static func _shape_ground(ground: StaticBody3D, origin: Vector3) -> void:
	var count := int(CHUNK / STEP) + 1
	var base := origin + ground.position - Vector3(CHUNK * 0.5, 0, CHUNK * 0.5)   # canto do bloco
	var spot := Vector2i(roundi(base.x), roundi(base.z))
	var slot: Dictionary = _ready_ground.get(spot, {})
	_ready_ground.erase(spot)
	var data: Dictionary = slot.data if slot.has("data") else ground_data(base)
	if data.is_empty():
		return
	# Colisão: mapa de altura (o corpo do chão está em y = -0.5; a malha em +0.5 dele).
	var collision := ground.get_node_or_null("Collision") as CollisionShape3D
	if collision:
		var shape := HeightMapShape3D.new()
		shape.map_width = count
		shape.map_depth = count
		shape.map_data = data.heights
		collision.shape = shape
		collision.position = Vector3(0, 0.5, 0)
		collision.scale = Vector3(STEP, 1, STEP)
	var mesh_node := ground.get_node_or_null("Mesh") as MeshInstance3D
	if mesh_node == null:
		return
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data.arrays)
	mesh_node.set_meta("terrain_plane", mesh_node.mesh)
	mesh_node.mesh = mesh
