extends RefCounted
## Junta as malhas paradas de um bloco (as regras são do StaticBatcher) sem travar o jogo:
##  1. junta o que ler: `collect` olha as peças aos poucos, no tempo que o quadro der;
##  2. a conta pesada (somar as malhas e simplificar para longe) roda em outras threads;
##  3. `finish` cria uma malha por quadro, escondida, e no fim troca tudo de uma vez.
## `run_now` faz as três seguidas (primeiro carregamento, testes, sair do modo construtor).
## Carregado pelo caminho (sem class_name).

const Batcher := preload("res://world/static_batcher.gd")

## Dados das malhas já lidas (malha -> uma lista por superfície): ler de volta da placa de vídeo é
## caro (ela para e espera), e as mesmas peças se repetem nos blocos.
static var _arrays := {}

var _chunk: WeakRef
var _skip := {}
var _todo: Array[Node] = []
var _next := 0
var _to_chunk := Transform3D.IDENTITY
var _groups := {}  # chave -> {material, parts: [[arrays, xform]], cast, layers, tier, out, lods, done, task}
var _hidden: Array[MeshInstance3D] = []
var _made: Array[MeshInstance3D] = []
var _order: Array = []
var _stage := 0
var cancelled := false


func _init(chunk: Node3D, skip_names: Dictionary) -> void:
	_chunk = weakref(chunk)
	_skip = skip_names
	_todo = chunk.find_children("*", "MeshInstance3D", true, false)
	_to_chunk = chunk.global_transform.affine_inverse()


## Uma fatia de trabalho, até o relógio `until` (Time.get_ticks_usec). Devolve true quando acabou.
func work(until: int) -> bool:
	var chunk := _chunk.get_ref() as Node3D
	if cancelled or chunk == null or not chunk.is_inside_tree():
		return true
	match _stage:
		0:
			while _next < _todo.size():
				_collect(_todo[_next], chunk)
				_next += 1
				if Time.get_ticks_usec() > until:
					return false
			_todo.clear()
			_next = 0
			_order = _groups.values()
			for group: Dictionary in _order:
				group.task = WorkerThreadPool.add_task(_merge.bind(group))
				Batcher.track(group.task)
			_stage = 1
		1:
			while _next < _order.size():
				var group: Dictionary = _order[_next]
				if not group.done:
					return false
				_build(chunk, group)
				_next += 1
				if Time.get_ticks_usec() > until:
					return false
			_flip(chunk)
			return true
	return false


func run_now() -> Vector2i:
	while not work(9223372036854775807):
		for group: Dictionary in _order:
			if not group.done:
				Batcher.wait_task(group.task)
	return Vector2i(_hidden.size(), _made.size())


func _collect(node: Node, chunk: Node3D) -> void:
	var mesh := node as MeshInstance3D
	if not is_instance_valid(node) or not Batcher.can_batch(mesh, chunk, _skip) or Batcher.glows(mesh):
		return
	var xform := _to_chunk * mesh.global_transform
	var box := xform * mesh.get_aabb()
	var center := box.get_center()
	var cell := Vector2i(floori(center.x / Batcher.CELL), floori(center.z / Batcher.CELL))
	var tier := Graphics.tier_of(maxf(box.size.x, maxf(box.size.y, box.size.z)))
	if mesh.has_meta(Graphics.TIER_META):
		# Quem criou a peça já escolheu a faixa (moldura fina de um letreiro grande).
		tier = mesh.get_meta(Graphics.TIER_META)[0]
	for surface in mesh.mesh.get_surface_count():
		var material := mesh.get_active_material(surface)
		if material == null or not Batcher.opaque(material):
			continue
		var key := "%s|%s|%s|%d|%d" % [cell, tier, Batcher.material_key(material), mesh.cast_shadow, mesh.layers]
		if not _groups.has(key):
			_groups[key] = {"material": material, "parts": [], "out": [], "lods": null, "done": false, "cast": mesh.cast_shadow, "layers": mesh.layers, "tier": tier,
				"tangents": not (material is BaseMaterial3D) or (material as BaseMaterial3D).normal_enabled}
		(_groups[key].parts as Array).append([_surface(mesh.mesh, surface), xform])
	_hidden.append(mesh)


static func _surface(mesh: Mesh, surface: int) -> Array:
	var known: Array = _arrays.get(mesh, [])
	if known.is_empty():
		known.resize(mesh.get_surface_count())
	if known.size() <= surface:
		return mesh.surface_get_arrays(surface)
	if known[surface] == null:
		known[surface] = (mesh as PrimitiveMesh).get_mesh_arrays() if mesh is PrimitiveMesh else mesh.surface_get_arrays(surface)
		# Só guarda o que vem de arquivo (se repete); caixa feita por código nasce diferente em cada peça.
		if not mesh.resource_path.is_empty():
			_arrays[mesh] = known
	return known[surface]


