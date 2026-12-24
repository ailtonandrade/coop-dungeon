extends RefCounted
## Aparência dos inimigos com modelo próprio (tools/escultor/saqueador.py, corrompido.py, androide.py):
## corpo e cabeça no esqueleto do jogo, com todas as animações dele. Um corpo por função e cabeças
## sorteadas pelo nome do nó, que é o mesmo em todas as máquinas da sala.

## De onde vêm o esqueleto, a pele (poses de ligação) e o tocador de animação.
const RIG := "res://assets/characters/Adventurer.glb"
const OWN := "res://assets/proprios/%s.res"
const GLOW := Color(1.0, 0.09, 0.04)
## Luzes acesas de cada modelo: [osso, lugar (m, na pose de braços abertos), tamanho, giro em Y].
const LIGHTS := {
	"corrompido_corpo": [["Torso", Vector3(0.086, 1.330, 0.174), Vector3(0.026, 0.026, 0.006), 0.0]],
	"corrompido_chip": [
		["Head", Vector3(0.0320, 1.7262, 0.1285), Vector3(0.017, 0.017, 0.005), 0.0],
		["Head", Vector3(0.0735, 1.8010, 0.0600), Vector3(0.005, 0.013, 0.015), 0.0],
	],
	"corrompido_visor": [["Head", Vector3(0.0, 1.737, 0.1555), Vector3(0.116, 0.011, 0.003), 0.0]],
	"androide_corpo": [
		["Torso", Vector3(0.0, 1.352, 0.1600), Vector3(0.022, 0.022, 0.006), 0.0],
		["LowerArm.R", Vector3(-0.620, 1.504, 0.0912), Vector3(0.004, 0.011, 0.011), 0.0],
	],
	"androide_cabeca": [
		["Head", Vector3(0.0260, 1.7290, 0.1455), Vector3(0.0530, 0.0085, 0.004), 0.07],
		["Head", Vector3(-0.0260, 1.7290, 0.1455), Vector3(0.0530, 0.0085, 0.004), -0.07],
		["Head", Vector3(0.0605, 1.7290, 0.1365), Vector3(0.0270, 0.0085, 0.004), 0.73],
		["Head", Vector3(-0.0605, 1.7290, 0.1365), Vector3(0.0270, 0.0085, 0.004), -0.73],
	],
}

static var _glow_material: StandardMaterial3D
## Esqueleto e malhas ficam na memória: soltos e lidos de novo do disco, cada nascimento engasgava.
static var _rig: PackedScene
static var _parts := {}
## Malhas de luz já montadas: modelo -> {osso: malha}.
static var _glow_meshes := {}


## Lê tudo antes de o jogo começar (atrás da tela de carregamento).
static func warm(stats: Array) -> void:
	for entry: Dictionary in stats:
		build(entry.look, "aquecer").free()
		for id: String in entry.look.heads:
			_part(id)


static func _part(id: String) -> Mesh:
	if not _parts.has(id):
		_parts[id] = load(OWN % id)
	return _parts[id]


## `look`: {"body": id do corpo, "heads": [ids das cabeças]}.
static func build(look: Dictionary, seed_name: String) -> Node3D:
	if _rig == null:
		_rig = load(RIG)
	var model := _rig.instantiate() as Node3D
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var skin: Skin
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin and mesh.name.begins_with("Adventurer"):
			skin = mesh.skin
		mesh.get_parent().remove_child(mesh)
		mesh.free()
	var heads: Array = look.heads
	for id: String in [look.body, heads[absi(seed_name.hash()) % heads.size()]]:
		var part := MeshInstance3D.new()
		part.name = id.to_pascal_case()
		part.mesh = _part(id)
		part.skin = skin
		skeleton.add_child(part)
		part.skeleton = NodePath("..")
		_light(skeleton, skin, id)
	return model


static func _light(skeleton: Skeleton3D, skin: Skin, id: String) -> void:
	if not LIGHTS.has(id):
		return
	if not _glow_meshes.has(id):
		_glow_meshes[id] = _glow_of(skeleton, skin, LIGHTS[id])
	for bone: String in _glow_meshes[id]:
		var holder := BoneAttachment3D.new()
		holder.name = "Luz%s%s" % [id.to_pascal_case(), bone.validate_node_name().replace(".", "")]
		skeleton.add_child(holder)
		holder.bone_name = bone
		var glow := MeshInstance3D.new()
		glow.mesh = _glow_meshes[id][bone]
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(glow)


## Uma malha só por osso, já no espaço dele (a pose de ligação leva do modelo para o osso).
static func _glow_of(skeleton: Skeleton3D, skin: Skin, lights: Array) -> Dictionary:
	if _glow_material == null:
		_glow_material = StandardMaterial3D.new()
		_glow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow_material.albedo_color = GLOW * 2.2
	var tools := {}
	for light: Array in lights:
		var bone := String(light[0])
		if not tools.has(bone):
			tools[bone] = SurfaceTool.new()
		var box := BoxMesh.new()
		box.size = light[2]
		var at := Transform3D(Basis(Vector3.UP, float(light[3])), light[1] as Vector3)
		(tools[bone] as SurfaceTool).append_from(box, 0, _bind(skeleton, skin, bone) * at)
	var meshes := {}
	for bone: String in tools:
		var mesh := (tools[bone] as SurfaceTool).commit()
		mesh.surface_set_material(0, _glow_material)
		meshes[bone] = mesh
	return meshes


static func _bind(skeleton: Skeleton3D, skin: Skin, bone: String) -> Transform3D:
	var index := skeleton.find_bone(bone)
	for i in skin.get_bind_count():
		if String(skin.get_bind_name(i)) == bone or (skin.get_bind_name(i).is_empty() and skin.get_bind_bone(i) == index):
			return skin.get_bind_pose(i)
	return skeleton.get_bone_global_rest(index).affine_inverse()
