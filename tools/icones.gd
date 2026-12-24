extends SceneTree
## Ícones do inventário feitos do modelo 3D (o mesmo enquadramento do botão "Gerar ícone" do painel
## Itens), para vários itens de uma vez. Precisa de janela (sem --headless).
## Uso: Godot --position -3000,-3000 --path . -s tools/icones.gd -- backpack iron_helmet ...

const SIZE := 128
## Metade de cima da peça virada para quem olha: mochila de costas, chapéu de frente.
const TURNS := {"bag": Vector3(12, 150, 0), "head": Vector3(12, -32, 0)}


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	_shoot.call_deferred()


func _shoot() -> void:
	var tools: Script = load("res://addons/item_editor/item_tools.gd")
	var visuals: Script = load("res://items/item_visuals.gd")
	for id in OS.get_cmdline_user_args():
		var path := "res://items/defs/%s.tres" % id
		var def: Resource = load(path)
		var studio := SubViewport.new()
		studio.size = Vector2i(SIZE, SIZE)
		studio.transparent_bg = true
		studio.own_world_3d = true
		studio.msaa_3d = Viewport.MSAA_4X
		studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(studio)
		for angles: Vector3 in [Vector3(-40, 30, 0), Vector3(-20, -150, 0), Vector3(-10, -40, 0)]:
			var light := DirectionalLight3D.new()
			light.rotation_degrees = angles
			light.light_energy = 1.7 if angles.y > 0 else 0.7
			studio.add_child(light)
		var holder := Node3D.new()
		studio.add_child(holder)
		var piece: Node3D = visuals.call("build", {"id": id, "rarity": "common", "power": 1})
		holder.add_child(piece)
		piece.rotation_degrees = TURNS.get(def.get("slot"), Vector3(15, -30, 0))
		var box: AABB = tools.call("bounds", holder)
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = maxf(box.size.x, box.size.y) * 0.98
		camera.position = box.get_center() + Vector3(0, 0, box.size.z + 2.0)
		studio.add_child(camera)
		camera.make_current()
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		def.set("icon", tools.call("save_icon", studio.get_texture().get_image(), id))
		print("ICONE ", id, " ", ResourceSaver.save(def, path) == OK)
		studio.queue_free()
	quit()
