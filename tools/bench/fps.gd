extends Node
## Quanto custa cada quadro, em tempo real (rodar SEM --fixed-fps), no jogo normal com criaturas.
## Depois desliga uma parte por vez e mostra o que cada uma pesava.
## Opções: x= z= (onde ficar) segundos=<por medida>

var options := {}
var _hero: Player


func _ready() -> void:
	_hero = get_tree().get_first_node_in_group("players")
	_hero.teleport_to(Vector3(float(options.get("x", 18.77)), 0.2, float(options.get("z", 41.99))))
	await _wait(3.0)
	await _measure("tudo ligado")
	var parts := {}
	for node in get_tree().root.find_children("*", "", true, false):
		var script := node.get_script() as Script
		if script and node != self and not node.is_ancestor_of(self) and (node.is_processing() or node.is_physics_processing()):
			var path := script.resource_path
			parts[path] = parts.get(path, []) + [node]
	for path: String in parts:
		for node: Node in parts[path]:
			if is_instance_valid(node):
				node.set_meta("bench_was", [node.is_processing(), node.is_physics_processing()])
				node.set_process(false)
				node.set_physics_process(false)
		await _measure("sem %s (%d)" % [path.get_file(), parts[path].size()])
		for node: Node in parts[path]:
			if is_instance_valid(node):
				node.set_process(node.get_meta("bench_was")[0])
				node.set_physics_process(node.get_meta("bench_was")[1])
	get_tree().quit()


func _measure(what: String) -> void:
	await _wait(0.2)
	var frames := Engine.get_process_frames()
	var start := Time.get_ticks_usec()
	var process := 0.0
	var physics := 0.0
	while Time.get_ticks_usec() - start < float(options.get("segundos", 0.7)) * 1e6:
		await get_tree().process_frame
		process = maxf(process, Performance.get_monitor(Performance.TIME_PROCESS))
		physics = maxf(physics, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
	var spent := (Time.get_ticks_usec() - start) / 1000.0 / maxi(Engine.get_process_frames() - frames, 1)
	print("FPS %5.1f ms | processo %5.1f física %5.1f nós %d desenhos %d inimigos %d | %s" % [spent, process * 1000.0, physics * 1000.0,
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			get_tree().get_nodes_in_group("enemies").size(), what])


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
