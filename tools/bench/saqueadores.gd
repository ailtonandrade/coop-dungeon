extends "res://tools/bench/bench.gd"
## Os inimigos em fila na rua, vivos e parados, com o herói olhando: foto de corpo e de perto, e quanto
## custa cada um nascer. Rodar SEM --fixed-fps. Opções: tag= cam=behind|iso hora= tipos=0-0-1-1-4-4 andar=1

const SPOT := Vector3(-28.5, 0.3, 62)


func _ready() -> void:
	super()
	set_process(false)
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	hero.teleport_to(SPOT)
	hero._facing = Vector3.BACK
	get_viewport().get_camera_3d().set("_yaw", PI)
	await get_tree().create_timer(5.0).timeout
	var kinds := String(options.get("tipos", "0-0-1-1-4-4")).split("-")
	var made: Array[Enemy] = []
	var iso := String(options.get("cam", "behind")) == "iso"
	for i in kinds.size():
		var from := Time.get_ticks_usec()
		var at := SPOT + Vector3((i - (kinds.size() - 1) / 2.0) * 1.25, 0, 3.6 if iso else 4.4)
		var enemy: Enemy = NetReplicator.of(hero).spawn("enemy", {"kind": int(kinds[i]), "pos": at, "aggro": 0.1, "leash": 0.1, "power": 1})
		print("SAQ tipo %s nasce em %.0f ms (%s)" % [kinds[i], (Time.get_ticks_usec() - from) / 1000.0, enemy.name])
		enemy._facing = Vector3.FORWARD
		made.append(enemy)
	await get_tree().create_timer(2.0).timeout
	var frames := Engine.get_process_frames()
	var start := Time.get_ticks_usec()
	await get_tree().create_timer(3.0).timeout
	print("SAQ quadro %.1f ms | primitivas %d | vídeo %.0f MB" % [(Time.get_ticks_usec() - start) / 1000.0 / maxi(Engine.get_process_frames() - frames, 1),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	await _save("fila")
	# De perto, com câmera própria.
	var camera := Camera3D.new()
	camera.fov = 32
	get_tree().current_scene.add_child(camera)
	camera.make_current()
	hero.visible = false
	for close: Array in [["corpo", 8.4, 1.0, 0.95], ["rosto", 5.2, 1.75, 1.6]]:
		camera.global_position = made[made.size() / 2].global_position + Vector3(-0.6, float(close[2]), -float(close[1]))
		camera.look_at(made[made.size() / 2].global_position + Vector3(-0.6, float(close[3]), 0))
		await get_tree().create_timer(0.4).timeout
		await _save(String(close[0]))
	camera.global_position = made[made.size() / 2].global_position + Vector3(-0.6, 1.3, 8.4)
	camera.look_at(made[made.size() / 2].global_position + Vector3(-0.6, 0.95, 0))
	await get_tree().create_timer(0.4).timeout
	await _save("costas")
	get_tree().quit()


func _save(what: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://bench_%s_%s.png" % [options.get("tag", "saq"), what])
