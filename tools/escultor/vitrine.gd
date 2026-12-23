extends SceneTree
## Foto de estúdio dos modelos: -- <saída.png> <distância> <caminho[@escala@giroX]>... ; cada modelo numa
## linha, visto de 4 lados. giro=<graus> alvo=<altura> campo=<fov> mudam a câmera.

var _items: Array[Node3D] = []
var _shots: Array[Image] = []
var _step := 0
var _camera: Camera3D
var _opt := {"giro": "35", "alvo": "", "campo": "30", "dist": "1.6", "cima": "14"}
var _out := ""


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	var stage := Node3D.new()
	root.add_child(stage)
	var environment := WorldEnvironment.new()
	var sky := Sky.new()
	var look := ProceduralSkyMaterial.new()
	look.sky_top_color = Color(0.42, 0.5, 0.62)
	look.sky_horizon_color = Color(0.75, 0.72, 0.68)
	look.ground_bottom_color = Color(0.2, 0.18, 0.16)
	look.ground_horizon_color = Color(0.6, 0.56, 0.5)
	sky.sky_material = look
	environment.environment = Environment.new()
	environment.environment.sky = sky
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.32, 0.33, 0.35)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.environment.ambient_light_energy = 0.7
	environment.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	stage.add_child(environment)
	for setup: Array in [[Vector3(-40, -35, 0), 1.7, Color(1, 0.95, 0.86)], [Vector3(-15, 140, 0), 0.6, Color(0.7, 0.82, 1.0)]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = setup[0]
		light.light_energy = setup[1]
		light.light_color = setup[2]
		light.shadow_enabled = setup[1] > 1.0
		stage.add_child(light)
	_camera = Camera3D.new()
	stage.add_child(_camera)
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	for arg in args.slice(1):
		if arg.contains("="):
			_opt[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
			continue
		var bits := arg.split("@")
		var made: Resource = load(bits[0])
		var node: Node3D
		if made is Mesh:
			node = MeshInstance3D.new()
			(node as MeshInstance3D).mesh = made
		else:
			node = (made as PackedScene).instantiate()
		if bits.size() > 1:
			node.scale = Vector3.ONE * float(bits[1])
		node.visible = false
		stage.add_child(node)
		_items.append(node)


func _process(_delta: float) -> bool:
	var angles := 4
	var at := floori(_step / 4.0)
	if at >= _items.size() * angles:
		var size := _shots[0].get_size()
		var sheet := Image.create(size.x * angles, size.y * _items.size(), false, Image.FORMAT_RGB8)
		for i in _shots.size():
			_shots[i].convert(Image.FORMAT_RGB8)
			sheet.blit_rect(_shots[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % angles, floori(i / float(angles))) * size)
		sheet.save_png(_out)
		return true
	var item := _items[floori(at / float(angles))]
	for other in _items:
		other.visible = other == item
	if _step % 4 == 0:
		var bounds := AABB()
		for mesh: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false) + ([item] if item is MeshInstance3D else []):
			var part := mesh.global_transform * mesh.get_aabb()
			bounds = part if bounds.size == Vector3.ZERO else bounds.merge(part)
		var center := bounds.get_center()
		if _opt.alvo != "":
			center.y = float(_opt.alvo)
		_camera.fov = float(_opt.campo)
		var turn := deg_to_rad(float(_opt.giro) + 90.0 * (at % angles))
		var away := Vector3(sin(turn), tan(deg_to_rad(float(_opt.cima))), cos(turn)).normalized()
		_camera.look_at_from_position(center + away * float(_opt.dist), center)
	elif _step % 4 == 3:
		_shots.append(root.get_texture().get_image())
	_step += 1
	return false
