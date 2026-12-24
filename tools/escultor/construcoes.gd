extends "res://tools/escultor/casas.gd"
## Construções em que se entra: as lojas dos NPCs, o Laboratório 4, o muro dele e a antena. Cada uma
## sai em world/prefabs/construcoes/<id>.tscn, com paredes de verdade (dentro e fora), móveis, luz e
## letreiro. Na câmera de cima, o teto some com alguém dentro e a parede da frente fica translúcida
## (FadeOccluder). Origem no chão, no meio; a frente é +Z.
## Uso: godot --headless --path . -s tools/escultor/construcoes.gd   (depois de pecas.gd)

const MESHES := "res://assets/proprios/construcoes/"
const SCENES := "res://world/prefabs/construcoes/"
const NEON := "res://world/prefabs/letreiro_neon.tscn"
const THICK := 0.24
const WORLD := 1
const ROOF := 24   # telhado + oclusor (GameConfig)

var _root: Node3D
var _id := ""
var _paths := {}
var _fader: Script
var _base := 0.0


func _initialize() -> void:
	_fader = load("res://world/fade_occluder.gd")
	for path in ((load("res://props/prop_builder.gd") as GDScript).prefab_files() as PackedStringArray):
		_paths[path.get_file().get_basename()] = path
	DirAccess.make_dir_recursive_absolute(MESHES)
	DirAccess.make_dir_recursive_absolute(SCENES)
	_tank_piece()
	_vault_shop()
	_garage_shop()
	_scrap_shop()
	_chip_shop()
	_laboratory()
	_lab_wall()
	_mast()
	quit()


func _tall(skin: String) -> float:
	return 8.0 if skin == "fachada_lab_piso" else super(skin)


# ------------------------------------------------------------------ paredes

## Caixa com uma pele por lado: `skins` = [frente +Z, direita +X, trás -Z, esquerda -X, cima e baixo].
## A textura segue a posição no mundo da peça: pedaços vizinhos emendam.
func _block(low: Vector3, size: Vector3, skins: Array) -> void:
	var a := low
	var b := low + size
	var v := a.y - _base
	var faces := [
		[Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3.BACK, a.x, size.x],
		[Vector3(b.x, a.y, b.z), Vector3(b.x, a.y, a.z), Vector3.RIGHT, -b.z, size.z],
		[Vector3(b.x, a.y, a.z), Vector3(a.x, a.y, a.z), Vector3.FORWARD, -b.x, size.x],
		[Vector3(a.x, a.y, a.z), Vector3(a.x, a.y, b.z), Vector3.LEFT, a.z, size.z],
	]
	var up := Vector3.UP * size.y
	for i in 4:
		var face: Array = faces[i]
		var skin: String = skins[i]
		if skin.is_empty():
			continue
		_quad(skin, [face[0], face[1], (face[1] as Vector3) + up, (face[0] as Vector3) + up], face[2],
				Rect2(float(face[3]) / _wide(skin), v / _tall(skin), float(face[4]) / _wide(skin), size.y / _tall(skin)))
	var lid: String = skins[4]
	if lid.is_empty():
		return
	var uv := Rect2(a.x / _wide(lid), a.z / _tall(lid), size.x / _wide(lid), size.z / _tall(lid))
	_quad(lid, [Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z)], Vector3.UP, uv)
	_quad(lid, [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z)], Vector3.DOWN, uv)


## Parede reta com vãos. `axis` "x" ou "z"; `at` = posição no outro eixo; `plus`/`minus` = pele do lado
## positivo e do negativo. Vão: [centro, largura, de baixo, até em cima].
func _run(axis: String, from: float, to: float, at: float, tall: float, plus: String, minus: String, holes := [], thick := THICK) -> void:
	var edge := "piso_cimento"
	var put := func(a: float, b: float, low: float, high: float) -> void:
		if b - a < 0.01 or high - low < 0.01:
			return
		if axis == "x":
			_block(Vector3(a, low, at - thick * 0.5), Vector3(b - a, high - low, thick), [plus, edge, minus, edge, edge])
		else:
			_block(Vector3(at - thick * 0.5, low, a), Vector3(thick, high - low, b - a), [edge, plus, edge, minus, edge])
	var start := from
	for hole: Array in holes:
		var left: float = hole[0] - hole[1] * 0.5
		var right: float = hole[0] + hole[1] * 0.5
		put.call(start, left, 0.0, tall)
		put.call(left, right, 0.0, hole[2])
		put.call(left, right, hole[3], tall)
		start = right
	put.call(start, to, 0.0, tall)


