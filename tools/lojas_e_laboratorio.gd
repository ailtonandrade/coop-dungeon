extends SceneTree
## Põe no mapa as lojas dos NPCs, estica o continente para o leste (blocos 3 e 4) e leva o
## Laboratório 4 para o fim da estrada, com as pistas do caminho. Rodar de novo refaz só o que é dele
## (grupos "Navigation/Lojas" e "Navigation/Laboratorio", "Lab4_Coisas", "Caminho_Lab4").
## Uso: godot --headless --path . -s tools/lojas_e_laboratorio.gd   (depois de construcoes.gd; em
## seguida: python tools/escultor/chao.py plano  e  tools/cidade.gd)

const MAP := "res://world/test_world.tres"
const BUILT := "res://world/prefabs/construcoes/"
const CHUNK := 64.0
const EAST := [Vector2i(3, -1), Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(4, -1), Vector2i(4, 0), Vector2i(4, 1), Vector2i(4, 2)]
## Meio do pátio e do prédio do laboratório (mundo).
const YARD := Vector3(288, 0, 96)
const LAB := Vector3(288, 0, 90)

var _tools: Script
var _chunks := {}
var _map: Resource
var _homes := {}


func _initialize() -> void:
	_tools = load("res://addons/map_editor/map_tools.gd")
	_map = load(MAP)
	_region("contencao", "Zona de Contenção", 4, Color(0.55, 0.9, 1.0), PackedColorArray([Color(0.26, 0.27, 0.27), Color(0.34, 0.34, 0.33)]))
	for cell: Vector2i in EAST:
		var region := "contencao" if cell.y >= 1 else "colinas"
		if not _map.chunks.has(cell):
			_tools.create_chunk(_map, MAP, cell, region, root)
		_map.chunk_regions[cell] = region
	ResourceSaver.save(_map, MAP)
	for cell: Vector2i in _map.chunks:
		_chunks[cell] = _tools.open_scene(_map.chunks[cell])
	_shops()
	_old_lab()
	_laboratory()
	_road()
	for cell: Vector2i in _chunks:
		var err: Error = _tools.save_scene(_chunks[cell], _map.chunks[cell], null)
		if err != OK:
			push_error("Não salvou %s" % _map.chunks[cell])
	print("LOJAS E LABORATORIO prontos")
	quit()


func _region(id: String, title: String, danger: int, color: Color, ground: PackedColorArray) -> void:
	for region: Resource in _map.regions:
		if region.id == id:
			return
	var region: Resource = (load("res://world/region_def.gd") as GDScript).new()
	region.id = id
	region.display_name = title
	region.danger = danger
	region.color = color
	region.ground_colors = ground
	_map.regions.append(region)


# ------------------------------------------------------------------ peças

func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CHUNK), floori(at.z / CHUNK))


func _drop(cell: Vector2i, path: String) -> void:
	var node := (_chunks[cell] as Node).get_node_or_null(path)
	if node:
		node.get_parent().remove_child(node)
		node.free()


## Grupo do bloco, vazio na primeira vez que é pedido nesta rodada.
func _home(cell: Vector2i, path: String) -> Node:
	var key := "%s %s" % [cell, path]
	if _homes.has(key):
		return _homes[key]
	_drop(cell, path)
	var group := Node3D.new()
	group.name = path.get_file()
	var chunk: Node = _chunks[cell]
	var parent: Node = chunk if path.get_base_dir().is_empty() else chunk.get_node(path.get_base_dir())
	parent.add_child(group)
	group.owner = chunk
	_homes[key] = group
	return group


func _set_at(node: Node3D, at: Vector3, turn := 0.0) -> void:
	var cell := _cell(at)
	node.transform = Transform3D(Basis(Vector3.UP, turn), at - Vector3(cell.x, 0, cell.y) * CHUNK)


func _put(path: String, group: String, title: String, at: Vector3, turn := 0.0, options := {}) -> Node3D:
	var node := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	return _own(node, group, title, at, turn, options)


func _script(path: String, base: Node3D, group: String, title: String, at: Vector3, turn := 0.0, options := {}) -> Node3D:
	base.set_script(load(path))
	return _own(base, group, title, at, turn, options)


