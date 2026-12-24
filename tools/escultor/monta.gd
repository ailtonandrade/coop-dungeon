extends SceneTree
## Parte do Godot no escultor: reduz a malha, abre o UV e monta o recurso final.
## Chamado por esculpir.py: -- reduz|monta <pasta de trabalho> <nome> <triângulos> [lado da textura]

const Skins := preload("res://tools/escultor/material.gd")
const OUT := "res://assets/proprios/"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args[0] == "reduz":
		_reduce(args[1], int(args[3]), float(args[4]))
	else:
		_assemble(args[1], args[2])
	quit()


func _floats(path: String) -> PackedFloat32Array:
	return FileAccess.get_file_as_bytes(path).to_float32_array()


func _vectors(path: String) -> PackedVector3Array:
	return FileAccess.get_file_as_bytes(path).to_vector3_array()


func _write(path: String, bytes: PackedByteArray) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_buffer(bytes)


func _reduce(dir: String, triangles: int, texels: float) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vectors(dir + "/v.bin")
	arrays[Mesh.ARRAY_NORMAL] = _vectors(dir + "/n.bin")
	arrays[Mesh.ARRAY_INDEX] = FileAccess.get_file_as_bytes(dir + "/t.bin").to_int32_array()
	var tool := SurfaceTool.new()
	tool.create_from_arrays(arrays)
	var index := tool.generate_lod(1e9, triangles * 3)
	arrays[Mesh.ARRAY_INDEX] = index
	# Só os vértices que sobraram.
	var remap := {}
	var kept := PackedInt32Array()
	for i in index.size():
		if not remap.has(index[i]):
			remap[index[i]] = kept.size()
			kept.append(index[i])
		index[i] = remap[index[i]]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in kept:
		vertices.append(arrays[Mesh.ARRAY_VERTEX][i])
		normals.append(arrays[Mesh.ARRAY_NORMAL][i])
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.lightmap_unwrap(Transform3D.IDENTITY, texels)
	var open := mesh.surface_get_arrays(0)
	open[Mesh.ARRAY_TEX_UV] = open[Mesh.ARRAY_TEX_UV2]
	open[Mesh.ARRAY_TEX_UV2] = null
	tool.create_from_arrays(open)
	tool.generate_tangents()
	open = tool.commit_to_arrays()
	_write(dir + "/lv.bin", (open[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
	_write(dir + "/ln.bin", (open[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array())
	_write(dir + "/lt.bin", (open[Mesh.ARRAY_TANGENT] as PackedFloat32Array).to_byte_array())
	_write(dir + "/lu.bin", (open[Mesh.ARRAY_TEX_UV] as PackedVector2Array).to_byte_array())
	_write(dir + "/li.bin", (open[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
	print("REDUZIU %d -> %d triângulos, %d vértices" % [FileAccess.get_file_as_bytes(dir + "/t.bin").size() / 12, open[Mesh.ARRAY_INDEX].size() / 3, open[Mesh.ARRAY_VERTEX].size()])


func _assemble(dir: String, id: String) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vectors(dir + "/lv.bin")
	arrays[Mesh.ARRAY_NORMAL] = _vectors(dir + "/ln.bin")
	arrays[Mesh.ARRAY_TANGENT] = _floats(dir + "/lt.bin")
	arrays[Mesh.ARRAY_TEX_UV] = FileAccess.get_file_as_bytes(dir + "/lu.bin").to_vector2_array()
	arrays[Mesh.ARRAY_INDEX] = FileAccess.get_file_as_bytes(dir + "/li.bin").to_int32_array()
	var bones: Array = []
	if FileAccess.file_exists(dir + "/ossos.json"):
		bones = JSON.parse_string(FileAccess.get_file_as_string(dir + "/ossos.json"))
		arrays[Mesh.ARRAY_BONES] = FileAccess.get_file_as_bytes(dir + "/lb.bin").to_int32_array()
		arrays[Mesh.ARRAY_WEIGHTS] = _floats(dir + "/lw.bin")
	var material := Skins.make(id)
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, material, id)
	importer.generate_lods(60.0, 25.0, [])
	var mesh := importer.get_mesh()
	mesh.resource_name = id
	ResourceSaver.save(mesh, OUT + id + ".res", ResourceSaver.FLAG_COMPRESS)
	_wrap(id, mesh)
	print("MONTOU ", id, " ", mesh.get_aabb())


## Cena pronta para pôr nas peças do mapa e nas fichas (assets/proprios/<id>.tscn). Quem tem ossos não ganha cena.
func _wrap(id: String, mesh: ArrayMesh) -> void:
	if mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_BONES:
		return
	var top := Node3D.new()
	top.name = id.to_pascal_case()
	var piece := MeshInstance3D.new()
	piece.name = "Malha"
	piece.mesh = load(OUT + id + ".res")
	top.add_child(piece)
	piece.owner = top
	var scene := PackedScene.new()
	scene.pack(top)
	ResourceSaver.save(scene, OUT + id + ".tscn")
	top.free()
