class_name FadeOccluder
extends Node3D
## Algo que pode tapar o herói na visão isométrica (telhado, paredes da frente, copa de árvore).
## - Com `zone` (casas): enquanto um jogador desta tela está dentro da zona, some até
##   `inside_fade` (telhado some de vez; paredes da frente ficam translúcidas para a porta
##   continuar à vista).
## - Construção (com `zone`, ou peça grande do mapa): de fora continua inteira, para ninguém ver o que tem
##   dentro. Quem mostra o herói atrás dela é o CameraOcclusion.
## - O resto (árvore, parede da base): entre a câmera e um jogador desta tela, fica transparente.
## Quem decide é o CameraOcclusion (da câmera); aqui só fica a transição suave.
## Para a câmera "ver" o que tapa, as peças precisam de colisão (ou na camada LAYER_OCCLUDER).
##
## A transparência vai pelo material (cópia própria de cada peça), o que funciona em todos
## os modos de renderização, inclusive o Compatibility de PCs mais fracos.

## Zona interna (coordenadas locais). Tamanho zero = sem zona.
@export var zone := AABB()
## Transparência quando está entre a câmera e o herói (0 = normal, 1 = invisível).
@export_range(0.0, 1.0) var see_through := 0.7
## Transparência com alguém dentro da zona (1 = some de vez).
@export_range(0.0, 1.0) var inside_fade := 1.0

## Quanto deve sumir agora (o CameraOcclusion ajusta a cada quadro).
var target := 0.0

var _current := 0.0
var _meshes: Array[GeometryInstance3D] = []
var _materials: Array[BaseMaterial3D] = []
var _by_surface := {}


## Peça grande do mapa que ganhou a transparência sozinha (`equip`), e se é oca (dá para entrar).
var _building := false
var _hollow := false
var _bounds := AABB()

## Peça a partir deste tamanho (m, altura e largura) esconde uma pessoa: ganha a transparência sozinha.
const HIDES_HEIGHT := 2.3
const HIDES_WIDTH := 2.0
## Prédio tem andar atrás de andar, e as camadas somam: some quase todo.
const BUILDING_SEE_THROUGH := 0.93
## Arquivo da peça -> esconde alguém?
static var _hides := {}


## Dá a transparência às peças grandes do bloco que ainda não têm (prédio, ônibus, muro). Antes de o
## bloco entrar na cena.
static func equip(chunk: Node3D) -> void:
	for body: StaticBody3D in chunk.find_children("*", "StaticBody3D", true, false):
		if body.collision_layer & (GameConfig.LAYER_WORLD | GameConfig.LAYER_OCCLUDER) == 0:
			continue
		var piece: Node3D = null
		var node: Node = body
		while node and node != chunk:
			if node is FadeOccluder:
				piece = null
				break
			if node is Node3D and not node.scene_file_path.is_empty():
				piece = node
			node = node.get_parent()
		if piece and piece.get_script() == null and _hides_someone(piece):
			piece.set_script(load("res://world/fade_occluder.gd"))
			(piece as FadeOccluder)._be_building()


static func _hides_someone(piece: Node3D) -> bool:
	var path := piece.scene_file_path
	if not _hides.has(path):
		# Pela colisão, não pela malha: o poste tem braço comprido e não esconde ninguém.
		var size := Vector3.ZERO
		for shape: CollisionShape3D in piece.find_children("*", "CollisionShape3D", true, false):
			if shape.shape:
				size = size.max((shape.shape.get_debug_mesh().get_aabb().size * shape.scale).abs())
		# Grade de tela já deixa ver do outro lado.
		for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			for surface in mesh.mesh.get_surface_count() if mesh.mesh else 0:
				var material := mesh.get_active_material(surface) as BaseMaterial3D
				if material and material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					size = Vector3.ZERO
		_hides[path] = size.y >= HIDES_HEIGHT and maxf(size.x, size.z) >= HIDES_WIDTH
	return _hides[path]


