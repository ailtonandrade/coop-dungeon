extends RefCounted
## Montador: qualquer peça com encaixe (da ficha ou da tabela MountPoints) que nenhum montador
## mais específico pegou: bolsa, mochila, chapéu importado, amuleto antigo. É o último da lista.

const DressContext := preload("res://items/wearing/dress_context.gd")
const MountPoints := preload("res://items/wearing/mount_points.gd")
const OutfitShell := preload("res://items/outfit_shell.gd")

## Maior medida que um chapéu importado pode ter na cabeça (metros).
const HEAD_FIT := 0.32
## Amuleto antigo: distância da pele do peito (fica por cima do colete mais grosso).
const AMULET_GAP := 0.05
## Encaixam pela pose da malha (cabeça reta), não pela de parado: lá a cabeça inclina e o
## chapéu ficava torto.
const BODY_SLOTS := ["head", "amulet", "neck"]
const BODY_LOOKS := ["hood", "helmet", "hardhat", "gasmask", "riot", "amulet", "hat"]


static func handles(_ctx: DressContext, def: Dictionary) -> bool:
	return not MountPoints.of(def).is_empty()


static func dress(ctx: DressContext, def: Dictionary, entry: Dictionary) -> bool:
	var mount := MountPoints.of(def)
	var piece := ctx.build(entry)
	# Chapéu importado sem encaixe próprio na ficha: cabe na cabeça, apoiado no topo.
	if def.get("slot", "") == "head" and def.has("model") and not def.has("mount"):
		_fit_on_head(piece)
	if not (mount[0] in ["Head", "Neck", "Chest"] and fits_body(def)):
		ctx.attach(ctx.pose, mount[0], piece, mount[1], mount[2])
		return true
	var bind := ctx.bind()
	if def.get("look", "") == "amulet" and ctx.has_bone("Chest"):
		# Pendurado no peito, por cima da roupa (no pescoço sumia dentro do colete).
		var neck := bind[ctx.skeleton.find_bone("Neck")].origin if ctx.has_bone("Neck") else Vector3(0, 1.45, 0)
		var front := OutfitShell.chest_front(ctx.skeleton, neck.y - 0.17)
		var chest := bind[ctx.skeleton.find_bone("Chest")].origin
		ctx.attach(bind, "Chest", piece, front + Vector3(0, 0, AMULET_GAP) - chest, Vector3.ZERO)
		return true
	ctx.attach(bind, mount[0], piece, mount[1], mount[2])
	return true


## Acessório que encaixa no corpo pela pose da malha.
static func fits_body(def: Dictionary) -> bool:
	return def.get("slot", "") in BODY_SLOTS or def.get("look", "") in BODY_LOOKS


## Encolhe (ou aumenta) o modelo para caber em HEAD_FIT e põe a base dele no ponto de encaixe.
static func _fit_on_head(piece: Node3D) -> void:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		var local := _transform_to(piece, mesh) * mesh.get_aabb()
		box = local if first else box.merge(local)
		first = false
	var biggest := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if first or biggest <= 0.0001:
		return
	var factor := HEAD_FIT / biggest
	var holder := Node3D.new()
	for child in piece.get_children():
		piece.remove_child(child)
		holder.add_child(child)
	holder.scale = Vector3.ONE * factor
	holder.position = -Vector3(box.get_center().x, box.position.y + box.size.y * 0.25, box.get_center().z) * factor
	piece.add_child(holder)


static func _transform_to(ancestor: Node3D, node: Node3D) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var current: Node = node
	while current and current != ancestor:
		if current is Node3D:
			xform = (current as Node3D).transform * xform
		current = current.get_parent()
	return xform