func _own(node: Node3D, group: String, title: String, at: Vector3, turn: float, options: Dictionary) -> Node3D:
	var cell := _cell(at)
	node.name = title
	for key: String in options:
		node.set(key, options[key])
	_set_at(node, at, turn)
	_home(cell, group).add_child(node, true)
	node.owner = _chunks[cell]
	return node


func _spawn(group: String, title: String, at: Vector3, kinds: Array, count: int, power: int, options := {}) -> void:
	var all := {"kinds": PackedInt32Array(kinds), "count": count, "power": power, "respawn_time": 60.0}
	all.merge(options, true)
	_script("res://world/creature_spawner.gd", Marker3D.new(), group, title, at, 0.0, all)


# ------------------------------------------------------------------ lojas

func _shops() -> void:
	var home := Vector2i(0, 0)
	for path in ["Navigation/House_14_14", "Navigation/House_50_50", "Neon/Letreiro_Cofre", "Neon/Letreiro_Oficina", "Neon/Letreiro_Mercado",
			"Neon/Letreiro_Mods", "Capricho/Banca_Mercado", "Capricho/Banca_Mods", "Capricho/Ar_Cofre", "Capricho/Ar_Oficina"]:
		_drop(home, path)
	for path in ["Navigation/Tree_6_18", "Navigation/Cenario/CasaPequena_101", "Navigation/Cenario/Cinderblock_162"]:
		_drop(Vector2i(1, 0), path)
	for path in ["Navigation/Cenario/CasaPequena_70", "Navigation/Cenario/PalletBroken_76"]:
		_drop(Vector2i(-1, 0), path)
	_shop("loja_cofre", Vector3(14, 0, 14), Vector2i(0, 0), "Npc_Sr_Gouveia")
	_shop("loja_oficina", Vector3(50, 0, 50), Vector2i(0, 0), "Npc_Brando", 0.9)
	_shop("loja_sucata", Vector3(70, 0, 14), Vector2i(0, 0), "Npc_Dona_Alda", 0.2, -2.1)
	_shop("loja_chips", Vector3(-14, 0, 26), Vector2i(0, 0), "Npc_Mestre_Ivo", 0.9, -2.1)
	# Quem rondava o quintal da loja de chips vai para mais longe.
	var pack := (_chunks[Vector2i(-1, 0)] as Node).get_node_or_null("Spawner_1") as Node3D
	if pack:
		pack.position = Vector3(20, 0, 12)


func _shop(id: String, at: Vector3, from: Vector2i, npc_name: String, counter := 0.0, behind := -1.7) -> void:
	_put(BUILT + id + ".tscn", "Navigation/Lojas", id.to_pascal_case(), at)
	var cell := _cell(at)
	var npc: Node3D = null
	for where: Vector2i in _chunks:
		npc = (_chunks[where] as Node).get_node_or_null(npc_name) as Node3D
		if npc:
			from = where
			break
	if npc == null:
		push_error("Sem o NPC " + npc_name)
		return
	if from != cell:
		# Muda de bloco com os ajustes dele (nome, serviço, corpo).
		var fresh := npc.duplicate() as Node3D
		npc.get_parent().remove_child(npc)
		npc.free()
		npc = fresh
		(_chunks[cell] as Node).add_child(npc)
		npc.owner = _chunks[cell]
	_set_at(npc, at + Vector3(counter, 0, behind))


# ------------------------------------------------------------------ laboratório

