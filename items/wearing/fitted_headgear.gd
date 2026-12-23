extends RefCounted
## Montador: capacete, capuz, máscara sem modelo próprio. Modelados para a cabeça deste
## personagem (Headgear: sem furar no cabelo nem flutuar) e presos no osso da cabeça.

const DressContext := preload("res://items/wearing/dress_context.gd")
const Headgear := preload("res://items/headgear.gd")
const DEFAULT_COLOR := Color(0.72, 0.74, 0.78)


static func handles(ctx: DressContext, def: Dictionary) -> bool:
	return def.get("look", "") in Headgear.LOOKS and not def.has("model") and ctx.has_bone("Head")


static func dress(ctx: DressContext, def: Dictionary, entry: Dictionary) -> bool:
	var fit := ctx.head_fit()
	if fit.is_empty():
		# Cabeça sem malha medível: fica com o encaixe da tabela (accessory.gd).
		return false
	var gear := Headgear.build(def.look, fit, def.get("color", DEFAULT_COLOR), DressContext.shine(entry))
	ctx.mount_at("Head", gear, Transform3D.IDENTITY)
	Headgear.tuck_hair(ctx.skeleton, def.look, fit)
	return true
