extends SceneTree
## Põe os modelos da cidade no catálogo de peças (/editar): ficha em world/props e peça pronta em
## world/prefabs/cidade. Rodar de novo refaz as fichas. Colisão: "caixa", "malha" (a própria, para
## prédio de poucas faces) ou "enxuta" (<modelo>_colisao.res, de colisao.gd).
## Uso: godot --headless --path . -s tools/escultor/pecas.gd [-- <peça>...]

const MODELS := "res://assets/proprios/"
const PIECES := {
	"onibus": ["Ônibus queimado", "enxuta"],
	"barraco": ["Barraco de zinco", "enxuta"],
	"outdoor": ["Outdoor da Sinapse", "enxuta"],
	"maquina_racao": ["Máquina de ração", "caixa"],
	"entulho": ["Monte de entulho", "enxuta"],
	"poste_fios": ["Poste da rede elétrica", "poste"],
	"orelhao": ["Telefone público", "enxuta"],
	"barraca_feira": ["Barraca de feira", "enxuta"],
	"sacos_areia": ["Sacos de areia", "enxuta"],
	"calcada": ["Calçada com meio-fio", "calcada"],
	"calcada_rampa": ["Rampa de calçada", "nenhuma"],
	"casa_laranja_1": ["Casa de tijolo, 2 andares", "malha"],
	"casa_laranja_2": ["Casa de tijolo, 3 andares", "malha"],
	"casa_laranja_3": ["Casa de tijolo, 4 andares", "malha"],
	"predio_esqueleto": ["Prédio inacabado", "malha"],
	"predio_rasgado": ["Prédio rasgado", "malha"],
	"galpao": ["Galpão de zinco", "malha"],
	"tanque_lab": ["Tanque de cultivo vazio", "caixa", "interior"],
	"rack_servidor": ["Armário de servidores", "caixa", "interior"],
	"bancada_lab": ["Bancada de laboratório", "caixa", "interior"],
	"porta_cofre": ["Porta de cofre", "caixa", "interior"],
	"prateleira": ["Estante de sucata", "caixa", "interior"],
	"bancada_oficina": ["Bancada de mecânico", "caixa", "interior"],
	"balcao": ["Balcão de loja", "caixa", "interior"],
	"mesa_chips": ["Mesa de monitores", "caixa", "interior"],
}


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	for id: String in PIECES:
		if not only.is_empty() and not only.has(id):
			continue
		_piece(id, PIECES[id][0], PIECES[id][1], PIECES[id][2] if (PIECES[id] as Array).size() > 2 else "cidade")
	quit()


func _piece(id: String, title: String, collision: String, category: String) -> void:
	var def: Resource = (load("res://props/prop_def.gd") as GDScript).new()
	def.id = id
	def.display_name = title
	def.model = load(MODELS + id + ".tscn")
	def.kind = "fixo" if collision != "nenhuma" else "atravessavel"
	def.collision = "malha" if collision == "malha" else "caixa"
	var path: String = (load("res://props/prop_builder.gd") as GDScript).save(def, category)
	if path.is_empty():
		push_error("Peça %s não saiu" % id)
		return
	if collision in ["enxuta", "poste", "calcada"]:
		var root := (load(path) as PackedScene).instantiate() as Node3D
		var node := root.get_node("Collision") as CollisionShape3D
		node.position = (root.get_node("Modelo") as Node3D).position
		match collision:
			"enxuta":
				node.shape = load(MODELS + id + "_colisao.res")
			"poste":
				var trunk := BoxShape3D.new()
				trunk.size = Vector3(0.34, 9.0, 0.30)
				node.shape = trunk
				node.position += Vector3.UP * 4.5
			"calcada":
				# Tampo com as beiradas em rampa: sobe andando, sem tropeçar no meio-fio.
				var slab := ConvexPolygonShape3D.new()
				var points := PackedVector3Array()
				for x: float in [-4.0, 4.0]:
					for corner: Vector2 in [Vector2(-1.50, -0.05), Vector2(-1.15, 0.13), Vector2(1.18, 0.13), Vector2(1.55, -0.05), Vector2(1.55, -0.4), Vector2(-1.5, -0.4)]:
						points.append(Vector3(x, corner.y, corner.x))
				slab.points = points
				node.shape = slab
				node.position = Vector3(0, (root.get_node("Modelo") as Node3D).position.y, 0)
		var scene := PackedScene.new()
		scene.pack(root)
		root.free()
		ResourceSaver.save(scene, path)
	if id.begins_with("casa_laranja") or id == "predio_esqueleto":
		(load("res://tools/escultor/miolo.gd") as GDScript).fill(path)
	print("PEÇA %s" % path)
