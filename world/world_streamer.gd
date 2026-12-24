class_name WorldStreamer
extends Node3D
## Carrega em segundo plano os blocos do mapa em volta de cada jogador e descarrega os longe.
## - Host (ou offline): em volta de TODOS os jogadores, porque ele simula o mundo inteiro.
## - Cliente: só em volta dos jogadores desta máquina (o resto ele não precisa desenhar).
## Interiores (masmorras) carregam quando alguém está dentro deles.
##
## Buraco no mapa: lado de bloco sem vizinho ganha uma parede invisível alta ao carregar (em volta
## do continente quem fecha é o mar, coast.gd). Assim os blocos não guardam borda nenhuma, e o mapa cresce só criando blocos novos ao lado.
##
## Garantia: o bloco onde um jogador está fica pronto antes da física rodar nele.
## O primeiro carregamento e o destino de um teleporte são carregados na hora (load_now);
## os vizinhos chegam em segundo plano antes de alguém andar até eles.

## Classes novas pelo caminho (não pelo class_name): funciona mesmo com o editor ainda sem
## registrar as classes depois de um git pull.
const TerrainShape := preload("res://world/terrain.gd")
const Dresser := preload("res://world/nature_dresser.gd")

signal chunk_loaded(key: String)
signal chunk_unloaded(key: String)

## Blocos em volta de cada jogador que ficam carregados (1 = 3x3).
const LOAD_RADIUS := 1
## Só descarrega quando passa disso (folga para não carregar e descarregar na borda).
const UNLOAD_RADIUS := 2
const EDGE_WALL_HEIGHT := 6.0

@export var world_map: WorldMap

## Sem tela (servidor, testes) o Godot não aguenta duas threads criando malhas e cai de vez em
## quando (tools/bench/estresse_blocos.gd): lá os blocos carregam direto, um por quadro.
var _threaded := DisplayServer.get_name() != "headless"
var _loaded := {}   # chave -> Node3D
var _loading := {}  # chave -> caminho sendo carregado em segundo plano
var _ground_tasks := {}  # chave -> conta do relevo rodando em outra thread
## Bloco sendo montado aos poucos: {key, chunk, stage, nodes, next, job}. Um por vez; os outros já
## postos no mundo esperam em `_queue`.
var _build := {}
var _queue: Array[Dictionary] = []
## Blocos saindo: as peças vão embora aos poucos.
var _dying: Array[Node3D] = []
var _last_frame := -1

## Tempo (ms) por quadro para montar bloco: jogando, e com a tela de carregamento na frente.
const BUILD_MS := 3.5
const BUILD_MS_LOADING := 40.0
## Peças apagadas por quadro num bloco que sai.
const FREE_PER_FRAME := 10
## Jogador a menos disto (m) da borda de um bloco já lido: ele entra no mundo antes de enfeitar os outros.
const HURRY_AT := 24.0
const LoadingScreen := preload("res://ui/loading_screen.gd")

## O que cada etapa levou (ms), para o banco de medida (tools/bench/travada.gd); null = desligado.
var work_log: Variant = null


static func of(node: Node) -> WorldStreamer:
	return node.get_tree().get_first_node_in_group("world_streamer") if node.is_inside_tree() else null


## Saindo do mundo: espera as malhas simplificadas que ainda estão sendo feitas na thread.
func _exit_tree() -> void:
	if _build.has("job"):
		_build.job.cancelled = true
	for task: int in _ground_tasks.values():
		WorkerThreadPool.wait_for_task_completion(task)
	_ground_tasks.clear()
	StaticBatcher.wait_lods()


func _ready() -> void:
	add_to_group("world_streamer")


func loaded_keys() -> Array:
	return _loaded.keys()


func is_loaded(key: String) -> bool:
	return _loaded.has(key)


## Tem chão carregado embaixo de `position`?
func is_ready_at(position: Vector3) -> bool:
	return _loaded.has(_key_at(position))


func region_at(position: Vector3) -> RegionDef:
	return world_map.region_at(position) if world_map else null


## Carrega já (sem esperar) o que existe em volta de `position`. Usado no começo e antes
## de teleportar alguém para longe (entrada de masmorra).
func load_now(position: Vector3) -> void:
	for key in _wanted_around(position, 0):
		_load_sync(key)
	for key in _wanted_around(position, LOAD_RADIUS):
		_request(key)


