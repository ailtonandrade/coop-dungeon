extends SceneTree
## Colisão de um veículo a partir da própria malha, enxuta: -- <modelo>[=triângulos]...
## Sai em assets/proprios/<modelo>_colisao.res, para as peças do mapa apontarem.

const OUT := "res://assets/proprios/"
## Ressalto que se vê mas não segura o pé (caixa de roda dentro da caçamba): o que está na caixa
## desce para a altura do piso.
const FLAT := {"picape": [AABB(Vector3(-0.80, 0.70, -1.98), Vector3(1.60, 0.36, 1.12)), 0.72]}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var id := arg.get_slice("=", 0)
		var wanted := int(arg.get_slice("=", 1)) if "=" in arg else 1400
		var mesh: ArrayMesh = load(OUT + id + ".res")
		var tool := SurfaceTool.new()
		# Só a posição: as costuras da textura não podem abrir a lataria.
		var arrays := mesh.surface_get_arrays(0)
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
			tool.add_vertex(points[i].snappedf(0.0005))
		tool.index()
		var clean := tool.commit_to_arrays()
		var index: PackedInt32Array = clean[Mesh.ARRAY_INDEX]
		points = clean[Mesh.ARRAY_VERTEX]
		tool.create_from_arrays(clean)
		if FLAT.has(id):
			for i in points.size():
				if (FLAT[id][0] as AABB).has_point(points[i]):
					points[i].y = FLAT[id][1]
			clean[Mesh.ARRAY_VERTEX] = points
			tool.create_from_arrays(clean)
		var fewer := tool.generate_lod(0.02, wanted * 3)
		if fewer.size() >= 3:
			index = fewer
		var faces := PackedVector3Array()
		for i in index:
			faces.append(points[i])
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		ResourceSaver.save(shape, OUT + id + "_colisao.res", ResourceSaver.FLAG_COMPRESS)
		@warning_ignore("integer_division")
		print("COLISAO %s %d triângulos" % [id, faces.size() / 3])
	quit()