## O prédio velho foi demolido: sobrou entulho, a placa e o ofício dizendo para onde levaram tudo.
func _old_lab() -> void:
	var cell := Vector2i(2, 2)
	for path in ["Navigation/Laboratorio4", "Lab4_Coisas"]:
		_drop(cell, path)
	var group := "Navigation/LabDemolido"
	var at := Vector3(152, 0, 169)
	_put("res://world/prefabs/cidade/predio_rasgado.tscn", group, "Predio", at + Vector3(4, 0, 5), PI)
	_put("res://world/prefabs/cidade/entulho.tscn", group, "Entulho1", at + Vector3(-7, -0.05, 1), 0.4)
	_put("res://world/prefabs/cidade/entulho.tscn", group, "Entulho2", at + Vector3(-8, -0.05, 8), 2.1)
	_put("res://world/prefabs/zombie/vehicle_truck.tscn", group, "Caminhao", at + Vector3(-13, 0, -2.4), 1.2)
	_put("res://world/prefabs/fogo/tambor_de_fogo.tscn", group, "Tambor", at + Vector3(-4.6, 0, -4.2))
	_put("res://world/prefabs/placa_estrada.tscn", group, "PlacaDemolido", at + Vector3(-2.2, 0, -6.2), PI,
			{"text": "LABORATÓRIO AUXILIAR 4\nDEMOLIDO · TRANSFERIDO", "arrow": "nenhuma", "style": "aviso", "size": Vector2(3.6, 1.2)})
	_note("OficioTransferencia", at + Vector3(-3.4, 0, -5.6), "ordem_transferencia", "placa", PI)
	_area("lab_antigo", at + Vector3(-1, 0, -5), 7.0)


func _laboratory() -> void:
	var yard := "Navigation/Laboratorio"
	_put(BUILT + "laboratorio_4.tscn", yard, "Predio", LAB)
	_put(BUILT + "muro_lab4.tscn", yard, "Muro", YARD)
	_put(BUILT + "antena_lab4.tscn", yard, "Antena", YARD + Vector3(-21.5, 0, -20.5))
	var group := "Lab4_Coisas"
	var gate := "res://world/lore/lore_gate.gd"
	_script(gate, StaticBody3D.new(), group, "PortaoLab4", LAB + Vector3(0, 0, 12.85), 0.0,
			{"lock": "codigo", "code": "70-R-ALFA-9", "unlock_fact": "lab4_portao", "size": Vector2(2.6, 2.7)})
	_script(gate, StaticBody3D.new(), group, "PortaoServidor", LAB + Vector3(7.0, 0, -5.0), -PI * 0.5,
			{"lock": "invasao", "unlock_fact": "lab4_servidor", "size": Vector2(2.0, 2.5)})
	_note("TerminalRafael", LAB + Vector3(-13.4, 0, 7.2), "log_rafael", "terminal", 0.0, group)
	_note("FichaTanques", LAB + Vector3(-5.0, 0, -0.2), "ficha_tanques", "terminal", 0.0, group)
	_note("RegistroServidor", LAB + Vector3(11.4, 0, -10.2), "registro_lab4", "terminal", 0.0, group)
	# O prêmio da missão: equipamento que só existe aqui (e raro nas criaturas).
	var prizes: Array[ContainerItem] = []
	for id: String in ["capacete_de_assalto", "mochila_contencao"]:
		var prize := ContainerItem.new()
		prize.item_id = id
		prize.rarity = "rare"
		prizes.append(prize)
	_put("res://world/prefabs/bau_de_saque.tscn", group, "BauServidor", LAB + Vector3(15.4, 0, -0.4), -PI * 0.5,
			{"container_id": "lab4_bau_servidor", "contents": prizes})
	var guard := {"respawn_time": 240.0, "spread": 2.0, "aggro_radius": 9.0, "leash_radius": 14.0}
	_spawn(group, "AndroidesSalao", LAB + Vector3(-3.0, 0, -7.5), [3, 3], 3, 8, guard)
	_spawn(group, "AndroidesFundo", LAB + Vector3(-12.5, 0, -7.5), [3, 2], 2, 8, guard)
	_spawn(group, "AndroidesCorredor", LAB + Vector3(9.0, 0, 4.2), [3], 2, 8, guard.merged({"spread": 1.2}, true))
	_spawn(group, "AndroideServidor", LAB + Vector3(12.0, 0, -6.0), [3], 1, 9, guard)
	_spawn(group, "Patio", YARD + Vector3(-7.0, 0, 17.0), [2, 2, 3], 4, 7, {"respawn_time": 120.0, "leash_radius": 18.0})
	_area("portao_lab4", LAB + Vector3(0, 0, 17.0), 5.0)
	_area("salao_lab4", LAB + Vector3(-5.0, 0, -2.0), 4.0)


func _note(title: String, at: Vector3, document: String, look: String, turn := 0.0, group := "Caminho_Lab4") -> void:
	_script("res://world/lore/lore_note.gd", Node3D.new(), group, title, at, turn, {"document_id": document, "look": look})


