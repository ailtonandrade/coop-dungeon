extends SceneTree
## Enche o mapa: estradas ligando tudo, ferro-velho no fim da rua sem saída da vila, rodovia
## interditada (de onde a rua vem), posto abandonado, bairro em ruínas no caminho até o
## laboratório da Helena, lixão ao norte e carcaças pela estrada.
##
## Tudo vai para o grupo "Navigation/Cenario" de cada bloco (peças normais do mapa: dá para
## mover/apagar no /editar). Rodar de novo refaz o grupo do zero com o mesmo resultado
## (sorteio com semente fixa). Árvores e pedras que ficariam embaixo das peças são tiradas.
## godot --headless --path . -s tools/encher_mapa.gd

const CHUNK_SIZE := 64.0
const GROUP := "Cenario"
const SEED := 20261222

## Modelos dos pacotes que viram peça (id -> [arquivo, pacote]).
const MODELS := {
	"building_small_1": ["res://assets/props/packs/DownTown/Building_Small_1.gltf", "DownTown"],
	"building_medium_2_001": ["res://assets/props/packs/DownTown/Building_Medium_2_001.gltf", "DownTown"],
	"building_large_2": ["res://assets/props/packs/DownTown/Building_Large_2.gltf", "DownTown"],
	"container_green": ["res://assets/props/packs/Zombie/Environment/glTF/Container_Green.gltf", "Zombie"],
	"trashbag_2": ["res://assets/props/packs/Zombie/Environment/glTF/TrashBag_2.gltf", "Zombie"],
	"trashbag_1": ["res://assets/props/packs/Zombie/Environment/glTF/TrashBag_1.gltf", "Zombie"],
	"wheel": ["res://assets/props/packs/Zombie/Environment/glTF/Wheel.gltf", "Zombie"],
	"vehicle_pickup": ["res://assets/props/packs/Zombie/Vehicles/glTF/Vehicle_Pickup.gltf", "Zombie"],
	"vehicle_truck_armored": ["res://assets/props/packs/Zombie/Vehicles/glTF/Vehicle_Truck_Armored.gltf", "Zombie"],
	"vehicle_pickup_armored": ["res://assets/props/packs/Zombie/Vehicles/glTF/Vehicle_Pickup_Armored.gltf", "Zombie"],
}
const WRECKS := ["carro_quebrado", "vehicle_sports", "vehicle_truck", "vehicle_pickup"]
const ROADS := ["street_straight"]
const JUNK := ["barrel", "pallet_broken", "pipes", "wheels_stack", "cinderblock", "caixotes", "trashbag_1", "couch", "wheel"]
## Peças antigas que fechavam a rua na frente do ferro-velho (o portão agora fica no fim dela).
const REMOVE_IN_VILLAGE := ["god_1793974855_3651", "god_1793974849_9477", "god_1793974849_1340"]

var _tools: Script
var _builder: Script
var _rng := RandomNumberGenerator.new()
var _scenes := {}      # Vector2i -> Node3D (bloco aberto)
var _cleared := {}     # Vector2i -> Array[Rect2] (áreas de chão ocupadas, coordenadas do mundo)
var _paths := {}       # id -> arquivo da peça
var _count := 0


func _initialize() -> void:
	_tools = load("res://addons/map_editor/map_tools.gd")
	_builder = load("res://props/prop_builder.gd")
	_rng.seed = SEED
	_roads()
	_highway_block()
	_gas_station()
	_junkyard()
	_ruined_district()
	_dump()
	_roadside()
	_east_camp()
	_save_all()
	quit()


# ------------------------------------------------------------------ estradas

## A avenida da vila (z = 40.5) segue para oeste até a rodovia; no km 28 desce uma rua para o
## bairro em ruínas, que vira para leste e vai até o laboratório da Helena. Para leste a avenida
## termina no portão do ferro-velho (rua sem saída).
func _roads() -> void:
	for x in range(-60, 4, 8):   # avenida até a rodovia
		_road(Vector3(x + 0.5, 0.1, 40.5), -90.0)
	for x in [51.5, 59.5]:      # fim da rua: até o portão do ferro-velho
		_road(Vector3(x, 0.1, 40.5), -90.0)
	for z in range(48, 148, 8):  # rua do bairro
		_road(Vector3(-28.5, 0.1, z + 0.5), 0.0)
	for x in range(-28, 148, 8):  # estrada do laboratório
		_road(Vector3(x - 0.5, 0.1, 152.5), -90.0)


