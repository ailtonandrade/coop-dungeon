extends Node3D
## O mar em volta do continente: a praia desce da borda do mapa até a água, e o mar vai até o
## horizonte. A água é contaminada: quem entra perde vida aos poucos, e uma parede invisível um
## pouco para dentro impede de seguir (nadar ainda não existe).

const TerrainShape := preload("res://world/terrain.gd")
const Dresser := preload("res://world/nature_dresser.gd")
const Hazard := preload("res://world/hazard.gd")
const SEA_SHADER := preload("res://world/materials/mar.gdshader")

const SEA_LEVEL := -5.6
## Quanto a praia avança além do mapa (m), onde ela termina debaixo d'água e o lado da célula.
const BEACH := 40.0
const BEACH_END := -9.0
const CELL := 4.0
## Distância da borda do mapa até a parede invisível (água pela cintura).
const WALL_AT := 25.0
const WALL_HEIGHT := 24.0
const SEA_SIZE := 1400.0

var _land := Rect2()
var _water := ShaderMaterial.new()


func build(land: Rect2) -> void:
	_land = land
	_shore()
	_sea()
	_walls()


## Altura do chão fora do mapa: continua a da borda e desce até o fundo.
func height(x: float, z: float) -> float:
	var near := Vector2(clampf(x, _land.position.x, _land.end.x), clampf(z, _land.position.y, _land.end.y))
	var away := near.distance_to(Vector2(x, z))
	var base := TerrainShape.height(near.x, near.y)
	var dune := (TerrainShape.height(x * 3.0 + 900.0, z * 3.0) + 1.2) * 0.35 * smoothstep(0.0, 8.0, away) * smoothstep(BEACH, 14.0, away)
	return lerpf(base, BEACH_END, smoothstep(0.0, BEACH, away)) + dune


func _shore() -> void:
	var out := _land.grow(BEACH)
	# Quatro faixas (a câmera só desenha as que vê); as de cima e de baixo levam os cantos.
	for strip: Rect2 in [
		Rect2(out.position, Vector2(out.size.x, BEACH)),
		Rect2(Vector2(out.position.x, _land.end.y), Vector2(out.size.x, BEACH)),
		Rect2(Vector2(out.position.x, _land.position.y), Vector2(BEACH, _land.size.y)),
		Rect2(Vector2(_land.end.x, _land.position.y), Vector2(BEACH, _land.size.y)),
	]:
		_strip(strip)


func _strip(area: Rect2) -> void:
	var across := roundi(area.size.x / CELL)
	var down := roundi(area.size.y / CELL)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := area.get_center()
	for j in down + 1:
		for i in across + 1:
			var x := area.position.x + i * CELL
			var z := area.position.y + j * CELL
			tool.set_normal(Vector3(height(x - 1.0, z) - height(x + 1.0, z), 2.0, height(x, z - 1.0) - height(x, z + 1.0)).normalized())
			tool.set_uv(Vector2(x, z) / CELL)
			tool.add_vertex(Vector3(x - center.x, height(x, z), z - center.y))
	for j in down:
		for i in across:
			var a := j * (across + 1) + i
			for index: int in [a, a + 1, a + across + 1, a + 1, a + across + 2, a + across + 1]:
				tool.add_index(index)
	var mesh := tool.commit()
	var node := MeshInstance3D.new()
	node.name = "Praia"
	node.mesh = mesh
	node.material_override = Dresser.ground_material()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = Vector3(center.x, 0.0, center.y)
	add_child(node)
	var body := StaticBody3D.new()
	body.collision_layer = GameConfig.LAYER_WORLD
	var collision := CollisionShape3D.new()
	collision.shape = mesh.create_trimesh_shape()
	body.add_child(collision)
	node.add_child(body)


func _sea() -> void:
	add_to_group("sky_dome")
	var material := _water
	material.shader = SEA_SHADER
	material.set_shader_parameter("ruido", load("res://assets/proprios/chao_ruido.png"))
	material.set_shader_parameter("limites", Vector4(_land.position.x, _land.position.y, _land.size.x, _land.size.y))
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * SEA_SIZE
	var sea := MeshInstance3D.new()
	sea.name = "Mar"
	sea.mesh = plane
	sea.material_override = material
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var center := _land.get_center()
	sea.position = Vector3(center.x, SEA_LEVEL, center.y)
	add_child(sea)
	Dresser.ground_material().set_shader_parameter("mar", SEA_LEVEL)


## Chamado pelo relógio (DayNight) junto com o céu: a água espelha a cor do horizonte.
func paint(_top: Color, horizon: Color, _sun: DirectionalLight3D, _night: float, _rain: float) -> void:
	_water.set_shader_parameter("ceu", horizon)


## Quatro caixas em volta: `gap` = distância da borda do mapa, `thick` = grossura.
func _ring(gap: float, thick: float, top: float, tall: float, parent: CollisionObject3D) -> void:
	var inner := _land.grow(gap)
	var center := inner.get_center()
	for side in 4:
		var along := inner.size.x if side % 2 == 0 else inner.size.y
		var reach := (inner.size.y if side % 2 == 0 else inner.size.x) * 0.5 + thick * 0.5
		var box := BoxShape3D.new()
		box.size = Vector3(along + thick * 2.0, tall, thick)
		var collision := CollisionShape3D.new()
		collision.shape = box
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		collision.transform = Transform3D(turn, Vector3(center.x, top - tall * 0.5, center.y) + turn * Vector3(0, 0, reach))
		parent.add_child(collision)


func _walls() -> void:
	var wall := StaticBody3D.new()
	wall.name = "FimDoMar"
	wall.collision_layer = GameConfig.LAYER_WORLD
	add_child(wall)
	_ring(WALL_AT, 2.0, SEA_LEVEL + WALL_HEIGHT * 0.7, WALL_HEIGHT, wall)
	var water := Hazard.new()
	water.name = "AguaContaminada"
	water.damage = GameConfig.SEA_DAMAGE
	water.interval = GameConfig.HAZARD_INTERVAL
	add_child(water)
	_ring(8.0, WALL_AT, SEA_LEVEL - 0.1, 6.0, water)
