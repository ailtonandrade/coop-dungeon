extends SceneTree
## Lançador dos bancos de movimento: abre o mundo com save de teste e roda um cenário
## (tools/bench/<nome>.gd), que só é carregado depois dos serviços do jogo.
## Uso: Godot [--headless] --fixed-fps 60 --path . -s tools/bench/run.gd -- <nome> [chave=valor ...]
## `corpo=Woman` usa o corpo feminino. Sem --headless, `tag=x` salva as fotos (cam=behind|iso).
## `ficha=<cópia do .json>` joga com esse personagem em vez do de teste.
## Cenários: pulo, subida, descida, rifle, giro, parede, puxar, vestir, bacia, morte, tiroteio, fps, desgaste,
## mapa (volta por 6 lugares, foto e FPS), arsenal (cada arma na mão), piloto (modelos na rua).

const WARMUP := 60

var _frames := 0
var _bench: Node


func _initialize() -> void:
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("jogar=1"):
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	root.get_node("Settings").set("read_only", true)
	var body := "Adventurer"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("corpo="):
			body = arg.get_slice("=", 1)
	# Um save por corpo, com um só personagem: o jogo entra direto com ele.
	var saves := root.get_node("SaveService")
	saves.call("use_test_storage", "test_saves_bench_" + body.to_lower())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("ficha="):
			var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arg.get_slice("=", 1)))
			saves.call("save_character", file.data)
	if (saves.call("list_characters") as Array).is_empty():
		saves.call("save_character", {"id": "bench", "name": "Banco", "model": body, "chip_color": 0, "look": {}, "created_at": 1.0})
	Engine.set_meta("auto_pick_character", true)
	change_scene_to_file("res://world/world.tscn")


func _process(_delta: float) -> bool:
	_frames += 1
	if _bench == null and _frames > WARMUP and get_first_node_in_group("players"):
		var args := OS.get_cmdline_user_args()
		var script := load("res://tools/bench/%s.gd" % args[0]) as GDScript
		if script == null or not script.can_instantiate():
			quit(1)
			return true
		_bench = script.new()
		for arg in args.slice(1):
			_bench.options[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
		root.add_child(_bench)
	return false
