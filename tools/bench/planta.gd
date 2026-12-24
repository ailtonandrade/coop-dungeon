extends "res://tools/bench/bench.gd"
## Foto de cima (planta) de um trecho do mapa: em=x,z,tamanho[;...]. Serve para escolher lugar.


func _ready() -> void:
	super()
	set_process(false)
	var views: Array[Image] = []
	for spot: String in String(options.get("em", "32,32,70")).split(";"):
		var n := spot.split_floats(",")
		hero.teleport_to(Vector3(n[0], 0.3, n[1]))
		await get_tree().create_timer(3.0).timeout
		var eye := Camera3D.new()
		eye.projection = Camera3D.PROJECTION_ORTHOGONAL
		eye.size = n[2]
		eye.far = 200.0
		get_tree().current_scene.add_child(eye)
		eye.look_at_from_position(Vector3(n[0], 90, n[1]), Vector3(n[0], 0, n[1]), Vector3.FORWARD)
		eye.make_current()
		for i in 6:
			await get_tree().process_frame
			eye.make_current()
		await RenderingServer.frame_post_draw
		views.append(get_viewport().get_texture().get_image())
		eye.queue_free()
	for i in views.size():
		views[i].save_png("user://bench_planta%d.png" % i)
	get_tree().quit()