func _physics_process(_delta: float) -> void:
	if world_map == null:
		return
	var anchors := _anchors()
	var wanted := {}
	for anchor in anchors:
		for key in _wanted_around(anchor, LOAD_RADIUS):
			wanted[key] = true
		# O bloco onde o jogador está não pode esperar o segundo plano.
		_load_sync(_key_at(anchor))
	for key: String in wanted:
		_request(key)
	_finish_loads()
	if anchors.is_empty():
		return
	for key: String in _loaded.keys():
		if not _within(key, anchors, UNLOAD_RADIUS):
			_unload(key)


func _anchors() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for player: Player in get_tree().get_nodes_in_group("players"):
		if multiplayer.is_server() or player.is_local():
			result.append(player.global_position)
	return result


## Chaves: "x,z" para blocos do mapa de fora, "i:<id>" para interiores.
func _key_at(position: Vector3) -> String:
	var interior := world_map.interior_at(position)
	if interior:
		return "i:" + interior
	var c := world_map.chunk_at(position)
	return "%d,%d" % [c.x, c.y]


func _wanted_around(position: Vector3, radius: int) -> Array[String]:
	var keys: Array[String] = []
	var interior := world_map.interior_at(position)
	if interior:
		keys.append("i:" + interior)
		return keys
	var center := world_map.chunk_at(position)
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			var coords := center + Vector2i(dx, dz)
			if world_map.chunks.has(coords):
				keys.append("%d,%d" % [coords.x, coords.y])
	return keys


func _within(key: String, anchors: Array[Vector3], radius: int) -> bool:
	for anchor in anchors:
		if key.begins_with("i:"):
			if _key_at(anchor) == key:
				return true
			continue
		var parts := key.split(",")
		var coords := Vector2i(int(parts[0]), int(parts[1]))
		if world_map.interior_at(anchor) == "":
			var d := (coords - world_map.chunk_at(anchor)).abs()
			if maxi(d.x, d.y) <= radius:
				return true
	return false


func _path_and_origin(key: String) -> Array:
	if key.begins_with("i:"):
		var info: Dictionary = world_map.interiors.get(key.substr(2), {})
		return [info.get("path", ""), info.get("origin", Vector3.ZERO)]
	var parts := key.split(",")
	var coords := Vector2i(int(parts[0]), int(parts[1]))
	return [world_map.chunks.get(coords, ""), world_map.chunk_origin(coords)]


func _request(key: String) -> void:
	if _loaded.has(key) or _loading.has(key):
		return
	var path: String = _path_and_origin(key)[0]
	if path.is_empty():
		return
	if _threaded:
		ResourceLoader.load_threaded_request(path)
		if not key.begins_with("i:"):
			_ground_tasks[key] = TerrainShape.prepare(_path_and_origin(key)[1])
	_loading[key] = path


## Ainda tem bloco chegando ou sendo montado (a tela de carregamento espera).
func is_busy() -> bool:
	return not _loading.is_empty() or not _build.is_empty() or not _queue.is_empty()


## A conta do relevo deste bloco já terminou? `wait` = espera por ela.
func _ground_ready(key: String, wait: bool) -> bool:
	if not _ground_tasks.has(key):
		return true
	if not wait and not WorkerThreadPool.is_task_completed(_ground_tasks[key]):
		return false
	WorkerThreadPool.wait_for_task_completion(_ground_tasks[key])
	_ground_tasks.erase(key)
	return true


func _finish_loads() -> void:
	if not _threaded:
		for key: String in _loading.keys():
			_load_sync(key)
			return
		return
	# Uma fatia por quadro desenhado (com o jogo lento, a física roda várias vezes no mesmo quadro).
	if Engine.get_process_frames() == _last_frame:
		return
	_last_frame = Engine.get_process_frames()
	_next_build()
	var ready_key := _nearest_ready()
	# Alguém chegando na borda de um bloco que ainda não está no mundo: ele passa na frente.
	if not _build.is_empty() and (ready_key.is_empty() or _edge_distance(ready_key) > HURRY_AT):
		_advance(Time.get_ticks_usec() + int((BUILD_MS_LOADING if LoadingScreen.is_active() else BUILD_MS) * 1000.0))
		return
	if not ready_key.is_empty():
		_place(ready_key, ResourceLoader.load_threaded_get(_loading[ready_key]))
		_loading.erase(ready_key)
		return
	# Sem bloco para montar agora: aproveita para apagar os que saíram.
	if not _dying.is_empty():
		_free_some()


