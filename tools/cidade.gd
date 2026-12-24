extends SceneTree
## Monta a cidade a partir do plano de ruas (world/cidade/plano.json): limpa a pista, põe calçada,
## postes, fiação, prédios encostados na rua, carcaças no meio-fio e cantos com história.
##
## Regra da rua: o miolo (FREE m para cada lado do meio) fica SEMPRE livre, para dirigir um dia; tralha
## só na beirada. Carro nunca em cima de carro. Tudo vai para o grupo "Navigation/Cidade" de cada bloco
## (peças normais: dá para mover e apagar no /editar). Rodar de novo refaz só esse grupo, com o mesmo
## resultado (semente fixa); as peças do dono (god_*) nunca são apagadas, no máximo saem da pista.
## Uso: godot --headless --path . -s tools/cidade.gd

const PLAN := "res://world/cidade/plano.json"
const WIRE := "res://world/cidade/fio.tres"
const GROUP := "Cidade"
const SEED := 20261224
const CHUNK := 64.0
## Metade da faixa livre no meio da rua (m) e altura do tampo da calçada.
const FREE := 2.7
const CURB := 0.13
## Áreas em que nada é construído: vila, ferro-velho, laboratório demolido, boca da caverna, loja de
## chips, laboratório novo, bloqueio.
const KEEP := [Rect2(-1, -3, 66, 68), Rect2(55, 3, 73, 35), Rect2(136, 160.4, 32, 26), Rect2(146, 78, 28, 28),
	Rect2(-21, 20, 14, 14), Rect2(258, 66, 60, 62), Rect2(200, 158, 14, 10)]
const EDGE := Rect2(-61, -61, 378, 250)
## Grupos que outro construtor pôs no lugar certo (lojas_e_laboratorio.gd): contam como ocupado, não saem.
const PLACED := ["Lojas", "Laboratorio", "LabDemolido", "Placas", "Bloqueio", "Achados"]
const NATURE := ["Tree_", "Rock_", "Arbusto", "Arvore", "Rocha"]
const VEHICLES := ["onibus", "vehicle_truck", "vehicle_pickup", "vehicle_sports", "carro_quebrado"]
## Terrenos: id -> [frente, fundo] (m), já com folga.
const LOTS := {
	"building_small_1": Vector2(13.0, 15.0), "building_medium_2_001": Vector2(15.6, 13.6), "building_large_2": Vector2(21.4, 17.2),
	"predio_esqueleto": Vector2(16.0, 13.0), "predio_rasgado": Vector2(16.6, 14.6), "galpao": Vector2(15.0, 20.8),
	"casa_laranja_1": Vector2(10.4, 7.4), "casa_laranja_2": Vector2(8.4, 8.4), "casa_laranja_3": Vector2(9.4, 7.4),
	"acampamento": Vector2(15.0, 11.0), "feira": Vector2(16.0, 8.0), "entulho": Vector2(7.0, 6.0), "barraco": Vector2(5.4, 5.0),
}
## O que cada rua tem mais (repetir = mais chance).
const DISTRICTS := {
	"avenida_oeste": ["building_medium_2_001", "predio_rasgado", "building_small_1", "building_large_2", "entulho", "acampamento"],
	"avenida_leste": ["galpao", "predio_esqueleto", "building_small_1", "predio_rasgado", "entulho", "casa_laranja_2", "acampamento"],
	"rua_do_meio": ["building_small_1", "building_medium_2_001", "predio_rasgado", "feira", "casa_laranja_1", "predio_esqueleto", "entulho"],
	"estrada_do_laboratorio": ["building_medium_2_001", "predio_esqueleto", "galpao", "casa_laranja_3", "entulho", "predio_rasgado"],
	"rua_do_lixao": ["casa_laranja_1", "casa_laranja_2", "casa_laranja_3", "barraco", "barraco", "entulho", "acampamento", "galpao"],
	"rua_das_ruinas": ["predio_rasgado", "entulho", "building_small_1", "predio_esqueleto", "acampamento", "casa_laranja_3"],
	"rua_do_porto": ["casa_laranja_3", "casa_laranja_1", "casa_laranja_2", "barraco", "feira", "building_small_1", "entulho"],
	"rua_da_serra": ["casa_laranja_2", "casa_laranja_3", "casa_laranja_1", "barraco", "predio_esqueleto", "entulho", "acampamento"],
	"rua_da_contencao": ["predio_esqueleto", "building_small_1", "galpao", "entulho", "predio_rasgado", "barraco", "acampamento"],
	"rua_do_muro": ["galpao", "casa_laranja_1", "entulho", "barraco", "predio_rasgado"],
}
const JUNK := ["trashbag_1", "trashbag_2", "trashbag_1", "wheels_stack", "caixotes", "barrel", "pallet_broken", "cinderblock", "couch", "pipes"]

