class_name FadeOccluder
extends Node3D
## Algo que pode tapar o herói na visão isométrica (telhado, paredes da frente, copa de árvore).
## - Com `zone` (casas): enquanto um jogador desta tela está dentro da zona, some até
##   `inside_fade` (telhado some de vez; paredes da frente ficam translúcidas para a porta
##   continuar à vista).
## - Sempre: se fica entre a câmera e um jogador desta tela, fica transparente.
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


func _ready() -> void:
	add_to_group("fade_occluders")
	for node in find_children("*", "GeometryInstance3D", true, false):
		var mesh := node as GeometryInstance3D
		_meshes.append(mesh)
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


func has_zone() -> bool:
	return zone.size != Vector3.ZERO


func zone_contains(world_position: Vector3) -> bool:
	return has_zone() and zone.has_point(global_transform.affine_inverse() * world_position)


func _process(delta: float) -> void:
	if is_equal_approx(_current, target):
		return
	_current = move_toward(_current, target, delta * 4.0)
	var faded := _current > 0.001
	for material in _materials:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if faded else BaseMaterial3D.TRANSPARENCY_DISABLED
		material.albedo_color.a = 1.0 - _current
	for mesh in _meshes:
		mesh.visible = _current < 0.99
		if mesh.material_override not in _materials and not _by_surface.has(mesh):
			mesh.transparency = _current
