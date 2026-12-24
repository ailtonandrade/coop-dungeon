extends RefCounted
## Montadores de peças no corpo, na ordem em que são tentados: o primeiro que aceita a ficha
## (handles) veste (dress). Se dress devolver false, o próximo tenta (ex.: cabeça sem malha
## medível cai no encaixe da tabela).
##
## Para um tipo novo de peça: escreva um script em items/wearing/ com
##     static func handles(ctx: DressContext, def: Dictionary) -> bool
##     static func dress(ctx: DressContext, def: Dictionary, entry: Dictionary) -> bool
## e ponha na lista ORDER, antes do accessory (que pega tudo o que tem encaixe).

const DressContext := preload("res://items/wearing/dress_context.gd")

const ORDER := [
	preload("res://items/wearing/armor_from_skin.gd"),
	preload("res://items/wearing/fitted_headgear.gd"),
	preload("res://items/wearing/skinned_model.gd"),
	preload("res://items/wearing/backpack.gd"),
	preload("res://items/wearing/weapon.gd"),
	preload("res://items/wearing/implant.gd"),
	preload("res://items/wearing/wrist_device.gd"),
	preload("res://items/wearing/accessory.gd"),
]


## Veste uma peça (`def` = ficha do item, `entry` = o item com raridade etc.).
static func dress(ctx: DressContext, def: Dictionary, entry: Dictionary) -> void:
	for mounter: Script in ORDER:
		if mounter.handles(ctx, def) and mounter.dress(ctx, def, entry):
			return
