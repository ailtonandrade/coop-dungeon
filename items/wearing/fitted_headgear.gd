extends RefCounted
## Montador: capacete, boné e gorro com modelo próprio (esticado para a cabeça medida) e capacete,
## capuz e máscara sem modelo. Modelados para a cabeça deste
## personagem (Headgear: sem furar no cabelo nem flutuar) e presos no osso da cabeça.

const DressContext := preload("res://items/wearing/dress_context.gd")
const Headgear := preload("res://items/headgear.gd")
const DEFAULT_COLOR := Color(0.72, 0.74, 0.78)


static func handles(ctx: DressContext, def: Dictionary) -> bool:
	var look: String = def.get("look", "")
	if not ctx.has_bone("Head") or def.has("mount"):
		return false
	return Headgear.MODEL_SHELLS.has(look) if def.has("model") else look in Headgear.LOOKS


static func dress(ctx: DressContext, def: Dictionary, entry: Dictionary) -> bool:
	var fit := ctx.head_fit()
	if fit.is_empty():
		# Cabeça sem malha medível: fica com o encaixe da tabela (accessory.gd).
		return false
	if def.has("model"):
		var piece := ctx.build(entry)
		piece.name = "Capacete"
		ctx.mount_at("Head", piece, Headgear.model_transform(fit))
		Headgear.tuck_hair(ctx.skeleton, def.look, fit)
		return true
	var gear := Headgear.build(def.look, fit, def.get("color", DEFAULT_COLOR), DressContext.shine(entry))
	ctx.mount_at("Head", gear, Transform3D.IDENTITY)
	Headgear.tuck_hair(ctx.skeleton, def.look, fit)
	return true
