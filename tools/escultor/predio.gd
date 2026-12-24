extends SceneTree
## Monta os prédios: caixas leves vestidas com as fachadas que repetem (fachada.py).
## Uso: godot --headless --path . -s tools/escultor/predio.gd   (gera assets/proprios/predio_*.tscn)

const Skins := preload("res://tools/escultor/material.gd")
const OUT := "res://assets/proprios/"
## Largura (x), altura e fundo (z), cor por cima da pintura.
const BUILDINGS := {
	"predio_baixo": [Vector3(12.46, 17.0, 14.54), Color(1.0, 0.95, 0.86)],
	"predio_medio": [Vector3(15.06, 25.0, 13.06), Color(0.90, 0.97, 1.0)],
	"predio_alto": [Vector3(20.64, 28.0, 16.64), Color(1.0, 0.90, 0.82)],
}
const GROUND := 4.0
const FLOORS := 6.0
const PARAPET := 1.0
const TILE := 8.0
## Onde a fachada do térreo pode ser cortada sem partir porta (metros dentro do desenho).
const GROUND_START := 7.8

var _tools := {}


func _initialize() -> void:
	for id: String in BUILDINGS:
		_build(id, BUILDINGS[id][0], BUILDINGS[id][1])
	quit()


func _build(id: String, size: Vector3, tint: Color) -> void:
	_tools = {}
	var half := Vector3(size.x, 0, size.z) * 0.5
	var top := size.y - PARAPET
	var stories := roundi((top - GROUND) / FLOORS)
	var story := (top - GROUND) / stories
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var wide := (size.x if side % 2 == 0 else size.z)
		var deep := (half.z if side % 2 == 0 else half.x)
		var tiles := roundf(wide / TILE * 2.0) * 0.5
		var start := GROUND_START / TILE
		_wall("fachada_terreo", turn, wide, deep, 0.0, GROUND, Rect2(start, 0.0, tiles, 1.0))
		_wall("fachada_andar", turn, wide, deep, GROUND, top, Rect2(0.0, 0.0, tiles, float(stories)))
		_wall("piso_cimento", turn, wide, deep, top, size.y, Rect2(0.0, 0.0, wide / 4.0, 0.25))
		# Costas da mureta, viradas para dentro do telhado.
		_wall("piso_cimento", turn * Basis(Vector3.UP, PI), wide - 0.5, -deep + 0.25, top - 0.02, size.y, Rect2(0.0, 0.3, wide / 4.0, 0.25))
		_slab(turn, wide, deep, size.y, 0.16, 0.10, 0.30)
		_slab(turn, wide, deep, GROUND - 0.02, 0.24, 0.20, 0.0)
		for i in range(1, stories * 2):
			_slab(turn, wide, deep, GROUND + i * story * 0.5 + 0.10, 0.20, 0.09, 0.0)
	_flat(Vector3(0, top, 0), Vector2(size.x, size.z))
	# Casa da escada no telhado.
	_box(Vector3(half.x * 0.35, top, -half.z * 0.3), Vector3(3.2, 2.7, 3.0))
	_box(Vector3(half.x * 0.35, top + 2.7, -half.z * 0.3), Vector3(3.6, 0.16, 3.4))
	_finish(id, tint)


## Fecha a malha, grava e monta a cena do modelo.
func _finish(id: String, tint: Color) -> void:
	var mesh := ArrayMesh.new()
	for skin: String in _tools:
		var tool: SurfaceTool = _tools[skin]
		tool.index()
		tool.generate_tangents()
		tool.set_material(Skins.make(skin, tint if skin != "piso_cimento" else Color.WHITE))
		tool.commit(mesh)
	ResourceSaver.save(mesh, OUT + id + ".res", ResourceSaver.FLAG_COMPRESS)
	var root := Node3D.new()
	root.name = id.to_pascal_case()
	var node := MeshInstance3D.new()
	node.name = "Malha"
	node.mesh = load(OUT + id + ".res")
	root.add_child(node)
	node.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	ResourceSaver.save(scene, OUT + id + ".tscn")
	root.free()
	print("MONTOU %s %.2v" % [id, mesh.get_aabb().size])


func _tool(skin: String) -> SurfaceTool:
	if not _tools.has(skin):
		_tools[skin] = SurfaceTool.new()
		_tools[skin].begin(Mesh.PRIMITIVE_TRIANGLES)
	return _tools[skin]


## Quatro cantos em ordem (baixo-esquerda, baixo-direita, cima-direita, cima-esquerda, visto de fora).
func _quad(skin: String, corners: Array[Vector3], normal: Vector3, uv: Rect2) -> void:
	var tool := _tool(skin)
	var uvs := [Vector2(uv.position.x, 1.0 - uv.position.y), Vector2(uv.end.x, 1.0 - uv.position.y), Vector2(uv.end.x, 1.0 - uv.end.y), Vector2(uv.position.x, 1.0 - uv.end.y)]
	for i: int in [0, 2, 1, 0, 3, 2]:
		tool.set_normal(normal)
		tool.set_uv(uvs[i])
		tool.add_vertex(corners[i])


func _wall(skin: String, turn: Basis, wide: float, deep: float, low: float, high: float, uv: Rect2) -> void:
	var w := wide * 0.5
	_quad(skin, [turn * Vector3(-w, low, deep), turn * Vector3(w, low, deep), turn * Vector3(w, high, deep), turn * Vector3(-w, high, deep)], turn * Vector3.BACK, uv)


## Laje saindo da parede: frente, cima e baixo (`inner` = quanto cobre para dentro, no alto da mureta).
func _slab(turn: Basis, wide: float, deep: float, top: float, tall: float, out: float, inner: float) -> void:
	var w := wide * 0.5 + out
	var d := deep + out
	var low := top - tall
	var u := wide / 4.0
	_quad("piso_cimento", [turn * Vector3(-w, low, d), turn * Vector3(w, low, d), turn * Vector3(w, top, d), turn * Vector3(-w, top, d)], turn * Vector3.BACK, Rect2(0, 0.1, u, tall / 4.0))
	_quad("piso_cimento", [turn * Vector3(-w, top, d), turn * Vector3(w, top, d), turn * Vector3(w, top, deep - inner), turn * Vector3(-w, top, deep - inner)], Vector3.UP, Rect2(0, 0.2, u, 0.05))
	_quad("piso_cimento", [turn * Vector3(-w, low, deep), turn * Vector3(w, low, deep), turn * Vector3(w, low, d), turn * Vector3(-w, low, d)], Vector3.DOWN, Rect2(0, 0.3, u, 0.05))


func _flat(center: Vector3, size: Vector2) -> void:
	var s := size * 0.5
	_quad("piso_cimento", [center + Vector3(-s.x, 0, s.y), center + Vector3(s.x, 0, s.y), center + Vector3(s.x, 0, -s.y), center + Vector3(-s.x, 0, -s.y)], Vector3.UP, Rect2(Vector2.ZERO, size / 4.0))


func _box(base: Vector3, size: Vector3) -> void:
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var w := (size.x if side % 2 == 0 else size.z) * 0.5
		var d := (size.z if side % 2 == 0 else size.x) * 0.5
		_quad("piso_cimento", [base + turn * Vector3(-w, 0, d), base + turn * Vector3(w, 0, d), base + turn * Vector3(w, size.y, d), base + turn * Vector3(-w, size.y, d)], turn * Vector3.BACK, Rect2(0, 0, w * 0.5, size.y / 4.0))
	_flat(base + Vector3.UP * size.y, Vector2(size.x, size.z))