func _floor(low: Vector2, size: Vector2, skin: String) -> void:
	var y := 0.02
	_quad(skin, [Vector3(low.x, y, low.y + size.y), Vector3(low.x + size.x, y, low.y + size.y), Vector3(low.x + size.x, y, low.y), Vector3(low.x, y, low.y)],
			Vector3.UP, Rect2(low.x / _wide(skin), low.y / _tall(skin), size.x / _wide(skin), size.y / _tall(skin)))


## Cano ou chaminé: cilindro entre dois pontos.
func _pipe(from: Vector3, to: Vector3, ray: float, skin := "fachada_zinco", sides := 10) -> void:
	var along := (to - from).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	var other := side.cross(along)
	var long := from.distance_to(to)
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var p := side * cos(a) + other * sin(a)
		var q := side * cos(b) + other * sin(b)
		_quad(skin, [from + p * ray, from + q * ray, to + q * ray, to + p * ray], (p + q).normalized(), Rect2(float(i) / sides * ray, 0.1, ray / sides, long / _tall(skin)))


# ------------------------------------------------------------------ cena

func _begin(id: String) -> void:
	_id = id
	_tools = {}
	_base = 0.0
	_root = Node3D.new()
	_root.name = id.to_pascal_case()


func _add(node: Node, parent: Node = null) -> Node:
	(parent if parent else _root).add_child(node)
	node.owner = _root
	return node


## Fecha a malha das paredes feitas até aqui num corpo com colisão. `fade` = [some com alguém dentro,
## some quando tapa] ou vazio (parede que nunca some).
func _part(title: String, fade := [], zone := AABB(), layer := WORLD, solid := true, tint := Color.WHITE) -> Node3D:
	var mesh := ArrayMesh.new()
	for skin: String in _tools:
		var tool: SurfaceTool = _tools[skin]
		tool.index()
		tool.generate_tangents()
		tool.set_material(Skins.make(skin, tint if skin != "piso_cimento" else Color.WHITE))
		tool.commit(mesh)
	_tools = {}
	var path := "%s%s_%s.res" % [MESHES, _id, title.to_snake_case()]
	ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
	mesh = load(path)
	mesh.take_over_path(path)
	var home: Node3D = _root
	if not fade.is_empty():
		home = Node3D.new()
		home.set_script(_fader)
		home.name = title
		home.set("zone", zone)
		home.set("inside_fade", fade[0])
		home.set("see_through", fade[1])
		_add(home)
	var body := StaticBody3D.new()
	body.name = title + "Corpo"
	body.collision_layer = layer
	_add(body, home)
	var model := MeshInstance3D.new()
	model.name = "Malha"
	model.mesh = mesh
	_add(model, body)
	if solid:
		var shape := CollisionShape3D.new()
		shape.name = "Collision"
		shape.shape = mesh.create_trimesh_shape()
		_add(shape, body)
	return home


