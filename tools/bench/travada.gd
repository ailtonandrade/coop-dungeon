extends "res://tools/bench/bench.gd"
## Anda pelo mapa inteiro na velocidade da corrida e mede cada quadro: onde o jogo engasga quando a
## pessoa entra numa área nova. Depois monta um bloco parte por parte e diz quanto cada uma custa.
## Rodar com janela, SEM --fixed-fps: Godot --path . -s tools/bench/run.gd -- travada qualidade=minima

## Caminho (x, z): vila, avenida para o leste, pátio dos contêineres, volta pelo norte.
const PATH := [Vector2(32, 40.5), Vector2(300, 40.5), Vector2(300, 150), Vector2(110, 150), Vector2(110, -40), Vector2(-40, -40)]
const SPEED := 14.0
const Dresser := preload("res://world/nature_dresser.gd")
const TerrainShape := preload("res://world/terrain.gd")

var _times: Array[float] = []
var _worst: Array = []
var _last := 0
var _going := false
var _phase := 0
var _streamer: WorldStreamer


func _ready() -> void:
	super()
	_streamer = WorldStreamer.of(self)
	hero.set_physics_process(false)
	hero.global_position = Vector3(PATH[0].x, 0.3, PATH[0].y)
	await get_tree().create_timer(6.0).timeout
	print("TRAVADA parado: %.1f ms por quadro" % (1000.0 / maxf(Performance.get_monitor(Performance.TIME_FPS), 1.0)))
	_streamer.work_log = []
	# Onde o quadro gasta: física (todos os passos), scripts/animação, desenho (CPU), espera da placa.
	var mark := func(title: String) -> void:
		var now := Time.get_ticks_usec()
		(_streamer.work_log as Array).append([Engine.get_process_frames(), "| até " + title, (now - _phase) / 1000.0])
		_phase = now
	get_tree().physics_frame.connect(mark.bind("motor de física"))
	for edge: Array in [["entrar nos scripts", -9999], ["scripts de física", 9999]]:
		var stone: Node = (load("res://tools/bench/marco.gd") as GDScript).new()
		stone.set("mark", mark)
		stone.set("title", edge[0])
		stone.process_physics_priority = edge[1]
		get_tree().root.add_child(stone)
	get_tree().process_frame.connect(mark.bind("scripts"))
	RenderingServer.frame_pre_draw.connect(mark.bind("desenhar"))
	RenderingServer.frame_post_draw.connect(mark.bind("desenhado"))
	if options.has("semjuntar"):
		_streamer.batch_static = false
	if options.has("semgente"):
		get_tree().node_added.connect(func(node: Node) -> void:
			if node is CreatureSpawner:
				node.set("_owed", 0))
	_going = true
	_last = Time.get_ticks_usec()
	for i in range(1, 2 if options.has("curto") else PATH.size()):
		var from: Vector2 = PATH[i - 1]
		var to: Vector2 = PATH[i]
		var way := (to - from).normalized()
		get_viewport().get_camera_3d().set("_yaw", atan2(-way.x, -way.y))
		var gone := 0.0
		while gone < from.distance_to(to):
			await get_tree().process_frame
			gone += SPEED * minf(get_process_delta_time(), 0.1)
			var at := from + way * gone
			hero.global_position = Vector3(at.x, TerrainShape.height(at.x, at.y) + 0.1, at.y)
	_going = false
	_report()
	if options.has("partes"):
		_parts()
	get_tree().quit()


func step() -> void:
	if not _going:
		return
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	_last = now
	_times.append(ms)
	_worst.append([ms, hero.global_position, _streamer.loaded_keys().size(), Engine.get_process_frames(), get_tree().get_node_count(), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), get_tree().get_nodes_in_group("enemies").size(),
			int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0)])


func _report() -> void:
	_times.sort()
	_worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("TRAVADA quadros %d | meio %.1f ms | 99%% %.1f ms | pior %.1f ms | acima de 50 ms: %d | acima de 100 ms: %d" % [
		_times.size(), _times[_times.size() / 2], _times[int(_times.size() * 0.99)], _times[-1],
		_times.filter(func(t: float) -> bool: return t > 50.0).size(), _times.filter(func(t: float) -> bool: return t > 100.0).size()])
	var log_lines: Array = _streamer.work_log
	for entry: Array in _worst.slice(0, 14):
		var did := log_lines.filter(func(line: Array) -> bool: return absi(int(line[0]) - int(entry[3]) + 1) <= 1 and float(line[2]) > 4.0)
		print("TRAVADA   %.0f ms em %s (%d blocos, %d desenhos, %d criaturas, %d MB de textura) %s" % [entry[0], (entry[1] as Vector3).round(), entry[2], entry[5], entry[6], entry[7],
			", ".join(did.map(func(line: Array) -> String: return "%s %.0f" % [line[1], line[2]]))])
	var sums := {}
	for line: Array in log_lines:
		sums[line[1]] = float(sums.get(line[1], 0.0)) + float(line[2])
	print("TRAVADA soma (ms): ", sums)
	var tops := {}
	for line: Array in log_lines:
		tops[line[1]] = maxf(tops.get(line[1], 0.0), line[2])
	print("TRAVADA pior de cada etapa (ms): ", tops)


## Quanto custa cada parte de montar um bloco (soma dos blocos do caminho, já com os arquivos na memória).
func _parts() -> void:
	var sums := {}
	var count := 0
	for coords: Vector2i in _streamer.world_map.chunks.keys().slice(0, 12):
		count += 1
		var scene := load(_streamer.world_map.chunks[coords]) as PackedScene
		var lap := [Time.get_ticks_usec()]
		var mark := func(title: String) -> void:
			var now := Time.get_ticks_usec()
			var ms: float = (now - int(lap[0])) / 1000.0
			var old: Array = sums.get(title, [0.0, 0.0])
			sums[title] = [old[0] + ms, maxf(old[1], ms)]
			lap[0] = Time.get_ticks_usec()
		var chunk := scene.instantiate() as Node3D
		mark.call("1 instanciar")
		chunk.position = Vector3(5000 + coords.x * 64, 0, coords.y * 64)
		TerrainShape.shape_chunk(chunk)
		mark.call("2 relevo")
		_streamer.add_child(chunk)
		mark.call("3 entrar na cena")
		var nav := chunk.get_node_or_null("Navigation") as NavigationRegion3D
		if nav and nav.navigation_mesh:
			WorldStreamer.navigation_source(nav)
		mark.call("4 ler navegação")
		Dresser.dress(chunk)
		mark.call("5 vestir")
		StaticBatcher.batch(chunk, WorldStreamer.reaction_targets())
		mark.call("6 juntar malhas")
		Quests.call("_apply_all_reactions")
		mark.call("7 reações de missão")
		chunk.free()
		mark.call("8 apagar")
	for title: String in sums:
		print("PARTE %s: média %.1f ms, pior %.1f ms" % [title, sums[title][0] / count, sums[title][1]])