func _road(at: Vector3, yaw: float) -> void:
	_add(at, ROADS[_rng.randi() % ROADS.size()], yaw, {}, 1.0)


# ------------------------------------------------------------------ lugares

## A rodovia de onde a rua vem: fechada por uma barreira militar na borda do mapa.
func _highway_block() -> void:
	_add(Vector3(-61, 0, 33), "container_red", 0.0)
	_add(Vector3(-61, 0, 48), "container_red", 0.0)
	_add(Vector3(-61, 2.6, 33.5), "container_green", 8.0)
	for z in [36.0, 39.0, 42.0, 45.0]:
		_add(Vector3(-56, 0, z), "trafficbarrier_1", 90.0 + _rng.randf_range(-12, 12))
	for i in 6:
		_add(Vector3(-52 + _rng.randf_range(-3, 3), 0, 36 + _rng.randf_range(0, 9)), "trafficcone_1", _rng.randf() * 360)
	_add(Vector3(-50, 0, 46), "vehicle_truck_armored", 75.0)
	_add(Vector3(-47, 0, 33.5), "vehicle_pickup_armored", -100.0)
	for i in 8:
		_add(Vector3(-58 + _rng.randf_range(-1, 1), 0, 30 + i * 2.6), "cinderblock", _rng.randf() * 40)
	_add(Vector3(-50, 0, 30.5), "letreiro_neon", 0.0, {"text": "RODOVIA INTERDITADA", "color": Color(1.0, 0.45, 0.1),
			"stand": true, "flicker": true, "icon": "caveira"})


## Posto abandonado na beira da avenida, antes da vila.
func _gas_station() -> void:
	_add(Vector3(-14, 0, 22), "casa_pequena", 180.0)
	_add(Vector3(-24, 3.4, 31), "toldo", 0.0, {"color_a": Color(0.55, 0.12, 0.1), "color_b": Color(0.8, 0.75, 0.65)})
	for x in [-27.0, -21.0]:
		_add(Vector3(x, 0, 31), "barrel", 0.0)
	_add(Vector3(-24, 0, 27), "vehicle_sports", 25.0)
	_add(Vector3(-8, 0, 30), "wheels_stack", 0.0)
	_add(Vector3(-9.5, 0, 28.5), "pallet_broken", 40.0)
	_add(Vector3(-31, 0, 35), "letreiro_neon", 0.0, {"text": "POSTO", "color": Color(0.2, 0.9, 1.0), "stand": true,
			"flicker": true})


## Ferro-velho no fim da rua sem saída: cerca de alambrado, portão na ponta da avenida,
## pilhas de carcaça, contêineres, pneus, caixa d'água e escritório.
func _junkyard() -> void:
	var x0 := 56.0
	var x1 := 126.0
	var z0 := 6.0
	var z1 := 36.0
	for x in range(int(x0), int(x1), 10):   # norte e sul (o portão fica no sul, de 56 a 66)
		_add(Vector3(x + 5, 0, z0), "alambrado_10m", 0.0, {}, 0.0)
		if x >= 66:
			_add(Vector3(x + 5, 0, z1), "alambrado_10m" if _rng.randf() > 0.2 else "alambrado_quebrado", 0.0, {}, 0.0)
	for z in range(int(z0), int(z1), 10):   # leste e oeste
		_add(Vector3(x0, 0, z + 5), "alambrado_10m", -90.0, {}, 0.0)
		_add(Vector3(x1, 0, z + 5), "alambrado_10m", -90.0, {}, 0.0)
	_add(Vector3(61, 0, 37.5), "letreiro_neon", 0.0, {"text": "FERRO-VELHO", "color": Color(1.0, 0.55, 0.15),
			"stand": true, "icon": "chave"})
	for x in [56.5, 65.5]:
		_add(Vector3(x, 0, 38), "trafficbarrier_2", 0.0)
	_add(Vector3(66, 0, 44.5), "trafficbarrier_1", 0.0)
	# escritório, caixa d'água e contêineres
	_add(Vector3(70, 0, 14), "casa_pequena", 0.0)
	_add(Vector3(119, 0, 11), "watertower", 0.0)
	for i in 3:
		_add(Vector3(112 + i * 0.3, i * 2.6, 30), "container_red" if i != 1 else "container_green", i * 7.0)
	_add(Vector3(100, 0, 31), "container_green", 90.0)
	# fileiras de carcaças empilhadas
	for row in 3:
		for col in 6:
			var at := Vector3(80 + col * 6.5, 0, 12 + row * 7.0)
			if _rng.randf() < 0.15:
				continue
			var stack := 1 + int(_rng.randf() < 0.55) + int(_rng.randf() < 0.2)
			var height := 0.0
			for level in stack:
				var piece := _add(at + Vector3(_rng.randf_range(-0.6, 0.6), height, _rng.randf_range(-0.4, 0.4)),
						WRECKS[_rng.randi() % WRECKS.size()], 90.0 + _rng.randf_range(-15, 15), {}, 1.0 if level == 0 else -1.0)
				if piece:
					height += _height_of(piece) * 0.92
	# sucata solta pelo pátio
	for i in 40:
		var at := Vector3(_rng.randf_range(x0 + 3, x1 - 3), 0, _rng.randf_range(z0 + 3, z1 - 3))
		_add(at, JUNK[_rng.randi() % JUNK.size()], _rng.randf() * 360, {}, 0.3)