func _piece(id: String, at: Vector3, turn := 0.0, title := "") -> Node3D:
	if not _paths.has(id):
		push_error("Sem a peça " + id)
		return null
	var node := (load(_paths[id]) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	node.name = title if title else id.to_pascal_case()
	node.transform = Transform3D(Basis(Vector3.UP, turn), at)
	var home := _root.get_node_or_null("Moveis")
	if home == null:
		home = _add(Node3D.new())
		home.name = "Moveis"
	home.add_child(node, true)
	node.owner = _root
	return node


func _light(at: Vector3, color: Color, energy: float, reach: float, mode := "") -> OmniLight3D:
	var light := OmniLight3D.new()
	if mode:
		light.set_script(load("res://world/flicker_light.gd"))
		light.set("mode", mode)
	light.name = "Luz"
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	_root.add_child(light, true)
	light.owner = _root
	return light


func _neon(text: String, at: Vector3, color: Color, icon := "nenhum", height := 0.5, options := {}) -> void:
	var sign := (load(NEON) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	sign.name = "Letreiro"
	sign.position = at
	sign.set("text", text)
	sign.set("color", color)
	sign.set("icon", icon)
	sign.set("letter_height", height)
	for key: String in options:
		if key == "turn":
			sign.rotation.y = options[key]
		else:
			sign.set(key, options[key])
	_root.add_child(sign, true)
	sign.owner = _root


func _save() -> void:
	var scene := PackedScene.new()
	var err := scene.pack(_root)
	if err == OK:
		err = ResourceSaver.save(scene, SCENES + _id + ".tscn")
	print("CONSTRUIU %s %s" % [_id, error_string(err)])
	_root.free()


# ------------------------------------------------------------------ tanque com líquido

func _tank_piece() -> void:
	_begin("tanque_cheio")
	_piece("tanque_lab", Vector3.ZERO)
	var body := MeshInstance3D.new()
	body.name = "Vulto"
	body.mesh = ((load(OUT + "corpo_tanque.tscn") as PackedScene).instantiate().find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	_add(body)
	var fluid := MeshInstance3D.new()
	fluid.name = "Liquido"
	var shape := CylinderMesh.new()
	shape.top_radius = 0.60
	shape.bottom_radius = 0.60
	shape.height = 1.98
	shape.radial_segments = 20
	shape.rings = 1
	shape.cap_bottom = false
	fluid.mesh = shape
	fluid.position.y = 1.65
	var skin := ShaderMaterial.new()
	skin.shader = load("res://world/materials/liquido.gdshader")
	fluid.material_override = skin
	fluid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(fluid)
	_save()
	_paths["tanque_cheio"] = SCENES + "tanque_cheio.tscn"


# ------------------------------------------------------------------ lojas

## Casca de loja: chão, fundo e lados com pele de fora e de dentro. A parede da direita e a da frente
## (as que tapam na câmera de cima) ficam num grupo translúcido.
func _shell(size: Vector3, outer: String, inner: String, front: String, front_holes: Array, back_holes := [], right_holes := [], left_holes := [], tint := Color.WHITE) -> AABB:
	var half := size * 0.5
	var t := THICK * 0.5
	_floor(Vector2(-half.x, -half.z), Vector2(size.x, size.z), "piso_cimento")
	_part("Piso", [], AABB(), WORLD, false)
	_run("x", -half.x, half.x, -half.z + t, size.y, inner, outer, back_holes)
	_run("z", -half.z + THICK, half.z, -half.x + t, size.y, inner, outer, left_holes)
	_part("Fundo", [], AABB(), WORLD, true, tint)
	var zone := AABB(Vector3(-half.x + 0.2, -0.5, -half.z + 0.2), Vector3(size.x - 0.4, size.y + 0.3, size.z - 0.4))
	_run("x", -half.x + THICK, half.x, half.z - t, size.y, front, inner, front_holes)
	_run("z", -half.z + THICK, half.z - THICK, half.x - t, size.y, outer, inner, right_holes)
	_part("Frente", [0.72, 0.72], zone, WORLD, true, tint)
	return zone


func _cement_box(low: Vector3, size: Vector3) -> void:
	_block(low, size, ["piso_cimento", "piso_cimento", "piso_cimento", "piso_cimento", "piso_cimento"])


## Cofre do Gouveia: agência de banco de esquina, dois andares mortos em cima, porta de cofre no fundo.
func _vault_shop() -> void:
	_begin("loja_cofre")
	var size := Vector3(10, 3.6, 8)
	var zone := _shell(size, "piso_cimento", "fachada_interna", "piso_cimento", [[-3.1, 2.0, 0.9, 2.6], [0.0, 2.0, 0.0, 2.5], [3.1, 2.0, 0.9, 2.6]], [], [[0.0, 2.0, 1.2, 2.5]])
	# Colunas e degrau da fachada.
	for x: float in [-4.75, -1.55, 1.55, 4.75]:
		_cement_box(Vector3(x - 0.22, 0, 3.98), Vector3(0.44, 3.6, 0.24))
	for x: float in [-3.1, 3.1]:
		for i in 5:
			_block(Vector3(x - 0.9 + i * 0.43, 0.9, 3.86), Vector3(0.05, 1.7, 0.05), ["fachada_chapa", "fachada_chapa", "fachada_chapa", "fachada_chapa", "fachada_chapa"])
	_part("Fachada", [0.72, 0.72], zone)
	_base = 3.6
	_block(Vector3(-5, 3.6, -4), Vector3(10, 6.0, 8), ["fachada_andar", "fachada_andar", "fachada_andar", "fachada_andar", "piso_cimento"])
	_base = 0.0
	_cement_box(Vector3(-5.2, 3.5, -4.2), Vector3(10.4, 0.28, 8.65))
	_cement_box(Vector3(-5.15, 9.6, -4.15), Vector3(10.3, 0.5, 8.3))
	_part("Teto", [1.0, 0.78], zone, ROOF)
	_piece("porta_cofre", Vector3(1.9, 0, -3.72))
	_piece("balcao", Vector3(0, 0, -0.65))
	_piece("prateleira", Vector3(-3.6, 0, -3.4))
	_piece("caixotes", Vector3(4.1, 0, -0.6), 0.5)
	_piece("couch", Vector3(-4.1, 0, 2.0), PI * 0.5)
	_light(Vector3(0, 3.0, -1.0), Color(0.75, 0.90, 1.0), 1.5, 8.0)
	_light(Vector3(2.0, 2.2, -2.6), Color(1.0, 0.78, 0.42), 1.0, 4.0)
	_neon("COFRE", Vector3(0, 4.2, 4.5), Color(0.2, 0.95, 1.0), "cofre", 0.55)
	_save()


## Oficina do Brando: galpão com portão largo dos dois lados, carro na vala, bancada.
func _garage_shop() -> void:
	_begin("loja_oficina")
	var size := Vector3(10, 4.0, 8)
	var zone := _shell(size, "fachada_zinco", "fachada_interna", "fachada_chapa", [[-2.2, 3.8, 0.0, 3.0], [2.6, 1.4, 1.0, 2.2]], [[-1.6, 2.4, 0.0, 2.6]])
	for i in 4:
		var z := -4.3 + i * 2.15
		_slope(Vector3(-5.4, 4.0, z), Vector3(5.4, 5.1, z + 2.15), 0.06, "fachada_zinco")
	_block(Vector3(4.76, 4.0, -4.0), Vector3(THICK, 1.0, 8), ["piso_cimento", "fachada_zinco", "piso_cimento", "fachada_interna", ""])
	_pipe(Vector3(3.6, 4.6, -2.6), Vector3(3.6, 6.6, -2.6), 0.16)
	for x: float in [-3.0, 0.0, 3.0]:
		_cement_box(Vector3(x - 0.09, 3.86, -3.8), Vector3(0.18, 0.2, 7.6))
	_part("Teto", [1.0, 0.78], zone, ROOF)
	# Portão de enrolar preso no alto.
	_block(Vector3(-4.2, 2.75, 4.02), Vector3(4.0, 0.55, 0.35), ["fachada_zinco", "fachada_zinco", "fachada_zinco", "fachada_zinco", "fachada_zinco"])
	_part("Portao", [0.72, 0.72], zone, WORLD, false)
	_piece("bancada_oficina", Vector3(2.9, 0, -3.3))
	_piece("balcao", Vector3(0.9, 0, -0.62))
	_piece("carro_quebrado", Vector3(-3.4, 0, 0.6), 0.0)
	_piece("wheels_stack", Vector3(4.2, 0, 2.6))
	_piece("barrel", Vector3(4.3, 0, 1.4))
	_piece("prateleira", Vector3(4.45, 0, -1.2), -PI * 0.5)
	_light(Vector3(1.5, 3.4, -1.4), Color(1.0, 0.76, 0.45), 1.9, 8.0)
	_light(Vector3(-2.6, 3.2, 2.0), Color(1.0, 0.62, 0.32), 1.0, 6.0, "defeito")
	_neon("OFICINA", Vector3(-2.2, 3.62, 4.42), Color(1.0, 0.3, 0.2), "chave", 0.55)
	_save()


## Escritório do ferro-velho (sucateira): tijolo furado, puxado de zinco na frente, casa dela em cima.
func _scrap_shop() -> void:
	_begin("loja_sucata")
	var size := Vector3(9, 3.2, 8)
	var zone := _shell(size, "fachada_laranja_cega", "fachada_interna", "fachada_laranja_cega", [[-2.6, 2.2, 1.0, 2.4], [0.9, 2.2, 0.0, 2.5]], [], [[0.6, 1.8, 1.1, 2.3]])
	_cement_box(Vector3(-4.75, 3.2, -4.25), Vector3(9.5, 0.2, 8.6))
	_base = 3.4
	_block(Vector3(-4.4, 3.4, -3.4), Vector3(6.2, 3.0, 5.4), ["fachada_laranja", "fachada_laranja", "fachada_laranja_cega", "fachada_laranja", "piso_cimento"])
	_base = 0.0
	_cement_box(Vector3(-4.6, 6.3, -3.6), Vector3(6.6, 0.18, 5.8))
	for corner: Vector2 in [Vector2(-4.4, -3.4), Vector2(1.56, -3.4), Vector2(-4.4, 1.76), Vector2(1.56, 1.76)]:
		_cement_box(Vector3(corner.x, 6.4, corner.y), Vector3(0.24, 1.1, 0.24))
	_tank(Vector3(-2.8, 6.48, -1.8))
	_part("Teto", [1.0, 0.78], zone, ROOF)
	# Puxado de zinco com esteios.
	_slope(Vector3(-4.6, 2.55, 3.9), Vector3(4.6, 2.95, 6.1), 0.05, "fachada_zinco")
	for x: float in [-4.4, 0.0, 4.4]:
		_cement_box(Vector3(x - 0.06, 0, 5.8), Vector3(0.12, 2.7, 0.12))
	_part("Puxado", [0.72, 0.72], zone, ROOF)
	_piece("prateleira", Vector3(-3.2, 0, -3.5))
	_piece("prateleira", Vector3(-1.0, 0, -3.5))
	_piece("prateleira", Vector3(3.95, 0, -2.0), -PI * 0.5)
	_piece("balcao", Vector3(0.2, 0, -1.15))
	_piece("wheels_stack", Vector3(3.6, 0, 1.0))
	_piece("pipes", Vector3(-3.7, 0, 4.9), 0.1)
	_piece("barrel", Vector3(3.6, 0, 4.7))
	_piece("caixotes", Vector3(-3.6, 0, 1.6), -0.4)
	_light(Vector3(0, 2.8, -0.8), Color(1.0, 0.78, 0.48), 1.8, 8.0)
	_light(Vector3(0.6, 2.4, 4.9), Color(1.0, 0.66, 0.36), 0.8, 5.0)
	_neon("SUCATA", Vector3(0.9, 3.8, 4.1), Color(0.35, 1.0, 0.5), "carrinho", 0.55)
	_save()


## Toca do hacker: loja de conveniência do posto, blindada com chapa, antenas e fios no teto.
func _chip_shop() -> void:
	_begin("loja_chips")
	var size := Vector3(9, 3.3, 8)
	var zone := _shell(size, "piso_cimento", "fachada_interna", "fachada_chapa", [[-2.7, 2.6, 1.3, 2.0], [1.6, 1.8, 0.0, 2.4]], [], [])
	_cement_box(Vector3(-4.8, 3.3, -4.3), Vector3(9.6, 0.5, 8.9))
	# Antenas, prato e fios.
	for spot: Array in [[-3.4, -2.2, 4.2], [-2.6, -1.4, 2.6], [3.2, -2.6, 5.4]]:
		_pipe(Vector3(spot[0], 3.8, spot[1]), Vector3(spot[0], 3.8 + float(spot[2]), spot[1]), 0.035, "fachada_zinco", 5)
		for k in 4:
			var y: float = 3.8 + float(spot[2]) * (0.55 + 0.13 * k)
			_pipe(Vector3(float(spot[0]) - 0.55 + k * 0.1, y, spot[1]), Vector3(float(spot[0]) + 0.55 - k * 0.1, y, spot[1]), 0.015, "fachada_zinco", 4)
	_dish(Vector3(0.6, 4.5, -1.6), 0.95, 0.5)
	_dish(Vector3(-1.4, 4.2, 1.6), 0.6, -0.4)
	_block(Vector3(1.6, 3.8, 0.6), Vector3(1.5, 0.9, 1.1), ["fachada_zinco", "fachada_zinco", "fachada_zinco", "fachada_zinco", "fachada_zinco"])
	_part("Teto", [1.0, 0.78], zone, ROOF)
	_piece("mesa_chips", Vector3(-0.2, 0, -3.35))
	_piece("mesa_chips", Vector3(-3.8, 0, -0.4), PI * 0.5, "Mesa2")
	_piece("rack_servidor", Vector3(3.0, 0, -3.4))
	_piece("rack_servidor", Vector3(3.9, 0, -3.4), 0.0, "Rack2")
	_piece("balcao", Vector3(0.9, 0, -1.15))
	_piece("couch", Vector3(-3.2, 0, 2.9), PI)
	_light(Vector3(-0.4, 2.3, -1.6), Color(0.35, 1.0, 0.62), 1.6, 6.0)
	_light(Vector3(3.0, 2.4, -1.6), Color(0.8, 0.35, 1.0), 1.3, 5.0, "defeito")
	_neon("CHIPS · MODS", Vector3(0.4, 3.45, 4.72), Color(0.85, 0.35, 1.0), "chip", 0.46, {"flicker": true})
	_save()


func _dish(at: Vector3, ray: float, turn: float) -> void:
	var aim := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -0.7)
	var sides := 12
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var p := aim * Vector3(cos(a) * ray, sin(a) * ray, ray * 0.32) + at
		var q := aim * Vector3(cos(b) * ray, sin(b) * ray, ray * 0.32) + at
		_quad("fachada_zinco", [at, p, q, at], aim * Vector3.BACK, Rect2(0.3, 0.3, 0.05, 0.05))
		_quad("fachada_zinco", [at, q, p, at], aim * Vector3.FORWARD, Rect2(0.3, 0.3, 0.05, 0.05))
	_pipe(at - Vector3(0, at.y - 3.8, 0), at, 0.05, "fachada_zinco", 6)


# ------------------------------------------------------------------ Laboratório 4

const LAB := Vector3(34, 4.0, 26)
const PANEL := "fachada_lab_parede"

## Recepção → corredor → salão dos tanques → sala do servidor; escritório a oeste, triagem a leste.
## Os vãos do portão (0, 13) e da grade do servidor (7, -5) são fechados pelos LoreGate do bloco.
func _laboratory() -> void:
	_begin("laboratorio_4")
	var tall := LAB.y
	var zone := AABB(Vector3(-16.8, -0.5, -12.8), Vector3(33.6, 4.4, 25.6))
	_floor(Vector2(-17, -13), Vector2(34, 26), "fachada_lab_piso")
	_part("Piso", [], AABB(), WORLD, false)
	_run("x", -17, 17, -12.85, tall, PANEL, "piso_cimento", [], 0.3)
	_run("z", -12.7, 13, -16.85, tall, PANEL, "piso_cimento", [], 0.3)
	_part("Fundo")
	_run("x", -16.7, 16.7, 12.85, tall, "fachada_chapa", PANEL, [[-11.5, 4.0, 2.3, 3.0], [0.0, 2.6, 0.0, 2.7], [11.5, 4.0, 2.3, 3.0]], 0.3)
	_part("Frente", [0.8, 0.8], zone)
	_run("z", -12.7, 13, 16.85, tall, "piso_cimento", PANEL, [], 0.3)
	_part("Direita", [0.8, 0.8], zone)
	_run("x", -16.7, 16.7, 6.0, tall, PANEL, PANEL, [[-11.5, 1.8, 0.0, 2.4], [0.0, 2.6, 0.0, 2.7], [11.5, 1.8, 0.0, 2.4]])
	_part("CorredorSul", [0.8, 0.8], zone)
	_run("x", -16.7, 16.7, 2.5, tall, PANEL, PANEL, [[-12.8, 4.4, 1.0, 2.7], [-5.0, 3.2, 0.0, 3.0], [2.6, 4.4, 1.0, 2.7]])
	_part("CorredorNorte", [0.8, 0.8], zone)
	_run("z", 6.1, 12.7, -6.0, tall, PANEL, PANEL)
	_part("Escritorio", [0.8, 0.8], zone)
	_run("z", 6.1, 12.7, 6.0, tall, PANEL, PANEL)
	_part("Triagem", [0.8, 0.8], zone)
	_run("z", -12.7, 2.4, 7.0, tall, "fachada_chapa", PANEL, [[-9.8, 3.0, 1.0, 2.5], [-5.0, 2.0, 0.0, 2.5]])
	_part("Servidor", [0.8, 0.8], zone)
	# Teto, dutos do salão e a casa de máquinas em cima.
	_block(Vector3(-17.3, tall, -13.3), Vector3(34.6, 0.35, 26.6), ["piso_cimento", "piso_cimento", "piso_cimento", "piso_cimento", "piso_cimento"])
	for z: float in [-10.2, -4.2]:
		_pipe(Vector3(-16.6, 3.62, z), Vector3(6.8, 3.62, z), 0.24)
	_pipe(Vector3(-16.6, 3.55, 4.9), Vector3(16.6, 3.55, 4.9), 0.18)
	for edge: Array in [[Vector3(-17.3, tall + 0.35, 13.0), Vector3(34.6, 0.9, 0.3)], [Vector3(-17.3, tall + 0.35, -13.3), Vector3(34.6, 0.9, 0.3)], [Vector3(-17.3, tall + 0.35, -13.0), Vector3(0.3, 0.9, 26.0)], [Vector3(17.0, tall + 0.35, -13.0), Vector3(0.3, 0.9, 26.0)]]:
		_cement_box(edge[0], edge[1])
	_base = tall + 0.35
	_block(Vector3(-14, tall + 0.35, -11), Vector3(20, 4.0, 11), ["fachada_chapa", "fachada_chapa", "fachada_chapa", "fachada_chapa", "piso_cimento"])
	_block(Vector3(9, tall + 0.35, -10), Vector3(5, 2.4, 6), ["fachada_zinco", "fachada_zinco", "fachada_zinco", "fachada_zinco", "piso_cimento"])
	_base = 0.0
	for spot: Array in [[-10.0, -7.5, 1.1, 17.0], [-5.6, -7.5, 1.1, 14.5]]:
		_pipe(Vector3(spot[0], 8.3, spot[1]), Vector3(spot[0], spot[3], spot[1]), spot[2], "piso_cimento", 14)
		_pipe(Vector3(spot[0], float(spot[3]) - 1.2, spot[1]), Vector3(spot[0], float(spot[3]) - 0.4, spot[1]), float(spot[2]) + 0.08, "fachada_chapa", 14)
	for x: float in [1.0, 4.4]:
		_pipe(Vector3(x, 5.2, 0.0), Vector3(x, 5.2, 9.0), 0.4)
		_pipe(Vector3(x, 5.2, 9.0), Vector3(x, 4.3, 9.0), 0.4)
	_part("Teto", [1.0, 0.8], zone, ROOF)
	# Marquise e colunas da entrada.
	_cement_box(Vector3(-3.4, 3.1, 13.0), Vector3(6.8, 0.35, 2.6))
	for x: float in [-3.1, 2.7]:
		_cement_box(Vector3(x, 0, 15.0), Vector3(0.4, 3.1, 0.4))
	_part("Marquise", [0.8, 0.8], zone, ROOF)
	_lab_things()
	_save()


func _lab_things() -> void:
	# Recepção.
	_piece("bancada_lab", Vector3(-3.4, 0, 8.6), PI * 0.5)
	_piece("couch", Vector3(5.0, 0, 10.6), -PI * 0.5)
	_piece("maquina_racao", Vector3(5.1, 0, 7.8), -PI * 0.5)
	_piece("trafficbarrier_1", Vector3(-2.4, 0, 11.2), 0.5)
	_neon("SINAPSE", Vector3(0, 3.35, 6.22), Color(0.25, 0.85, 1.0), "chip", 0.4, {"flicker": true})
	_light(Vector3(0, 3.4, 9.6), Color(0.75, 0.90, 1.0), 1.4, 8.0, "defeito")
	# Escritório do Rafael.
	for i in 2:
		_piece("bancada_lab", Vector3(-9.0 - i * 3.0, 0, 11.9), PI, "Mesa%d" % i)
	_piece("prateleira", Vector3(-16.2, 0, 9.4), PI * 0.5)
	_piece("rack_servidor", Vector3(-7.0, 0, 7.0), 0.0, "RackVelho")
	_light(Vector3(-12, 3.2, 9.0), Color(0.70, 0.95, 0.85), 1.2, 7.0)
	# Triagem: tanque quebrado, bancadas, água da marca.
	_piece("tanque_lab", Vector3(14.6, 0, 8.4))
	_piece("bancada_lab", Vector3(8.6, 0, 11.9), PI, "Triagem1")
	_piece("bancada_lab", Vector3(11.6, 0, 11.9), PI, "Triagem2")
	_piece("maquina_racao", Vector3(16.0, 0, 11.4), -PI * 0.5, "Racao2")
	_piece("barrel", Vector3(7.2, 0, 7.0))
	_piece("barrel", Vector3(7.9, 0, 6.9), 1.0, "Barrel2")
	_light(Vector3(12, 3.2, 9.0), Color(1.0, 0.88, 0.70), 1.0, 7.0, "defeito")
	# Corredor.
	_light(Vector3(-10, 3.2, 4.2), Color(0.75, 0.90, 1.0), 0.9, 6.5)
	_light(Vector3(9, 3.2, 4.2), Color(1.0, 0.18, 0.12), 1.6, 8.0, "alarme")
	_piece("trafficbarrier_1", Vector3(3.4, 0, 3.4), 0.2, "Barreira2")
	_piece("caixotes", Vector3(15.4, 0, 3.8), 0.4)
	# Salão dos tanques: duas fileiras; dois vazios, estourados.
	for row in 2:
		for i in 5:
			var empty := (row == 0 and i == 3) or (row == 1 and i == 0)
			_piece("tanque_lab" if empty else "tanque_cheio", Vector3(-14.5 + i * 4.0, 0, -10.6 + row * 6.2), 0.3 * i, "Tanque%d" % (row * 5 + i))
	for spot: Vector3 in [Vector3(-12.5, 2.2, -7.5), Vector3(-6.0, 2.2, -7.5), Vector3(0.5, 2.2, -7.5)]:
		_light(spot, Color(0.30, 1.0, 0.55), 1.9, 8.5)
	_piece("bancada_lab", Vector3(5.9, 0, -0.6), -PI * 0.5, "Painel1")
	_piece("bancada_lab", Vector3(-15.9, 0, -0.6), PI * 0.5, "Painel2")
	# Servidor.
	for i in 6:
		_piece("rack_servidor", Vector3(8.4 + i * 1.5, 0, -12.1), 0.0, "Rack%d" % i)
	for i in 4:
		_piece("rack_servidor", Vector3(16.1, 0, -9.6 + i * 1.7), -PI * 0.5, "RackLado%d" % i)
	_light(Vector3(12, 2.8, -8.5), Color(0.30, 0.55, 1.0), 1.8, 8.0)
	_light(Vector3(9.4, 2.8, -1.5), Color(1.0, 0.18, 0.12), 1.2, 6.0, "alarme")
	# Fora.
	_neon("SINAPSE · LAB 4", Vector3(0, 5.6, 13.45), Color(0.25, 0.85, 1.0), "chip", 1.0, {"flicker": true, "light_range": 14.0, "light_energy": 2.2})


## Muro de 52 x 52 m com portão arrombado ao sul, guarita e holofotes; a origem é o meio do pátio.
func _lab_wall() -> void:
	_begin("muro_lab4")
	var s := 26.0
	_run("x", -s, s, -s, 3.4, "piso_cimento", "piso_cimento", [], 0.35)
	_run("x", -s, s, s, 3.4, "fachada_chapa", "piso_cimento", [[0.0, 7.4, 0.0, 3.4]], 0.35)
	_run("z", -s, s, -s, 3.4, "piso_cimento", "piso_cimento", [], 0.35)
	_run("z", -s, s, s, 3.4, "piso_cimento", "piso_cimento", [], 0.35)
	for x: float in [-4.4, 3.7]:
		_block(Vector3(x, 0, s - 0.5), Vector3(0.7, 4.6, 1.0), ["fachada_chapa", "fachada_chapa", "fachada_chapa", "fachada_chapa", "piso_cimento"])
	# Guarita: quatro paredes com janela corrida.
	var g := Vector3(7.2, 0, s - 4.6)
	for part: Array in [[Vector3(0, 0, 0), Vector3(3, 1.1, 0.14)], [Vector3(0, 0, 2.4), Vector3(3, 1.1, 0.14)], [Vector3(2.86, 0, 0), Vector3(0.14, 2.7, 2.54)], [Vector3(0, 0, 0), Vector3(0.14, 2.7, 0.14)], [Vector3(0, 0, 2.4), Vector3(0.14, 2.7, 0.14)], [Vector3(-0.3, 2.7, -0.3), Vector3(3.6, 0.16, 3.14)]]:
		_cement_box(g + (part[0] as Vector3), part[1])
	_part("Muro")
	_piece("sacos_areia", Vector3(-6.2, 0, s + 1.6), 0.2)
	_piece("sacos_areia", Vector3(6.4, 0, s + 1.4), -0.25, "Sacos2")
	_piece("vehicle_truck", Vector3(-15.0, 0, 14.0), 0.5)
	_piece("vehicle_truck", Vector3(-20.0, 0, 4.0), 0.05, "Caminhao2")
	_piece("container_green", Vector3(20.6, 0, 8.0), 0.0)
	_piece("container_red", Vector3(20.8, 0, -4.0), 0.1)
	_piece("onibus", Vector3(17.0, 0, 18.6), PI * 0.5 + 0.1)
	_piece("tambor_de_fogo", Vector3(-8.4, 0, 19.5))
	_piece("tambor_de_fogo", Vector3(10.6, 0, 14.6), 0.0, "Tambor2")
	_piece("barrel", Vector3(-9.4, 0, 12.6))
	_piece("entulho", Vector3(-22.0, 0, 20.4), 0.6)
	for x: float in [-4.05, 4.05]:
		_light(Vector3(x, 4.8, s + 0.8), Color(1.0, 0.30, 0.16), 1.6, 9.0, "alarme")
	_save()


## Antena de treliça com luz vermelha no topo: dá para ver de longe e achar o caminho.
func _mast() -> void:
	_begin("antena_lab4")
	var high := 30.0
	var steps := 10
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_pipe(Vector3(corner.x * 1.4, 0, corner.y * 1.4), Vector3(corner.x * 0.25, high, corner.y * 0.25), 0.07, "fachada_zinco", 5)
		var next := Vector2(-corner.y, corner.x)
		for k in steps:
			var a := lerpf(1.4, 0.25, float(k) / steps)
			var b := lerpf(1.4, 0.25, float(k + 1) / steps)
			_pipe(Vector3(corner.x * a, high * k / steps, corner.y * a), Vector3(next.x * b, high * (k + 1) / steps, next.y * b), 0.035, "fachada_zinco", 4)
	_part("Torre", [], AABB(), WORLD, false)
	var body: StaticBody3D = _root.get_node("TorreCorpo")
	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 12, 2.6)
	shape.shape = box
	shape.position.y = 6.0
	_add(shape, body)
	for y: float in [high + 0.3, high * 0.55]:
		var lamp := MeshInstance3D.new()
		lamp.name = "Farol"
		var ball := SphereMesh.new()
		ball.radius = 0.55 if y > high else 0.3
		ball.height = ball.radius * 2.0
		ball.radial_segments = 10
		ball.rings = 5
		lamp.mesh = ball
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(1.0, 0.16, 0.10)
		glow.disable_fog = true
		lamp.material_override = glow
		lamp.position.y = y
		_root.add_child(lamp, true)
		lamp.owner = _root
	_save()
