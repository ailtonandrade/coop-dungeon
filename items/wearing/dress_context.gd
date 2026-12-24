extends RefCounted
## O que um montador (items/wearing/*.gd) recebe para vestir uma peça num personagem: o
## esqueleto, as duas poses de referência e o que as peças já vestidas deixaram anotado.
## Criado uma vez por `ItemVisuals.dress` e passado para cada montador.

const OutfitShell := preload("res://items/outfit_shell.gd")
const Headgear := preload("res://items/headgear.gd")

## Marca dos nós que são equipamento (tirados ao vestir de novo).
const ATTACH_META := "equipment_piece"

var skeleton: Skeleton3D
## Pose de parado (1º quadro de "Idle"): armas e encaixes da tabela foram ajustados nela.
var pose: Array[Transform3D]
## Peças presas em osso que a cola de pele (SkinGlue) ajusta no fim do vestir.
var glued: Array[Node] = []
## Partes do corpo ("body", "legs", "feet") escondidas por baixo de alguma peça.
var hidden := {}
## Mochila já vestida: {id, piece: o modelo, at: lugar no esqueleto (pose da malha)}. Vazio = sem mochila
## (as armas das costas vão para o lado dela).
var pack := {}

var _bind: Array[Transform3D] = []
var _head_fit := {}


func _init(target: Skeleton3D, reference: Array[Transform3D]) -> void:
	skeleton = target
	pose = reference


## Pose em que a malha foi feita (cabeça reta, peito sem a inclinação de parado): a certa para
## peças que encostam na pele. Calculada uma vez.
func bind() -> Array[Transform3D]:
	if _bind.is_empty():
		_bind = OutfitShell.bind_pose(skeleton, pose)
	return _bind


## Medidas da cabeça deste personagem (Headgear.measure), calculadas uma vez. Vazio = sem cabeça.
func head_fit() -> Dictionary:
	if _head_fit.is_empty() and skeleton.find_bone("Head") != -1:
		_head_fit = Headgear.measure(skeleton, bind())
	return _head_fit


func has_bone(bone: String) -> bool:
	return skeleton.find_bone(bone) != -1


## Modelo 3D do item (o mesmo do chão). Carregado na hora: item_visuals carrega os montadores.
func build(entry: Dictionary) -> Node3D:
	return load("res://items/item_visuals.gd").build(entry)


## Prende `piece` no osso com posição relativa ao osso na pose `reference` (pose ou bind()).
func attach(reference: Array[Transform3D], bone: String, piece: Node3D, offset: Vector3,
		rotation_deg: Vector3) -> BoneAttachment3D:
	var index := skeleton.find_bone(bone)
	if index == -1:
		piece.free()
		return null
	var rest := reference[index]
	var wanted := Transform3D(Basis.from_euler(rotation_deg * PI / 180.0), rest.origin + offset)
	return mount(bone, piece, rest.affine_inverse() * wanted)


## Prende `piece` no osso onde ela fica em `wanted` (espaço do esqueleto, pose da malha).
func mount_at(bone: String, piece: Node3D, wanted: Transform3D) -> BoneAttachment3D:
	var index := skeleton.find_bone(bone)
	if index == -1:
		piece.free()
		return null
	return mount(bone, piece, bind()[index].affine_inverse() * wanted)


## Prende `piece` no osso com `local` já no espaço do osso.
func mount(bone: String, piece: Node3D, local: Transform3D) -> BoneAttachment3D:
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone
	attachment.set_meta(ATTACH_META, true)
	skeleton.add_child(attachment)
	piece.transform = local
	attachment.add_child(piece)
	return attachment


## Cor do brilho da raridade (preto = item comum, sem brilho).
static func shine(entry: Dictionary) -> Color:
	return ItemDB.rarity_color(entry) if entry.get("rarity", "common") != "common" else Color.BLACK


## Brilho da raridade por cima dos materiais de um modelo.
static func glow(root: Node, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(color, 0.18)
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for mesh: MeshInstance3D in meshes:
		mesh.material_overlay = material