## Carregados só na hora de rodar: antes disso os serviços do jogo (InputService...) ainda não existem,
## os roteiros das peças não compilam e salvar o bloco perderia os ajustes delas.
var _tools: Script
var _builder: Script
var _ground: Script
var _rng := RandomNumberGenerator.new()
var _streets: Array[Dictionary] = []
var _walk := 2.6
var _chunks := {}        # Vector2i -> raiz do bloco
var _groups := {}        # Vector2i -> grupo Cidade
var _taken: Array[Rect2] = []   # o que já está construído
var _cars: Array[Rect2] = []
var _paved: Array[Rect2] = []   # calçadas postas
var _paths := {}
var _count := {}
var _serial := 0


func _initialize() -> void:
	_tools = load("res://addons/map_editor/map_tools.gd")
	_builder = load("res://props/prop_builder.gd")
	_ground = load("res://world/terrain.gd")
	_rng.seed = SEED
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	_walk = plan.calcada
	for street: Dictionary in plan.ruas:
		_streets.append(street)
	for path in (_builder.prefab_files() as PackedStringArray):
		_paths[path.get_file().get_basename()] = path
	var map: Resource = load("res://world/test_world.tres")
	for cell: Vector2i in map.chunks:
		var root: Node3D = _tools.open_scene(map.chunks[cell])
		_chunks[cell] = root
		var nav := root.get_node("Navigation")
		var old := nav.get_node_or_null(GROUP)
		if old:
			nav.remove_child(old)
			old.free()
		var group := Node3D.new()
		group.name = GROUP
		nav.add_child(group)
		group.owner = root
		_groups[cell] = group
	_old_streets()
	_survey()
	_sidewalks()
	_wrecks()
	_lots()
	_backlots()
	_poles()
	_billboards()
	_street_corners()
	_trim_nature()
	_check_lanes()
	for cell: Vector2i in _chunks:
		if (_groups[cell] as Node).get_child_count() == 0:
			(_groups[cell] as Node).free()
		var err: Error = _tools.save_scene(_chunks[cell], map.chunks[cell], null)
		if err != OK:
			push_error("Não salvou %s" % map.chunks[cell])
	print("CIDADE ", _count)
	quit()


# ------------------------------------------------------------------ contas de rua

func _height(x: float, z: float) -> float:
	return _ground.height(x, z)

func _is_x(street: Dictionary) -> bool:
	return street.eixo == "x"


## Ponto do mundo: `along` = posição na rua, `off` = distância para o lado (com sinal).
func _at(street: Dictionary, along: float, off: float) -> Vector2:
	return Vector2(along, street.em + off) if _is_x(street) else Vector2(street.em + off, along)


## Giro (y) de quem fica do lado `side` da rua olhando para ela (frente = +Z da peça).
func _face(street: Dictionary, side: float) -> float:
	if _is_x(street):
		return PI if side > 0.0 else 0.0
	return -PI * 0.5 if side > 0.0 else PI * 0.5


func _rect(street: Dictionary, from: float, to: float, near: float, far: float) -> Rect2:
	var a := _at(street, from, near)
	var b := _at(street, to, far)
	return Rect2(a, Vector2.ZERO).expand(b)


func _road(street: Dictionary, extra := 0.0) -> Rect2:
	return _rect(street, street.de - extra, street.ate + extra, -street.meia - extra, street.meia + extra)


func _on_road(area: Rect2, extra := 0.0) -> bool:
	for street in _streets:
		if _road(street, extra).intersects(area):
			return true
	return false


func _hits(area: Rect2, list: Array[Rect2], gap := 0.0) -> bool:
	var grown := area.grow(gap)
	for other in list:
		if other.intersects(grown):
			return true
	return false


# ------------------------------------------------------------------ peças

func _cell(at: Vector2) -> Vector2i:
	return Vector2i((at / CHUNK).floor())