## O bloco já lido do disco que está mais perto de um jogador ("" = nenhum pronto).
func _nearest_ready() -> String:
	var best := ""
	for key: String in _loading.keys():
		var status := ResourceLoader.load_threaded_get_status(_loading[key])
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			if _ground_ready(key, false) and (best.is_empty() or _edge_distance(key) < _edge_distance(best)):
				best = key
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_error("Bloco do mundo não carregou: %s" % _loading[key])
			_loading.erase(key)
	return best


## Distância (m) do jogador mais próximo até a borda do bloco.
func _edge_distance(key: String) -> float:
	var origin: Vector3 = _path_and_origin(key)[1]
	var area := Rect2(origin.x, origin.z, world_map.chunk_size, world_map.chunk_size)
	var nearest := INF
	for anchor in _anchors():
		var at := Vector2(anchor.x, anchor.z)
		nearest = minf(nearest, at.distance_to(at.clamp(area.position, area.end)))
	return nearest


## Bloco na hora: o primeiro, o destino de um teleporte e tudo quando não há tela.
func _load_sync(key: String) -> void:
	if _loaded.has(key):
		return
	var info := _path_and_origin(key)
	if info[0] == "":
		return
	if _loading.has(key) and _threaded:
		# Já pedido em segundo plano: espera terminar (load_threaded_get bloqueia até ficar pronto).
		_ground_ready(key, true)
		_spawn(key, ResourceLoader.load_threaded_get(_loading[key]))
		_loading.erase(key)
	else:
		_loading.erase(key)
		_spawn(key, load(info[0]))


func _spawn(key: String, scene: PackedScene) -> void:
	_place(key, scene)
	# Jogando, só o que precisa para pisar nele; o enfeite e a junção vêm nas fatias, como nos outros.
	if not _threaded or LoadingScreen.is_active():
		_finish_build()


## Termina já o bloco que está sendo montado.
func _finish_build() -> void:
	_next_build()
	while not _build.is_empty():
		if _build.stage == 3 and _build.has("job"):
			_build.job.run_now()
		_advance(9223372036854775807)
		_next_build()


## Põe o bloco no mundo (chão, paredes e gente): daqui já dá para pisar nele. O resto (enfeite e
## junção das malhas) vem nas fatias de `_advance`.
func _place(key: String, scene: PackedScene) -> void:
	if scene == null or _loaded.has(key):
		return
	# Voltou antes de acabar de sair: o antigo vai embora agora (não pode haver dois do mesmo baú).
	for old: Node3D in _dying.duplicate():
		if old.position.is_equal_approx(_path_and_origin(key)[1]):
			_dying.erase(old)
			old.queue_free()
	var start := Time.get_ticks_usec()
	var chunk := scene.instantiate() as Node3D
	chunk.name = "Chunk_" + key.replace(",", "_").replace(":", "_")
	# Posição antes de entrar na cena: o que nasce no bloco já nasce no lugar certo.
	chunk.position = _path_and_origin(key)[1]
	# Relevo do chão e peças descidas até ele (antes das edições do mundo, que já vêm na altura certa).
	FadeOccluder.equip(chunk)
	_log("instanciar", start)
	start = Time.get_ticks_usec()
	TerrainShape.shape_chunk(chunk)
	_log("relevo", start)
	start = Time.get_ticks_usec()
	if not key.begins_with("i:"):
		_add_edge_walls(chunk, key)
	add_child(chunk)
	_loaded[key] = chunk
	_log("entrar na cena", start)
	for entry: Dictionary in NetService.edits_for(key):
		WorldEdits.spawn(chunk, entry)
	_queue.append({"key": key, "chunk": chunk, "stage": 0, "nodes": [], "next": 0})
	_next_build()


func _next_build() -> void:
	while _build.is_empty() and not _queue.is_empty():
		var waiting: Dictionary = _queue.pop_front()
		if is_instance_valid(waiting.chunk) and _loaded.get(waiting.key) == waiting.chunk:
			_build = waiting