func _area(id: String, at: Vector3, radius: float) -> void:
	_put("res://world/prefabs/missoes/area_de_missao.tscn", "Caminho_Lab4", id.to_pascal_case(), at, 0.0, {"area_id": id, "radius": radius})


# ------------------------------------------------------------------ caminho

## Da vila até o portão: placas em cada virada, o bloqueio da Sinapse no meio e o comboio parado.
func _road() -> void:
	_area("casa_da_helena", Vector3(12.0, 0, 48.6), 4.0)
	var signs := "Navigation/Placas"
	# [posição, giro (frente da placa), texto, seta]. Quem vai para leste lê placa virada para oeste.
	var west := -PI * 0.5
	for spot: Array in [
		[Vector3(74, 0, 46.6), west, "ZONA DE CONTENÇÃO\nLAB 4", "frente"],
		[Vector3(109, 0, 46.6), west, "LAB 4", "direita"],
		[Vector3(112.4, 0, 90), PI, "LAB 4", "frente"],
		[Vector3(112.4, 0, 143), PI, "LAB 4", "esquerda"],
		[Vector3(178, 0, 146.4), west, "LAB 4\nSINAPSE · BIOENERGIA", "frente"],
		[Vector3(278, 0, 146.4), west, "LAB 4", "esquerda"],
	]:
		_put("res://world/prefabs/placa_estrada.tscn", signs, "Placa", spot[0], spot[1], {"text": spot[2], "arrow": spot[3]})
	_put("res://world/prefabs/placa_estrada.tscn", signs, "PlacaAviso", Vector3(200, 0, 146.4), west,
			{"text": "ACESSO PROIBIDO\nPERÍMETRO AUTÔNOMO", "arrow": "nenhuma", "style": "aviso", "size": Vector2(3.4, 1.2)})
	# Bloqueio na encruzilhada: barreiras na beirada, a faixa do meio fica livre.
	var post := "Navigation/Bloqueio"
	var x := 206.0
	for z: float in [148.4, 156.6]:
		_put("res://world/prefabs/zombie/trafficbarrier_1.tscn", post, "Barreira", Vector3(x, 0, z), PI * 0.5)
		_put("res://world/prefabs/cidade/sacos_areia.tscn", post, "Sacos", Vector3(x + 2.6, 0, z), PI * 0.5)
	_put("res://world/prefabs/zombie/vehicle_truck_armored.tscn", post, "Blindado", Vector3(x + 2.0, 0, 162.6), 1.35)
	_put("res://world/prefabs/fogo/tambor_de_fogo.tscn", post, "Tambor", Vector3(x - 2.4, 0, 145.8))
	_note("OrdemPerimetro", Vector3(x - 1.6, 0, 159.6), "ordem_perimetro", "placa", west)
	_area("bloqueio_sinapse", Vector3(x, 0, 152.5), 7.0)
	_spawn("Caminho_Lab4", "SaqueadoresBloqueio", Vector3(x + 14.0, 0, 163.0), [0, 1, 1], 4, 6)
	_spawn("Caminho_Lab4", "PerdidosEstrada", Vector3(248, 0, 160.0), [2, 2], 4, 7)
	_spawn("Caminho_Lab4", "PatrulhaAcesso", Vector3(278, 0, 134.0), [3], 2, 7, {"respawn_time": 120.0})
	# O resto do leste: gente ruim longe da estrada e o que saquear.
	_spawn("Caminho_Lab4", "LixaoLeste", Vector3(232, 0, 12.0), [0, 0, 1], 5, 6)
	_spawn("Caminho_Lab4", "LixaoNorte", Vector3(282, 0, -28.0), [2, 0, 1], 5, 7)
	_spawn("Caminho_Lab4", "FundosLeste", Vector3(240, 0, 96.0), [2, 2, 1], 4, 7)
	for spot: Vector3 in [Vector3(236, 0, 8), Vector3(286, 0, -32), Vector3(243, 0, 92), Vector3(300, 0, 172)]:
		_put("res://world/prefabs/bau_de_saque.tscn", "Navigation/Achados", "Bau", spot, 0.4,
				{"container_id": "leste_%d_%d" % [int(spot.x), int(spot.z)]})
