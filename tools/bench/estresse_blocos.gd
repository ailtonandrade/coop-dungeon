extends SceneTree
## Estresse do carregamento: monta e desmonta todos os blocos do mapa em segundo plano (carregar,
## vestir a paisagem, juntar em lotes, simplificar na thread) até acabar o tempo. Queda aleatória
## por causa de thread aparece aqui em segundos, em vez de uma vez a cada dezena de partidas.
## godot --headless --path . -s tools/bench/estresse_blocos.gd -- [segundos=60] [sem=lod|vestir|lote|thread]

var _until := 0
var _skip := ""
var _paths: Array[String] = []
var _turn := 0
var _alive: Array[Node3D] = []


func _initialize() -> void:
	var options := {"segundos": "60", "sem": ""}
	for arg in OS.get_cmdline_user_args():
		if arg.contains("="):
			options[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_skip = options.sem
	for file in DirAccess.get_files_at("res://world/chunks"):
		if file.ends_with(".tscn"):
			_paths.append("res://world/chunks/" + file)
	_until = Time.get_ticks_msec() + int(float(options.segundos) * 1000.0)


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > _until:
		var batcher: GDScript = load("res://world/static_batcher.gd")
		batcher.wait_lods()
		print("ESTRESSE OK: %d blocos montados sem=%s" % [_turn, _skip])
		quit()
		return true
	var path := _paths[_turn % _paths.size()]
	if _skip != "thread":
		ResourceLoader.load_threaded_request(_paths[(_turn + 1) % _paths.size()])
	var chunk := (load(path) as PackedScene).instantiate() as Node3D
	root.add_child(chunk)
	if _skip != "vestir":
		load("res://world/nature_dresser.gd").dress(chunk)
	if _skip != "lote":
		load("res://world/static_batcher.gd").batch(chunk)
	if _skip != "thread":
		ResourceLoader.load_threaded_get(_paths[(_turn + 1) % _paths.size()])
	_alive.append(chunk)
	if _alive.size() > 3:
		(_alive.pop_front() as Node3D).queue_free()
	_turn += 1
	return false