## Continua a montagem do bloco até o relógio `until`: navegação, enfeite e junção das malhas.
func _advance(until: int) -> void:
	var chunk := _build.chunk as Node3D
	while not _build.is_empty():
		var start := Time.get_ticks_usec()
		var stage: int = _build.stage
		match stage:
			0:
				bake_navigation(chunk)
				_build.stage = 1
			1:
				_build.nodes = chunk.find_children("*", "Node3D", true, false)
				_build.stage = 2
			2:
				while _build.next < _build.nodes.size() and Time.get_ticks_usec() < until:
					var node: Variant = _build.nodes[_build.next]
					_build.next += 1
					if is_instance_valid(node):
						Dresser.dress_node(node)
				if _build.next >= _build.nodes.size():
					_build.nodes = []
					_build.stage = 3
			3:
				if batch_static and not _build.has("job"):
					_build.job = StaticBatcher.job(chunk, reaction_targets())
				if not batch_static or chunk.has_meta(StaticBatcher.META) or _build.job.work(until):
					var key: String = _build.key
					_build = {}
					chunk_loaded.emit(key)
				elif until != 9223372036854775807:
					_log("etapa 3", start)
					return
				else:
					_build.job.run_now()
		_log("etapa %d" % stage, start)
		if Time.get_ticks_usec() >= until:
			return


func _log(title: String, start: int) -> void:
	if work_log is Array:
		(work_log as Array).append([Engine.get_process_frames(), title, (Time.get_ticks_usec() - start) / 1000.0])


## Junta a decoração parada dos blocos em poucas malhas (StaticBatcher). O editor de mapa do
## dono (/editar) desliga enquanto está aberto, para mexer nas peças.
var batch_static := true


func set_batching(enabled: bool) -> void:
	batch_static = enabled
	_finish_build()
	for chunk in _loaded.values():
		if not is_instance_valid(chunk):
			continue
		if enabled:
			StaticBatcher.batch(chunk, reaction_targets())
		else:
			StaticBatcher.unbatch(chunk)


## Nomes de peças que as missões fazem sumir/aparecer: não entram na junção.
static func reaction_targets() -> Dictionary:
	var names := {}
	for quest: QuestDef in Quests.defs().values():
		for objective: QuestObjective in quest.objectives:
			if objective and objective.reaction != "nenhuma" and not objective.reaction_target.is_empty():
				names[objective.reaction_target] = true
	return names


## Navegação das criaturas: calculada aqui, ao carregar o bloco (a leitura das peças é rápida;
## o cálculo roda em outra thread). Assim o mapa não guarda a malha (sem a "película" azul no
## editor) e o que for colocado no jogo (modo construtor) entra é só recalcular.
## `force`: recalcula mesmo se já tiver (mudou alguma peça).
static func bake_navigation(chunk: Node, force := false) -> void:
	var nav := chunk.get_node_or_null("Navigation") as NavigationRegion3D
	if nav == null or nav.navigation_mesh == null or nav.has_meta("baking"):
		return
	if not force and nav.navigation_mesh.get_polygon_count() > 0:
		return
	nav.set_meta("baking", true)
	var nav_mesh := nav.navigation_mesh
	# Referência fraca: o bloco pode descarregar antes do cálculo terminar.
	var nav_ref: WeakRef = weakref(nav)
	NavigationServer3D.bake_from_source_geometry_data_async(nav_mesh, navigation_source(nav), func() -> void:
		var region: NavigationRegion3D = nav_ref.get_ref()
		if region:
			region.remove_meta("baking")
			region.set_deferred("navigation_mesh", nav_mesh))


## Calcula na hora, na mesma thread (editor de mapa e testes).
static func bake_navigation_now(nav: NavigationRegion3D) -> int:
	NavigationServer3D.bake_from_source_geometry_data(nav.navigation_mesh, navigation_source(nav))
	return nav.navigation_mesh.get_polygon_count()


## O que bloqueia as criaturas: só as colisões do mundo (bem mais rápido que ler as malhas, que
## teriam de voltar da placa de vídeo; telhado e enfeites atravessáveis ficam de fora) mais as
## paredes pintadas na grade, que o Godot não entrega como colisão para a navegação.
static func navigation_source(nav: NavigationRegion3D) -> NavigationMeshSourceGeometryData3D:
	var nav_mesh := nav.navigation_mesh
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	# Criaturas sobem degrau de piso/calçada/laje como os heróis (Enemy/Player.STEP_HEIGHT).
	nav_mesh.agent_max_climb = maxf(nav_mesh.agent_max_climb, 0.5)
	nav_mesh.geometry_collision_mask = GameConfig.LAYER_WORLD
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav_mesh, source, nav)
	var to_nav := nav.global_transform.affine_inverse()
	for grid: GridMap in nav.find_children("*", "GridMap", true, false):
		if grid.mesh_library == null:
			continue
		var faces_of := {}
		for cell in grid.get_used_cells():
			var item := grid.get_cell_item(cell)
			if not faces_of.has(item):
				faces_of[item] = _item_faces(grid.mesh_library, item)
			if faces_of[item].is_empty():
				continue
			var cell_xform := Transform3D(grid.get_cell_item_basis(cell), grid.map_to_local(cell))
			source.add_faces(faces_of[item], to_nav * grid.global_transform * cell_xform)
	return source