## Bairro em ruínas dos dois lados da rua que desce da avenida, e prédios ao longo da
## estrada do laboratório.
func _ruined_district() -> void:
	var kinds := ["building_small_1", "casa_pequena", "building_medium_2_001", "casa_grande", "building_large_2"]
	var z := 56.0
	while z < 140.0:
		for side in [-1, 1]:
			if _rng.randf() < 0.2:
				continue
			var kind: String = kinds[_rng.randi() % kinds.size()]
			_building(Vector3(-28.5, 0, z), Vector3(side, 0, 0), kind, -90.0 * side + _rng.randf_range(-3, 3))
		z += 17.0
	var x := -12.0
	while x < 70.0:
		for side in [-1, 1]:
			if _rng.randf() < 0.35:
				continue
			var kind: String = kinds[_rng.randi() % kinds.size()]
			_building(Vector3(x, 0, 152.5), Vector3(0, 0, side), kind, (180.0 if side < 0 else 0.0) + _rng.randf_range(-3, 3))
		x += 18.0
	# entulho, barris e carros largados pelo bairro
	for i in 30:
		var at := Vector3(-28.5 + _rng.randf_range(-9, 9), 0, _rng.randf_range(54, 165))
		_add(at, ["cinderblock", "trashbag_1", "trashbag_2", "barrel", "pallet_broken", "bloco_de_concreto"][_rng.randi() % 6],
				_rng.randf() * 360, {}, 0.3)


## Prédio na beira da rua: encosta a frente a 7 m do meio da rua (`road`), do lado `away`.
func _building(road: Vector3, away: Vector3, kind: String, yaw: float) -> void:
	var piece := _add(road + away * 20.0, kind, yaw, {}, -1.0)
	if piece == null:
		return
	var box := _box_of(piece)
	var half := absf(box.size.x if away.x != 0.0 else box.size.z) * 0.5
	var center_offset := (box.get_center() - piece.position)
	var along := center_offset.x if away.x != 0.0 else center_offset.z
	piece.position += away * (7.0 + half - 20.0 - along * signf(away.x + away.z))
	var origin := Vector3(floori((road.x + away.x * 20.0) / CHUNK_SIZE), 0, floori((road.z + away.z * 20.0) / CHUNK_SIZE)) * CHUNK_SIZE
	var foot := _box_of(piece)
	var cell2 := Vector2i(int(origin.x / CHUNK_SIZE), int(origin.z / CHUNK_SIZE))
	for key: Vector2i in _neighbors(cell2):
		if not _cleared.has(key):
			_cleared[key] = []
		(_cleared[key] as Array).append(Rect2(foot.position.x + origin.x, foot.position.z + origin.z, foot.size.x, foot.size.z).grow(1.5))


