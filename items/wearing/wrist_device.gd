extends RefCounted
## Montador: dispositivo de pulso ("wristdev"). Abraça o antebraço esquerdo perto do pulso,
## com a tela nas costas do braço, medido para o braço deste personagem.

const DressContext := preload("res://items/wearing/dress_context.gd")
const Gadgets := preload("res://items/gadgets.gd")
const DEFAULT_COLOR := Color(0.3, 0.31, 0.33)
const ARM := "LowerArm.L"
const HAND := "Wrist.L"
## Onde fica no antebraço: 0 = cotovelo, 1 = pulso.
const ALONG := 0.72
const FALLBACK_RADII := Vector2(0.03, 0.026)


static func handles(ctx: DressContext, def: Dictionary) -> bool:
	return def.get("look", "") == "wristdev" and not def.has("model") and ctx.has_bone(ARM) and ctx.has_bone(HAND)


static func dress(ctx: DressContext, def: Dictionary, entry: Dictionary) -> bool:
	var bind := ctx.bind()
	var elbow := bind[ctx.skeleton.find_bone(ARM)].origin
	var wrist := bind[ctx.skeleton.find_bone(HAND)].origin
	var axis := (wrist - elbow).normalized()
	# Costas do braço: o lado de cima, tirando a parte ao longo do braço.
	var back := Vector3.UP - axis * axis.dot(Vector3.UP)
	if back.length() < 0.1:
		back = Vector3.BACK - axis * axis.dot(Vector3.BACK)
	back = back.normalized()
	var frame := Basis(axis.cross(back), axis, back).orthonormalized()
	var center := elbow.lerp(wrist, ALONG)
	var radii := Gadgets.limb_radii(ctx.skeleton, center, frame, FALLBACK_RADII)
	var piece := Gadgets.wrist_device(radii, def.get("color", DEFAULT_COLOR), DressContext.shine(entry))
	ctx.mount_at(ARM, piece, Transform3D(frame, center))
	return true