static func _item_faces(library: MeshLibrary, item: int) -> PackedVector3Array:
	var faces := PackedVector3Array()
	var shapes := library.get_item_shapes(item)
	for i in range(0, shapes.size() - 1, 2):
		var shape := shapes[i] as Shape3D
		if shape == null:
			continue
		var xform: Transform3D = shapes[i + 1]
		for v in shape.get_debug_mesh().get_faces():
			faces.append(xform * v)
	return faces


func _add_edge_walls(chunk: Node3D, key: String) -> void:
	var parts := key.split(",")
	var coords := Vector2i(int(parts[0]), int(parts[1]))
	var size := world_map.chunk_size
	var sides := {
		Vector2i(-1, 0): [Vector3(-0.5, 0, size / 2), Vector3(1, 0, size)],
		Vector2i(1, 0): [Vector3(size + 0.5, 0, size / 2), Vector3(1, 0, size)],
		Vector2i(0, -1): [Vector3(size / 2, 0, -0.5), Vector3(size, 0, 1)],
		Vector2i(0, 1): [Vector3(size / 2, 0, size + 0.5), Vector3(size, 0, 1)],
	}
	for side: Vector2i in sides:
		# Do lado de fora do continente quem segura é o mar (coast.gd); a parede é para buraco no mapa.
		if world_map.chunks.has(coords + side) or not world_map.land().has_point((Vector2(coords + side) + Vector2(0.5, 0.5)) * size):
			continue
		var shape := BoxShape3D.new()
		shape.size = sides[side][1] + Vector3(0, EDGE_WALL_HEIGHT, 0)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		var wall := StaticBody3D.new()
		wall.name = "MapEdge_%d_%d" % [side.x, side.y]
		wall.position = sides[side][0] + Vector3(0, EDGE_WALL_HEIGHT / 2, 0)
		wall.add_child(collision)
		chunk.add_child(wall)


## Peça do modo construtor: entra no bloco se ele estiver carregado (senão, entra quando carregar).
func apply_edit(entry: Dictionary) -> void:
	var chunk: Node3D = _loaded.get(String(entry.get("key", "")))
	if chunk and WorldEdits.spawn(chunk, entry):
		bake_navigation(chunk, true)


func remove_edit(id: String) -> void:
	for chunk: Node3D in _loaded.values():
		var node := WorldEdits.parent_in(chunk).get_node_or_null(NodePath(id))
		if node:
			node.queue_free()
			bake_navigation.call_deferred(chunk, true)


## Bloco (carregado) que contém o ponto, e a chave dele. [null, ""] se não estiver carregado.
func chunk_at(position: Vector3) -> Array:
	var key := _key_at(position)
	return [_loaded.get(key), key]


## Chave de um bloco carregado ("" se não for um bloco daqui).
func key_of(chunk: Node) -> String:
	for key: String in _loaded:
		if _loaded[key] == chunk:
			return key
	return ""


## Arquivo da cena do bloco.
func scene_path_of(key: String) -> String:
	return _path_and_origin(key)[0]


func _unload(key: String) -> void:
	var chunk: Node3D = _loaded[key]
	if _build.get("key", "") == key:
		if _build.has("job"):
			_build.job.cancelled = true
		_build = {}
	_loaded.erase(key)
	if _threaded:
		chunk.name = "Saindo_" + chunk.name
		chunk.visible = false
		chunk.process_mode = Node.PROCESS_MODE_DISABLED
		_dying.append(chunk)
	else:
		chunk.queue_free()
	chunk_unloaded.emit(key)


## Apaga umas peças do bloco que está saindo (o bloco inteiro de uma vez engasga).
func _free_some() -> void:
	var start := Time.get_ticks_usec()
	var chunk: Node3D = _dying[0]
	var left := FREE_PER_FRAME
	var parents: Array[Node] = [chunk]
	for child in chunk.get_children():
		parents.append(child)
		if child.name == "Navigation":
			parents.append_array(child.get_children())
	for i in range(parents.size() - 1, -1, -1):
		for piece in parents[i].get_children():
			if left <= 0:
				_log("apagar", start)
				return
			if parents.has(piece):
				continue
			piece.queue_free()
			left -= 1
	_dying.pop_front()
	chunk.queue_free()
	_log("apagar", start)