## Lixão ao norte da vila: montes de lixo, carcaças e contêineres.
func _dump() -> void:
	var centers := [Vector3(-40, 0, -30), Vector3(-10, 0, -45), Vector3(25, 0, -25), Vector3(55, 0, -48),
			Vector3(90, 0, -30), Vector3(120, 0, -50), Vector3(150, 0, -20)]
	for center: Vector3 in centers:
		for i in 18:
			var at: Vector3 = center + Vector3(_rng.randf_range(-9, 9), 0, _rng.randf_range(-9, 9))
			var pick: String = ["trashbag_1", "trashbag_2", "trashbag_1", "barrel", "pallet_broken", "wheels_stack",
					"couch", "wheel", "pipes"][_rng.randi() % 9]
			_add(at, pick, _rng.randf() * 360, {}, 0.2)
		_add(center + Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-4, 4)), WRECKS[_rng.randi() % WRECKS.size()],
				_rng.randf() * 360)
		if _rng.randf() < 0.6:
			_add(center + Vector3(10, 0, _rng.randf_range(-5, 5)), "container_red" if _rng.randf() < 0.5 else "container_green",
					_rng.randf_range(-30, 30))


## Carcaças no acostamento, postes e cones pela estrada.
func _roadside() -> void:
	for x in range(-44, 0, 14):
		_add(Vector3(x, 0, 45.5), "poste_de_luz", -180.0)
	for z in range(60, 146, 18):
		_add(Vector3(-23.5, 0, z), "poste_de_luz", -90.0)
	for x in range(-30, 140, 11):
		if _rng.randf() < 0.45:
			var side: float = -1.0 if _rng.randf() < 0.5 else 1.0
			_add(Vector3(x + _rng.randf_range(-3, 3), 0, 152.5 + side * _rng.randf_range(5.5, 7.5)),
					WRECKS[_rng.randi() % WRECKS.size()], _rng.randf_range(-30, 30) + (0.0 if _rng.randf() < 0.5 else 180.0))
	for z in range(50, 146, 13):
		if _rng.randf() < 0.4:
			_add(Vector3(-28.5 + _rng.randf_range(-3, 3), 0, z), WRECKS[_rng.randi() % WRECKS.size()], _rng.randf() * 360)
	for i in 10:
		_add(Vector3(_rng.randf_range(-60, 0), 0, 40.5 + _rng.randf_range(-3.5, 3.5)), "trafficcone_2", _rng.randf() * 360, {}, 0.0)


## Acampamento abandonado no deserto do leste (perto da caverna).
func _east_camp() -> void:
	var c := Vector3(160, 0, 20)
	_add(c + Vector3(-6, 0, 0), "vehicle_truck", 30.0)
	_add(c + Vector3(5, 0, -4), "container_red", 80.0)
	_add(c + Vector3(6, 0, 6), "watertower", 0.0)
	_add(c + Vector3(-2, 3.0, 6), "toldo", 0.0, {"color_a": Color(0.35, 0.3, 0.2), "color_b": Color(0.6, 0.55, 0.4)})
	for i in 14:
		_add(c + Vector3(_rng.randf_range(-10, 10), 0, _rng.randf_range(-10, 10)), JUNK[_rng.randi() % JUNK.size()],
				_rng.randf() * 360, {}, 0.3)


# ------------------------------------------------------------------ montagem

## Põe a peça `id` na posição do mundo `at`. `clear` = folga (m) em volta do pé da peça onde
## árvores e pedras são tiradas (negativo: peça empilhada, não ocupa chão).
func _add(at: Vector3, id: String, yaw: float, fields := {}, clear := 1.0) -> Node3D:
	var cell := Vector2i(floori(at.x / CHUNK_SIZE), floori(at.z / CHUNK_SIZE))
	if cell.x < -1 or cell.x > 2 or cell.y < -1 or cell.y > 2:
		return null
	var path := _piece_path(id)
	if path.is_empty():
		push_warning("Peça não encontrada: %s" % id)
		return null
	var scene := _scene(cell)
	var group := scene.get_node("Navigation/" + GROUP)
	var piece: Node3D = (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE)
	_count += 1
	piece.name = "%s_%d" % [id.capitalize().replace(" ", ""), _count]
	piece.position = at - Vector3(cell.x, 0, cell.y) * CHUNK_SIZE
	piece.rotation.y = deg_to_rad(yaw)
	for key: String in fields:
		piece.set(key, fields[key])
	group.add_child(piece)
	piece.owner = scene
	if clear >= 0.0:
		var box := _box_of(piece)
		if box.size != Vector3.ZERO:
			var foot := Rect2(box.position.x + cell.x * CHUNK_SIZE, box.position.z + cell.y * CHUNK_SIZE, box.size.x, box.size.z)
			for key: Vector2i in _neighbors(cell):
				if not _cleared.has(key):
					_cleared[key] = []
				(_cleared[key] as Array).append(foot.grow(clear))
	return piece