func _put(id: String, at: Vector2, turn := 0.0, y := 0.0, stretch := Vector3.ONE) -> Node3D:
	var cell := _cell(at)
	if not _chunks.has(cell) or not _paths.has(id):
		if not _paths.has(id):
			push_error("Sem a peça " + id)
		return null
	var piece := (load(_paths[id]) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	return _add(piece, id, cell, at, turn, y, stretch)


func _add(piece: Node3D, id: String, cell: Vector2i, at: Vector2, turn: float, y: float, stretch := Vector3.ONE) -> Node3D:
	_serial += 1
	_count[id] = int(_count.get(id, 0)) + 1
	piece.name = "%s_%d" % [id.to_pascal_case(), _serial]
	var local := at - Vector2(cell) * CHUNK
	piece.transform = Transform3D(Basis(Vector3.UP, turn) * Basis.from_scale(stretch), Vector3(local.x, y, local.y))
	(_groups[cell] as Node).add_child(piece)
	piece.owner = _chunks[cell]
	return piece


## Quanto afundar uma peça larga para nenhum canto ficar no ar; e quanto o chão varia embaixo dela.
func _settle(area: Rect2) -> Vector2:
	var middle := _height(area.get_center().x, area.get_center().y)
	var low := middle
	var high := middle
	for i in 5:
		for j in 5:
			var p := area.position + area.size * Vector2(i, j) * 0.25
			var h := _height(p.x, p.y)
			low = minf(low, h)
			high = maxf(high, h)
	return Vector2(low - middle, high - low)


## Retângulo no chão das malhas de uma peça que já está no bloco.
func _footprint(piece: Node3D, cell: Vector2i) -> Rect2:
	var box := AABB()
	var first := true
	var meshes := piece.find_children("*", "MeshInstance3D", true, false)
	if piece is MeshInstance3D:
		meshes.append(piece)
	for mesh: MeshInstance3D in meshes:
		if mesh.mesh == null:
			continue
		var xform := Transform3D.IDENTITY
		var node: Node = mesh
		while node != piece.get_parent():
			if node is Node3D:
				xform = (node as Node3D).transform * xform
			node = node.get_parent()
		var local := xform * mesh.get_aabb()
		box = local if first else box.merge(local)
		first = false
	if first:
		return Rect2()
	return Rect2(Vector2(box.position.x, box.position.z) + Vector2(cell) * CHUNK, Vector2(box.size.x, box.size.z))


func _pieces(cell: Vector2i) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for child in (_chunks[cell] as Node).get_node("Navigation").get_children():
		if String(child.name) in ["Ground", "Tiles", GROUP]:
			continue
		if String(child.name) in ["Cenario", "Escombros"] or String(child.name) in PLACED:
			for piece in child.get_children():
				if piece is Node3D:
					out.append(piece)
		elif child is Node3D:
			out.append(child)
	return out


func _nature(piece: Node) -> bool:
	for start: String in NATURE:
		if String(piece.name).begins_with(start):
			return true
	return false


# ------------------------------------------------------------------ o que já existe

## Pista antiga (peças de rua, faixas) sai: a rua agora é pintada no chão. O que sobrou no meio da
## pista vai para a beirada; cerca do cenário que cruza a rua sai.
func _old_streets() -> void:
	for cell: Vector2i in _chunks:
		_clear_tiles(cell)
		for piece in _pieces(cell):
			var file := piece.scene_file_path.get_file().get_basename()
			if String(piece.get_parent().name) in PLACED:
				continue
			var made := String(piece.get_parent().name) == "Cenario"
			var area := _footprint(piece, cell)
			if file.begins_with("street_") or (file == "poste_de_luz" and made):
				piece.free()
			elif file.begins_with("decal_") or file in ["prop_manholecover", "prop_drain"]:
				if _on_road(area):
					if file.begins_with("decal_broken") or file == "decal_stop":
						piece.free()
					else:
						piece.position.y = 0.012
			elif _nature(piece) or area.size == Vector2.ZERO or file.begins_with("floor_") or file == "townsign":
				continue
			elif made and file.begins_with("alambrado") and _on_road(area, -1.0):
				piece.free()
			else:
				_push_out(piece, cell, file)


## Parede pintada na grade (Tiles) atravessada na rua: abre a passagem.
func _clear_tiles(cell: Vector2i) -> void:
	var tiles := (_chunks[cell] as Node).get_node_or_null("Navigation/Tiles") as GridMap
	if tiles == null:
		return
	# Sala cortada ao meio fica pior que sala nenhuma: sai tudo o que está ligado ao trecho da rua.
	var going: Array[Vector3i] = []
	for spot: Vector3i in tiles.get_used_cells():
		var at := tiles.position + tiles.map_to_local(spot)
		if _on_road(Rect2(Vector2(at.x, at.z) + Vector2(cell) * CHUNK - Vector2.ONE * 0.5, Vector2.ONE), 1.5):
			going.append(spot)
	while not going.is_empty():
		var spot: Vector3i = going.pop_back()
		if tiles.get_cell_item(spot) == GridMap.INVALID_CELL_ITEM:
			continue
		tiles.set_cell_item(spot, GridMap.INVALID_CELL_ITEM)
		_count["parede na rua"] = int(_count.get("parede na rua", 0)) + 1
		for x in range(-1, 2):
			for y in range(-1, 2):
				for z in range(-1, 2):
					going.append(spot + Vector3i(x, y, z))


func _push_out(piece: Node3D, cell: Vector2i, file: String) -> void:
	var big := VEHICLES.has(file) or file.begins_with("container") or file.begins_with("vehicle")
	for attempt in 4:
		var moved := false
		for street in _streets:
			var lane := _rect(street, street.de, street.ate, -FREE, FREE)
			var area := _footprint(piece, cell)
			if not lane.intersects(area):
				continue
			moved = true
			var wide := area.size.y if _is_x(street) else area.size.x
			var long := area.size.x if _is_x(street) else area.size.y
			if big and wide > long:
				piece.rotate_y(PI * 0.5)
				area = _footprint(piece, cell)
				wide = area.size.y if _is_x(street) else area.size.x
			var center := area.get_center()
			var off: float = (center.y if _is_x(street) else center.x) - float(street.em)
			var side := 1.0 if off >= 0.0 else -1.0
			var goal := maxf(FREE + wide * 0.5 + 0.1, float(street.meia) - wide * 0.5 - 0.1) if big else float(street.meia) + 0.5 + wide * 0.5
			var shift: float = side * goal - off
			piece.position += Vector3(0, 0, shift) if _is_x(street) else Vector3(shift, 0, 0)
			_count["tirou da pista"] = int(_count.get("tirou da pista", 0)) + 1
		if not moved:
			return
	if String(piece.name).begins_with("god_"):
		print("FICOU NA PISTA (do dono): %s em %s" % [piece.name, _footprint(piece, cell).get_center()])
	else:
		piece.free()


func _survey() -> void:
	for keep: Rect2 in KEEP:
		_taken.append(keep)
	for cell: Vector2i in _chunks:
		for piece in _pieces(cell):
			if _nature(piece):
				continue
			var area := _footprint(piece, cell)
			if area.size.x > 1.6 or area.size.y > 1.6:
				if VEHICLES.has(piece.scene_file_path.get_file().get_basename()):
					_cars.append(area)
				_taken.append(area)
		var spots := (_chunks[cell] as Node).get_children()
		var way := (_chunks[cell] as Node).get_node_or_null("Caminho_Lab4")
		if way:
			spots.append_array(way.get_children())
		for child in spots:
			if child is Marker3D or String(child.name).begins_with("Spawner") or String(child.name).begins_with("Npc") or String(child.name).begins_with("Entrance"):
				var at := (child as Node3D).position
				_taken.append(Rect2(Vector2(at.x, at.z) + Vector2(cell) * CHUNK - Vector2.ONE * 1.8, Vector2.ONE * 3.6))


# ------------------------------------------------------------------ calçada

func _sidewalks() -> void:
	for street in _streets:
		for side: float in [-1.0, 1.0]:
			var off: float = side * (float(street.meia) + _walk * 0.5)
			# Trechos livres: tira onde outra rua atravessa este lado.
			var cuts: Array[Vector2] = []
			for other in _streets:
				if _is_x(other) == _is_x(street):
					if other.id != street.id and absf(float(other.em) - float(street.em)) < 1.0:
						# A mesma avenida continua com outra largura.
						continue
					continue
				var reach: float = float(street.em) + off
				if reach < float(other.de) - 0.5 or reach > float(other.ate) + 0.5:
					continue
				var half: float = float(other.meia) + (0.0 if _is_x(street) else _walk)
				cuts.append(Vector2(float(other.em) - half, float(other.em) + half))
			cuts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
			var from: float = street.de
			for cut in cuts:
				# Cruzamento depois do fim desta rua é da rua seguinte.
				_pave(street, side, off, from, minf(cut.x, float(street.ate)))
				from = maxf(from, cut.y)
			_pave(street, side, off, from, street.ate)


func _pave(street: Dictionary, side: float, off: float, from: float, to: float) -> void:
	var length := to - from
	if length < 1.5:
		return
	var count := maxi(1, roundi(length / 8.0))
	var step := length / count
	var before := false
	for i in count + 1:
		var along := from + (i + 0.5) * step
		var area := _rect(street, along - step * 0.5, along + step * 0.5, off - _walk * 0.5, off + _walk * 0.5)
		var free := i < count and not _blocked_walk(area)
		# Ponta da calçada: uma rampa fecha o corte.
		if free != before:
			var cut := from + i * step
			var away := -1.0 if free else 1.0
			var turn := (0.0 if away < 0.0 else PI) if _is_x(street) else (-PI * 0.5 if away < 0.0 else PI * 0.5)
			var at := _at(street, cut + away * 0.8, off)
			if not _hits(Rect2(at, Vector2.ZERO), _paved, 0.0):
				_put("calcada_rampa", at, turn)
		before = free
		if not free:
			continue
		_put("calcada", _at(street, along, off), _face(street, side), 0.0, Vector3(step / 8.0, 1, 1))
		_paved.append(area)


## Casa, contêiner ou piso do dono no lugar: a calçada para ali.
func _blocked_walk(area: Rect2) -> bool:
	var inner := area.grow(-0.35)
	for cell: Vector2i in _chunks:
		if not Rect2(Vector2(cell) * CHUNK - Vector2.ONE * 12.0, Vector2.ONE * (CHUNK + 24.0)).intersects(area):
			continue
		for piece in _pieces(cell):
			if _nature(piece):
				continue
			var own := _footprint(piece, cell)
			var file := piece.scene_file_path.get_file()
			if (own.size.x * own.size.y > 9.0 or file.begins_with("floor_")) and own.intersects(inner) and not file.begins_with("vehicle"):
				return true
	return false


func _lift(at: Vector2) -> float:
	for area in _paved:
		if area.has_point(at):
			return CURB
	return 0.0


# ------------------------------------------------------------------ carcaças no meio-fio

func _wrecks() -> void:
	for street in _streets:
		if street.id == "avenida_vila":
			continue
		var along: float = float(street.de) + _rng.randf_range(4, 12)
		while along < float(street.ate) - 5.0:
			var id: String = ["carro_quebrado", "vehicle_sports", "vehicle_sports", "vehicle_pickup", "vehicle_truck", "onibus", "carro_quebrado"][_rng.randi() % 7]
			if id == "onibus" and int(_count.get("onibus", 0)) >= 6:
				id = "carro_quebrado"
			var half := {"onibus": Vector2(1.4, 5.0), "vehicle_truck": Vector2(1.35, 2.7)}.get(id, Vector2(1.05, 2.5)) as Vector2
			var side := -1.0 if _rng.randf() < 0.5 else 1.0
			var off: float = side * maxf(FREE + half.x + 0.12, float(street.meia) - half.x + _rng.randf_range(-0.2, 0.5))
			var area := _rect(street, along - half.y, along + half.y, off - half.x, off + half.x)
			var crossing := false
			for other in _streets:
				if other.id != street.id and _road(other, 1.0).intersects(area):
					crossing = true
			if not crossing and not _hits(area, _cars, 0.8) and not _hits(area, _solid_taken(), 0.2):
				var turn := (PI * 0.5 if _is_x(street) else 0.0) + (PI if _rng.randf() < 0.5 else 0.0) + _rng.randf_range(-0.06, 0.06)
				var at := _at(street, along, off)
				_put(id, at, turn, 0.0 if absf(off) + half.x < float(street.meia) + 0.2 else 0.06)
				_cars.append(area)
				_taken.append(area)
				if id != "onibus" and int(_count.get("fogo_de_carro", 0)) < 5 and _rng.randf() < 0.16:
					_put("fogo_de_carro", at + Vector2(0, 1.4).rotated(-turn), 0.0, 0.75)
			along += half.y * 2.0 + _rng.randf_range(5, 22)


func _solid_taken() -> Array[Rect2]:
	return _taken.slice(KEEP.size())


# ------------------------------------------------------------------ terrenos

func _lots() -> void:
	for street in _streets:
		var menu: Array = DISTRICTS.get(street.id, [])
		if menu.is_empty():
			continue
		for side: float in [-1.0, 1.0]:
			var along: float = float(street.de) - 6.0
			var last := ""
			while along < float(street.ate) + 4.0:
				var built := false
				var tries := menu.duplicate()
				for i in range(tries.size() - 1, 0, -1):
					var j := _rng.randi() % (i + 1)
					var swap: String = tries[i]
					tries[i] = tries[j]
					tries[j] = swap
				tries.append_array(["casa_laranja_2", "barraco"])
				for id: String in tries:
					if id == last and id != "barraco":
						continue
					var lot: Vector2 = LOTS[id]
					var near: float = float(street.meia) + _walk + 0.35
					var area := _rect(street, along, along + lot.x, side * near, side * (near + lot.y))
					if _build(id, area, _face(street, side)):
						along += lot.x + (_rng.randf_range(0.2, 1.4) if _rng.randf() < 0.7 else _rng.randf_range(3.0, 6.0))
						last = id
						built = true
						break
				if not built:
					along += 2.0


func _build(id: String, area: Rect2, turn: float) -> bool:
	if not EDGE.encloses(area) or _on_road(area, _walk) or _hits(area, _taken, 0.15):
		return false
	var ground := _settle(area)
	if ground.y > (0.45 if id in ["galpao", "acampamento", "feira", "barraco"] else 1.6):
		return false
	_taken.append(area)
	var at := area.get_center()
	match id:
		"acampamento":
			_camp(at, turn)
		"feira":
			_market(at, turn)
		"entulho":
			_put("entulho", at, turn + _rng.randf_range(-0.5, 0.5), -0.05)
			_litter(at, 3.2, 3)
		"galpao":
			_put(id, at, turn, ground.x)
			_warehouse_things(at, turn)
		_:
			_put(id, at, turn, ground.x)
			_front_litter(area, turn)
	return true


## Peças com posição relativa: `x` para o lado, `z` para a frente (a rua fica em +z).
func _near(id: String, center: Vector2, turn: float, offset: Vector2, spin := 0.0, y := 0.0) -> void:
	_put(id, center + offset.rotated(-turn), turn + spin, y)


func _camp(at: Vector2, turn: float) -> void:
	_near("barraco", at, turn, Vector2(-4.7, -2.4), 0.25)
	_near("barraco", at, turn, Vector2(4.4, -2.7), -0.3)
	_near("tambor_de_fogo", at, turn, Vector2(0.2, 1.2))
	_near("couch", at, turn, Vector2(-0.4, -1.4), _rng.randf_range(-0.2, 0.2))
	_near("caixotes", at, turn, Vector2(2.4, 1.8), 0.7)
	_near("cinderblock", at, turn, Vector2(-1.6, 1.9), 1.0)
	_near("wheels_stack", at, turn, Vector2(6.3, 2.6))
	_near("barrel", at, turn, Vector2(-6.4, 2.2))
	_near(["maquina_racao", "conteiner"][_rng.randi() % 2] if _rng.randf() < 0.3 else "pallet_broken", at, turn, Vector2(0.4, -4.2))
	_near("sacos_areia", at, turn, Vector2(-2.6, 4.6), PI)


func _market(at: Vector2, turn: float) -> void:
	for i in 4:
		_near("barraca_feira", at, turn, Vector2(-5.7 + i * 3.8, -1.6 + (i % 2) * 0.5), _rng.randf_range(-0.12, 0.12))
	_near("maquina_racao", at, turn, Vector2(7.2, 1.8), -0.4)
	_near("caixotes", at, turn, Vector2(-7.0, 2.0), 0.4)
	_near("trashbag_1", at, turn, Vector2(2.0, 2.2), 1.2)
	_near("pallet_broken", at, turn, Vector2(-2.6, 2.4), 0.8)
	_near("tambor_de_fogo", at, turn, Vector2(4.6, 2.6))


func _warehouse_things(at: Vector2, turn: float) -> void:
	_near("vehicle_pickup", at, turn, Vector2(-4.6, -3.0), 0.05, 0.05)
	_near("caixotes", at, turn, Vector2(5.4, -6.0), 0.3, 0.05)
	_near("wheels_stack", at, turn, Vector2(5.8, -3.4), 0.0, 0.05)
	_near("barrel", at, turn, Vector2(5.8, -2.0), 0.0, 0.05)
	_near("barrel", at, turn, Vector2(5.0, -1.7), 1.0, 0.05)
	_near("couch", at, turn, Vector2(5.0, 4.2), -PI * 0.5, 0.05)
	_near("tambor_de_fogo", at, turn, Vector2(3.2, 4.4), 0.0, 0.05)
	_near("pipes", at, turn, Vector2(-5.2, 5.4), 0.1, 0.05)


func _litter(at: Vector2, around: float, count: int) -> void:
	for i in count:
		var spot := at + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(around * 0.8, around * 1.15)
		if not _on_road(Rect2(spot - Vector2.ONE * 0.5, Vector2.ONE), 0.6) and not _hits(Rect2(spot, Vector2.ZERO), _cars, 0.8):
			_put(["trashbag_1", "cinderblock", "wheel", "trashbag_2", "pallet_broken"][_rng.randi() % 5], spot, _rng.randf() * TAU, _lift(spot))


## Lixo encostado na fachada, em cima da calçada.
func _front_litter(area: Rect2, turn: float) -> void:
	var front := Vector2(0, 1).rotated(-turn)
	var along := Vector2(1, 0).rotated(-turn)
	var half := absf(area.size.dot(front.abs())) * 0.5
	var wide := absf(area.size.dot(along.abs())) * 0.5
	for i in 1 + _rng.randi() % 3:
		var spot := area.get_center() + front * (half + 0.75) + along * _rng.randf_range(-wide, wide) * 0.85
		if not _hits(Rect2(spot, Vector2.ZERO), _taken, 0.5):
			_put(JUNK[_rng.randi() % JUNK.size()], spot, turn + _rng.randf_range(-0.4, 0.4), _lift(spot))
			_taken.append(Rect2(spot - Vector2.ONE * 0.6, Vector2.ONE * 1.2))


## Miolo das quadras: prédios altos ao fundo (enchem o horizonte) e barracos entre eles.
func _backlots() -> void:
	for i in 900:
		var id: String = ["building_large_2", "building_medium_2_001", "predio_rasgado", "predio_esqueleto", "building_small_1", "casa_laranja_3", "casa_laranja_2", "casa_laranja_1", "entulho", "barraco"][mini(9, floori(i / 90.0))]
		var turn := (_rng.randi() % 4) * PI * 0.5
		var lot: Vector2 = LOTS[id]
		if absf(sin(turn)) > 0.5:
			lot = Vector2(lot.y, lot.x)
		var at := Vector2(_rng.randf_range(EDGE.position.x, EDGE.end.x - lot.x), _rng.randf_range(EDGE.position.y, EDGE.end.y - lot.y))
		var area := Rect2(at, lot)
		if int(_count.get("fundos", 0)) < 46 and not _hits(area, _taken, 2.6):
			if _build(id, area, turn):
				_count["fundos"] = int(_count.get("fundos", 0)) + 1


# ------------------------------------------------------------------ postes e fios

func _poles() -> void:
	for street in _streets:
		var village: bool = street.id == "avenida_vila"
		var before := Vector2.INF
		var along: float = float(street.de) + 5.0
		var turn := PI * 0.5 if _is_x(street) else 0.0
		while along < float(street.ate):
			var at := _at(street, along, -(float(street.meia) + _walk - 0.35))
			var spot := Rect2(at - Vector2.ONE * 0.3, Vector2.ONE * 0.6)
			if not village and not _on_road(spot, 0.3) and not _hits(spot, _solid_taken(), 0.1):
				_put("poste_fios", at, turn, _lift(at) - 0.05)
				_taken.append(spot)
				if before != Vector2.INF and before.distance_to(at) < 48.0:
					_wire(before, at)
				before = at
				along += 25.0
			else:
				along += 2.0
		# Luz da rua: dos dois lados, alternada, com o braço por cima da pista.
		along = float(street.de) + 11.0
		var side := 1.0
		while along < float(street.ate):
			var at := _at(street, along, side * (float(street.meia) + 0.45))
			var spot := Rect2(at - Vector2.ONE * 0.3, Vector2.ONE * 0.6)
			if not village and not _on_road(spot) and not _hits(spot, _solid_taken(), 0.1):
				_put("poste_de_luz", at, _face(street, side), _lift(at))
				_taken.append(spot)
				side = -side
				along += 24.0
			else:
				along += 2.0


## Quatro fios com barriga entre dois postes, já com o desnível do chão.
func _wire(a: Vector2, b: Vector2) -> void:
	var middle := (a + b) * 0.5
	var cell := _cell(middle)
	if not _chunks.has(cell):
		return
	var base := _height(middle.x, middle.y)
	var side := (b - a).normalized().orthogonal()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var index := 0
	for wire: Vector3 in [Vector3(-0.98, 8.68, 1.1), Vector3(0.45, 8.68, 1.4), Vector3(0.98, 7.68, 1.0), Vector3(-0.45, 7.68, 1.7)]:
		var steps := 8
		for s in steps + 1:
			var t := float(s) / steps
			var flat := a.lerp(b, t) + side * wire.x - middle
			var y := lerpf(_height(a.x, a.y), _height(b.x, b.y), t) - base + wire.y - wire.z * 4.0 * t * (1.0 - t)
			for offset: Vector3 in [Vector3(0, 0.022, 0), Vector3(0, -0.022, 0), Vector3(side.x, 0, side.y) * 0.022, Vector3(side.x, 0, side.y) * -0.022]:
				tool.set_normal(Vector3.UP)
				tool.add_vertex(Vector3(flat.x, y, flat.y) + offset)
			if s > 0:
				for pair: int in [0, 2]:
					var p := index - 4 + pair
					var q := index + pair
					for k: int in [p, q, p + 1, p + 1, q, q + 1]:
						tool.add_index(k)
			index += 4
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = load(WIRE)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add(node, "fio", cell, middle, 0.0, 0.0)


# ------------------------------------------------------------------ outdoors e esquinas

func _billboards() -> void:
	for street in _streets:
		if street.id == "avenida_vila":
			continue
		var placed := 0
		var along: float = float(street.de) + _rng.randf_range(10, 24)
		while along < float(street.ate) - 6.0 and placed < 2:
			var side := 1.0 if placed % 2 == 0 else -1.0
			var near: float = float(street.meia) + _walk + 0.3
			var area := _rect(street, along - 0.9, along + 0.9, side * near, side * (near + 7.2))
			if EDGE.encloses(area) and not _on_road(area, _walk) and not _hits(area, _taken, 0.1):
				# De frente para quem vem pela rua.
				_put("outdoor", area.get_center(), (-PI * 0.5 if _is_x(street) else PI) + side * 0.12)
				_taken.append(area)
				placed += 1
				along += 60.0
			along += 1.5


## Esquinas: telefone, máquina de ração, trincheira — sempre em cima da calçada, fora da pista.
func _street_corners() -> void:
	for street in _streets:
		if street.id == "avenida_vila":
			continue
		var things := ["orelhao", "maquina_racao", "sacos_areia", "trafficbarrier_2", "orelhao", "firehydrant", "maquina_racao", "couch", "barrel"]
		var along: float = float(street.de) + 7.0
		var pick := _rng.randi() % things.size()
		while along < float(street.ate) - 4.0:
			var id: String = things[pick % things.size()]
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			var off: float = side * (float(street.meia) + (_walk - 0.65 if id != "firehydrant" else 0.5))
			var at := _at(street, along, off)
			var spot := Rect2(at - Vector2.ONE * 0.7, Vector2.ONE * 1.4)
			if not _on_road(spot, -0.2) and not _hits(spot, _solid_taken(), 0.0):
				_put(id, at, _face(street, side), _lift(at))
				_taken.append(spot)
				pick += 1
				along += _rng.randf_range(12, 20)
			else:
				along += 2.0


## Prova: nenhuma peça pode estar na faixa livre (a calçada de uma esquina não conta).
func _check_lanes() -> void:
	var blocked := 0
	for cell: Vector2i in _chunks:
		var all := _pieces(cell)
		for piece in (_groups[cell] as Node).get_children():
			all.append(piece as Node3D)
		for piece in all:
			var file := piece.scene_file_path.get_file().get_basename()
			if _nature(piece) or file.begins_with("calcada") or file.begins_with("floor_") or file in ["prop_manholecover", "prop_drain", "townsign"] or String(piece.name).begins_with("Fio"):
				continue
			for street in _streets:
				var area := _footprint(piece, cell)
				# Braço de poste passa por cima: conta só o pé.
				if file == "poste_de_luz":
					area = Rect2(Vector2(piece.position.x, piece.position.z) + Vector2(cell) * CHUNK, Vector2.ZERO).grow(0.2)
				if area.size != Vector2.ZERO and _rect(street, street.de + 1.0, street.ate - 1.0, -FREE + 0.1, FREE - 0.1).intersects(area):
					blocked += 1
					print("NA PISTA %s: %s (%s) em %s" % [street.id, piece.name, file, area.get_center()])
	print("FAIXA LIVRE: %d peças na pista" % blocked)


## Árvore, pedra e moita embaixo de rua, calçada ou prédio novo saem.
func _trim_nature() -> void:
	var built := _solid_taken()
	for cell: Vector2i in _chunks:
		for piece in _pieces(cell):
			if not _nature(piece) or String(piece.name).begins_with("god_"):
				continue
			var at := Rect2(Vector2(piece.position.x, piece.position.z) + Vector2(cell) * CHUNK, Vector2.ZERO)
			if _on_road(at.grow(0.4), _walk) or _hits(at, built, 0.9):
				piece.free()
				_count["mato tirado"] = int(_count.get("mato tirado", 0)) + 1
