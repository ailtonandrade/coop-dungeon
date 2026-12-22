extends RefCounted
## Montador: chip implantado ("chip"). Fica sob a pele da nuca; por fora só aparece o
## encaixe com o LED, colado na nuca, logo abaixo da cabeça (some sob cabelo comprido).

const DressContext := preload("res://items/wearing/dress_context.gd")
const Gadgets := preload("res://items/gadgets.gd")
const DEFAULT_COLOR := Color(0.9, 0.2, 0.3)
## Tamanho do encaixe na nuca em relação ao chip solto.
const BODY_SCALE := 0.7
## Quanto abaixo da base do crânio fica o encaixe (m).
const BELOW_SKULL := 0.02


static func handles(ctx: DressContext, def: Dictionary) -> bool:
	return def.get("look", "") == "chip" and not def.has("model") and ctx.has_bone("Neck")


static func dress(ctx: DressContext, def: Dictionary, entry: Dictionary) -> bool:
	var fit := ctx.head_fit()
	if fit.is_empty():
		return false
	var height: float = fit.base - BELOW_SKULL
	var nape := _nape(ctx, Vector3(fit.cx, height, fit.cz))
	var piece := Gadgets.chip(def.get("color", DEFAULT_COLOR), DressContext.shine(entry))
	# Frente do chip (+Y) virada para trás (-Z): deitado na nuca.
	var facing := Basis(Vector3.RIGHT, -PI / 2.0)
	ctx.mount_at("Neck", piece, Transform3D(facing.scaled(Vector3.ONE * BODY_SCALE), nape))
	return true


## Ponto da pele mais atrás na altura de `center` (perto do meio do pescoço).
static func _nape(ctx: DressContext, center: Vector3) -> Vector3:
	var best := center + Vector3(0, 0, -0.06)
	for mesh: MeshInstance3D in ctx.skeleton.find_children("*", "MeshInstance3D", false, false):
		if mesh.mesh == null or mesh.skin == null or mesh.has_meta(DressContext.ATTACH_META):
			continue
		for surface in mesh.mesh.get_surface_count():
			for vertex: Vector3 in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var at := mesh.transform * vertex
				if absf(at.x - center.x) < 0.025 and absf(at.y - center.y) < 0.02 and at.z < best.z:
					best = at
	return best + Vector3(0, 0, -0.002)