## Em outra thread, só conta: soma as peças do grupo numa malha e faz as versões simplificadas.
static func _merge(group: Dictionary) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uvs2 := PackedVector2Array()
	var indices := PackedInt32Array()
	var with := {}
	for part: Array in group.parts:
		for channel: int in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			if part[0][channel] != null and not part[0][channel].is_empty():
				with[channel] = true
	if not group.tangents:
		with.erase(Mesh.ARRAY_TANGENT)
	for part: Array in group.parts:
		var arrays: Array = part[0]
		var xform: Transform3D = part[1]
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var first := vertices.size()
		var count := points.size()
		vertices.append_array(xform * points)
		var turn := Transform3D(xform.basis.inverse().transposed(), Vector3.ZERO)
		if arrays[Mesh.ARRAY_NORMAL] != null:
			normals.append_array(turn * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))
		else:
			normals.resize(first + count)
		if with.has(Mesh.ARRAY_TANGENT):
			tangents.append_array(_turned(arrays[Mesh.ARRAY_TANGENT], xform.basis, count))
		if with.has(Mesh.ARRAY_COLOR):
			if arrays[Mesh.ARRAY_COLOR] != null and not arrays[Mesh.ARRAY_COLOR].is_empty():
				colors.append_array(arrays[Mesh.ARRAY_COLOR])
			else:
				var white := PackedColorArray()
				white.resize(count)
				white.fill(Color.WHITE)
				colors.append_array(white)
		if with.has(Mesh.ARRAY_TEX_UV):
			if arrays[Mesh.ARRAY_TEX_UV] != null:
				uvs.append_array(arrays[Mesh.ARRAY_TEX_UV])
			uvs.resize(first + count)
		if with.has(Mesh.ARRAY_TEX_UV2):
			if arrays[Mesh.ARRAY_TEX_UV2] != null:
				uvs2.append_array(arrays[Mesh.ARRAY_TEX_UV2])
			uvs2.resize(first + count)
		if arrays[Mesh.ARRAY_INDEX] != null and not arrays[Mesh.ARRAY_INDEX].is_empty():
			var own: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var at := indices.size()
			indices.append_array(own)
			if first > 0:
				for i in range(at, indices.size()):
					indices[i] += first
		else:
			for i in count:
				indices.append(first + i)
	var merged := []
	merged.resize(Mesh.ARRAY_MAX)
	merged[Mesh.ARRAY_VERTEX] = vertices
	merged[Mesh.ARRAY_NORMAL] = normals
	if with.has(Mesh.ARRAY_TANGENT):
		merged[Mesh.ARRAY_TANGENT] = tangents
	if with.has(Mesh.ARRAY_COLOR):
		merged[Mesh.ARRAY_COLOR] = colors
	if with.has(Mesh.ARRAY_TEX_UV):
		merged[Mesh.ARRAY_TEX_UV] = uvs
	if with.has(Mesh.ARRAY_TEX_UV2):
		merged[Mesh.ARRAY_TEX_UV2] = uvs2
	merged[Mesh.ARRAY_INDEX] = indices
	group.lods = Batcher.with_lods(merged) if indices.size() / 3 >= Batcher.LOD_MIN_TRIANGLES else null
	group.out = merged
	group.done = true


## Tangentes giradas com a peça (o quarto número, o lado, fica).
static func _turned(source: Variant, turn: Basis, count: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if source == null or (source as PackedFloat32Array).size() < count * 4:
		out.resize(count * 4)
		for i in count:
			out[i * 4] = 1.0
			out[i * 4 + 3] = 1.0
		return out
	out = (source as PackedFloat32Array).duplicate()
	for i in range(0, count * 4, 4):
		var t := (turn * Vector3(out[i], out[i + 1], out[i + 2])).normalized()
		out[i] = t.x
		out[i + 1] = t.y
		out[i + 2] = t.z
	return out


## Uma malha pronta entra na cena, ainda escondida.
func _build(chunk: Node3D, group: Dictionary) -> void:
	var mesh: ArrayMesh
	if group.lods:
		mesh = (group.lods as ImporterMesh).get_mesh()
	else:
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, group.out)
	var merged := MeshInstance3D.new()
	merged.name = "Lote_%d" % _made.size()
	merged.visible = false
	merged.mesh = mesh
	merged.material_override = group.material
	merged.cast_shadow = group.cast
	merged.layers = group.layers
	# Alcance da faixa das peças + o raio do lote (medido pelo centro dele).
	var lot_box := mesh.get_aabb()
	merged.set_meta(Graphics.TIER_META, [group.tier, Vector2(lot_box.size.x, lot_box.size.z).length() / 2.0])
	chunk.add_child(merged)
	_made.append(merged)
	group.parts = []
	group.lods = null
	group.out = []


func _flip(chunk: Node3D) -> void:
	var gone: Array[MeshInstance3D] = []
	for mesh: Variant in _hidden:
		if is_instance_valid(mesh):
			(mesh as MeshInstance3D).visible = false
			gone.append(mesh)
	for merged in _made:
		merged.visible = true
	chunk.set_meta(Batcher.META, [gone, _made] if not gone.is_empty() else [])