func _piece_path(id: String) -> String:
	if _paths.has(id):
		return _paths[id]
	var path := "res://world/prefabs/%s.tscn" % id
	if not ResourceLoader.exists(path):
		path = _builder.prefab_path_of(id)
	if path.is_empty() and MODELS.has(id):
		path = _builder.make_from_model(MODELS[id][0], MODELS[id][1])
	_paths[id] = path
	return path


func _scene(cell: Vector2i) -> Node3D:
	if _scenes.has(cell):
		return _scenes[cell]
	var scene: Node3D = _tools.open_scene(_chunk_path(cell))
	var nav := scene.get_node("Navigation")
	var old := nav.get_node_or_null(GROUP)
	if old:
		nav.remove_child(old)
		old.free()
	var group := Node3D.new()
	group.name = GROUP
	nav.add_child(group)
	group.owner = scene
	if cell == Vector2i.ZERO:
		for name: String in REMOVE_IN_VILLAGE:
			var node := nav.get_node_or_null(NodePath(name))
			if node:
				nav.remove_child(node)
				node.free()
	_scenes[cell] = scene
	return scene


func _chunk_path(cell: Vector2i) -> String:
	return "res://world/chunks/chunk_%d_%d.tscn" % [cell.x, cell.y]


func _neighbors(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			out.append(cell + Vector2i(dx, dz))
	return out


## Caixa (no espaço do bloco) das malhas da peça.
func _box_of(piece: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mesh_node in piece.find_children("*", "MeshInstance3D", true, false):
		var mesh := mesh_node as MeshInstance3D
		if mesh.mesh == null or not mesh.visible:
			continue
		var xform := mesh.transform
		var node := mesh.get_parent()
		while node != null and node != piece.get_parent():
			if node is Node3D:
				xform = (node as Node3D).transform * xform
			node = node.get_parent()
		var part := xform * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


func _height_of(piece: Node3D) -> float:
	return maxf(_box_of(piece).size.y, 0.5)


## Tira árvores, pedras e moitas embaixo das peças e salva os blocos mexidos.
func _save_all() -> void:
	var removed := 0
	for cell: Vector2i in _cleared:
		var areas: Array = _cleared[cell]
		if not _scenes.has(cell):
			if not ResourceLoader.exists(_chunk_path(cell)):
				continue
			_scene(cell)
		var nav: Node = (_scenes[cell] as Node3D).get_node("Navigation")
		for child in nav.get_children():
			var name := String(child.name)
			if not (name.begins_with("Tree_") or name.begins_with("Rock_") or name.begins_with("Arbusto")
					or name.begins_with("Arvore") or name.begins_with("Rocha")):
				continue
			var at := (child as Node3D).position + Vector3(cell.x, 0, cell.y) * CHUNK_SIZE
			for area: Rect2 in areas:
				if area.has_point(Vector2(at.x, at.z)):
					nav.remove_child(child)
					child.free()
					removed += 1
					break
	# Montes de terra lisos (morro/barranco) saem: o relevo agora é o do chão (Terrain).
	for cell: Vector2i in _scenes:
		var nav: Node = (_scenes[cell] as Node3D).get_node("Navigation")
		for child in nav.get_children():
			if String(child.name).begins_with("Morro") or String(child.name).begins_with("Barranco"):
				nav.remove_child(child)
				child.free()
				removed += 1
	for cell: Vector2i in _scenes:
		var result: Error = _tools.save_scene(_scenes[cell], _chunk_path(cell), null)
		if result != OK:
			push_error("Falhou ao salvar %s: %s" % [_chunk_path(cell), result])
	print("Cenário: %d peças em %d blocos, %d árvores/pedras tiradas" % [_count, _scenes.size(), removed])
