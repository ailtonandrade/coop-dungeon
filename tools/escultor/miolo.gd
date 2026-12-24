extends SceneTree
## Enche as casas de tijolo: a colisão feita da malha é só a casca, com um lado só, e quem passava para
## dentro (escalando a beirada) ficava preso no oco. Cada andar ganha uma caixa maciça do tamanho dele.
## As escadas (world/stairs.gd) das casas e do prédio inacabado também entram aqui.
## Rodar de novo refaz tudo. O pecas.gd chama `fill` ao refazer as fichas.
## Uso: godot --headless --path . -s tools/escultor/miolo.gd

const STORY := 3.0
const StairsScript := preload("res://world/stairs.gd")
## [pé da escada (embaixo da quina do 1º degrau, no espaço do modelo), degraus, altura, fundo, largura]
const STAIRS := {
	"casa_laranja_1": [[Vector3(4.755, 0, 2.99), 12, 0.25, 0.29, 0.95]],
	"casa_laranja_2": [[Vector3(3.755, 0, 3.49), 12, 0.25, 0.29, 0.95]],
	"casa_laranja_3": [[Vector3(4.805, 0, 2.99), 12, 0.25, 0.29, 0.95]],
	"predio_esqueleto": [
		[Vector3(-0.6, 0.02, 3.96), 11, 0.27, 0.34, 1.2],
		[Vector3(0.7, 3.22, 3.96), 11, 0.27, 0.34, 1.2],
		[Vector3(-0.6, 6.42, 3.96), 11, 0.27, 0.34, 1.2]],
}
## Só laje de andar (m): degrau, pilar e beirada ficam de fora.
const MIN_SIDE := 4.0


func _initialize() -> void:
	for id: String in STAIRS:
		fill("res://world/prefabs/cidade/%s.tscn" % id)
	quit()


static func fill(path: String) -> void:
	var root := (load(path) as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	for old in root.get_children():
		if String(old.name).begins_with("Miolo") or String(old.name).begins_with("Escada"):
			root.remove_child(old)
			old.free()
	var walls := root.get_node("Collision") as CollisionShape3D
	var faces := (walls.shape as ConcavePolygonShape3D).get_faces()
	# Tampo e fundo de cada andar são retângulos iguais, um STORY acima do outro.
	var id := path.get_file().get_basename()
	var slabs := {}
	for i in range(0, faces.size() if id.begins_with("casa") else 0, 3):
		var box := AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])
		if box.size.y < 0.01 and box.size.x >= MIN_SIDE and box.size.z >= MIN_SIDE:
			slabs[box.position.snappedf(0.01)] = box
	var count := 0
	for corner: Vector3 in slabs:
		if not slabs.has((corner + Vector3.UP * STORY).snappedf(0.01)):
			continue
		var slab: AABB = slabs[corner]
		var core := CollisionShape3D.new()
		count += 1
		core.name = "Miolo%d" % count
		var solid := BoxShape3D.new()
		solid.size = Vector3(slab.size.x, STORY, slab.size.z)
		core.shape = solid
		core.position = walls.position + slab.get_center() + Vector3.UP * STORY * 0.5
		root.add_child(core)
		core.owner = root
	for flight: Array in STAIRS[id]:
		var stairs := StairsScript.new() as StaticBody3D
		stairs.name = "Escada%d" % ((STAIRS[id] as Array).find(flight) + 1)
		stairs.position = walls.position + (flight[0] as Vector3)
		stairs.set("steps", flight[1])
		stairs.set("rise", flight[2])
		stairs.set("run", flight[3])
		stairs.set("width", flight[4])
		root.add_child(stairs)
		stairs.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	ResourceSaver.save(scene, path)
	root.free()
	print("MIOLO %s: %d andares, %d escadas" % [id, count, (STAIRS[id] as Array).size()])
