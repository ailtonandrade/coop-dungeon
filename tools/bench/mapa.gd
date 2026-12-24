extends "res://tools/bench/bench.gd"
## Passeio pelo mapa de verdade: para em cada lugar, fotografa a tela inteira e mede o quadro em
## tempo real (rodar SEM --fixed-fps). Serve para comparar antes e depois de trocar modelos.
## Opções: cam=behind|iso tag= so=<número do lugar> espera=<s antes de medir>

## [onde o herói para, o que ele olha]
const PLACES := [
	[Vector3(27, 0.3, 20), Vector3(23, 0, 14)],
	[Vector3(29, 0.3, 45), Vector3(24, 0, 48)],
	[Vector3(40, 0.3, 34), Vector3(45, 0, 38)],
	[Vector3(101, 0.3, 17), Vector3(106, 0, 12)],
	[Vector3(84, 0.3, 17), Vector3(80, 0, 12)],
	[Vector3(103, 0.3, 22), Vector3(112, 0, 26)],
]
## Tempo para o bloco carregar e as versões de longe ficarem prontas.
const SETTLE := 5.0
const SPAN := 2.5


func _ready() -> void:
	super()
	set_process(false)
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var views: Array[Image] = []
	var total := 0.0
	var count := 0
	for i in PLACES.size():
		if options.has("so") and int(options.so) != i:
			continue
		var way := Combat.flat(PLACES[i][1] - PLACES[i][0]).normalized()
		hero.teleport_to(PLACES[i][0])
		hero._facing = way
		get_viewport().get_camera_3d().set("_yaw", atan2(-way.x, -way.z))
		await get_tree().create_timer(float(options.get("espera", SETTLE))).timeout
		var frames := Engine.get_process_frames()
		var start := Time.get_ticks_usec()
		await get_tree().create_timer(SPAN).timeout
		var spent := (Time.get_ticks_usec() - start) / 1000.0 / maxi(Engine.get_process_frames() - frames, 1)
		total += spent
		count += 1
		print("MAPA %d cam=%s quadro %.1f ms (%.0f FPS) | primitivas %d | desenhos %d | vídeo %.0f MB" % [i, options.get("cam", "behind"), spent, 1000.0 / spent,
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
		var image := get_viewport().get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.resize(800, 450)
		views.append(image)
	print("MAPA média %.1f ms (%.0f FPS)" % [total / count, 1000.0 * count / total])
	var sheet := Image.create(1600, 450 * ceili(views.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in views.size():
		sheet.blit_rect(views[i], Rect2i(0, 0, 800, 450), Vector2i(i % 2 * 800, floori(i / 2.0) * 450))
	sheet.save_png("user://bench_%s.png" % options.get("tag", "mapa"))
	get_tree().quit()