func _ready() -> void:
	add_to_group("fade_occluders")
	for node in find_children("*", "GeometryInstance3D", true, false):
		_meshes.append(node as GeometryInstance3D)


## Cópia própria dos materiais, só quando a peça some pela primeira vez (a maioria nunca some).
func _own_materials() -> void:
	for mesh in _meshes:
		if not is_instance_valid(mesh) or mesh.material_override in _materials or _by_surface.has(mesh):
			continue
		if mesh.material_override is BaseMaterial3D:
			var material := (mesh.material_override as BaseMaterial3D).duplicate() as BaseMaterial3D
			mesh.material_override = material
			_materials.append(material)
		elif mesh.material_override == null and mesh is MeshInstance3D and (mesh as MeshInstance3D).mesh:
			# Malha com vários materiais (construcoes.gd): uma cópia por superfície.
			var model := mesh as MeshInstance3D
			for surface in model.mesh.get_surface_count():
				var skin := model.get_active_material(surface) as BaseMaterial3D
				if skin:
					skin = skin.duplicate() as BaseMaterial3D
					model.set_surface_override_material(surface, skin)
					_materials.append(skin)
					_by_surface[mesh] = true


## Troca as peças que somem: tira `old` (escondidas de vez) e passa a apagar as de `new_root`
## (o NatureDresser troca as caixas da árvore pelo modelo novo depois de pronto).
func replace_meshes(old: Array, new_root: Node) -> void:
	for mesh: Node in old:
		_meshes.erase(mesh)
	for node in new_root.find_children("*", "GeometryInstance3D", true, false):
		_meshes.append(node as GeometryInstance3D)


func _be_building() -> void:
	_building = true
	inside_fade = BUILDING_SEE_THROUGH
	# Oca: a colisão é a própria malha e ninguém encheu por dentro (tools/escultor/miolo.gd).
	var shapes := find_children("*", "CollisionShape3D", true, false)
	_hollow = shapes.size() > 0 and shapes.all(func(node: CollisionShape3D) -> bool: return node.shape is ConcavePolygonShape3D)
	if _hollow:
		for node: CollisionShape3D in shapes:
			var box := node.transform * node.shape.get_debug_mesh().get_aabb()
			_bounds = box if _bounds.size == Vector3.ZERO else _bounds.merge(box)
		_bounds = _bounds.grow(-0.3)


## Alguém neste ponto está dentro dela?
func encloses(world_position: Vector3) -> bool:
	if has_zone():
		return zone_contains(world_position)
	return _hollow and _bounds.has_point(global_transform.affine_inverse() * (world_position + Vector3.UP * 0.5))


## A câmera entrou nela (prédio alto e oco)? Aí a laje de perto encheria a tela.
func swallows(camera_position: Vector3) -> bool:
	return _hollow and _bounds.grow(0.6).has_point(global_transform.affine_inverse() * camera_position)


## Quanto está sumida agora (0 = inteira).
func faded() -> float:
	return _current


## De fora, continua inteira na frente de quem está atrás?
func stays_solid() -> bool:
	return _building or has_zone()


func has_zone() -> bool:
	return zone.size != Vector3.ZERO


func zone_contains(world_position: Vector3) -> bool:
	return has_zone() and zone.has_point(global_transform.affine_inverse() * world_position)


func _process(delta: float) -> void:
	if is_equal_approx(_current, target):
		return
	if _current == 0.0:
		_own_materials()
	_current = move_toward(_current, target, delta * 4.0)
	var faded := _current > 0.001
	for material in _materials:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if faded else BaseMaterial3D.TRANSPARENCY_DISABLED
		material.albedo_color.a = 1.0 - _current
	for mesh in _meshes:
		mesh.visible = _current < 0.99
		if mesh.material_override not in _materials and not _by_surface.has(mesh):
			mesh.transparency = _current
