extends RefCounted
## Montador: armadura de corpo sem modelo próprio (colete, armadura, calça, bota). A peça é a
## própria pele da região, um pouco para fora (OutfitShell): tem o formato do corpo e dobra
## junto. Detalhes por cima (ombreiras, cinto, bolsos) vêm da pele ou de caixinhas coladas.
##
## Montador = script com handles(ctx, def) e dress(ctx, def, entry) (veja mounters.gd).

const DressContext := preload("res://items/wearing/dress_context.gd")
const OutfitShell := preload("res://items/outfit_shell.gd")

## Tipos feitos da pele do corpo.
const LOOKS := ["vest", "plate", "legs", "boots"]
## Espessura da roupa feita da pele do corpo (OutfitShell), por tipo.
const SHELL_THICKNESS := {"vest": 0.022, "plate": 0.038, "legs": 0.016, "boots": 0.03}
## Ombreira: quanto passa da armadura.
const PAULDRON_EXTRA := 0.03
const DEFAULT_COLOR := Color(0.72, 0.74, 0.78)
const STRAP_COLOR := Color(0.2, 0.16, 0.12)


static func handles(_ctx: DressContext, def: Dictionary) -> bool:
	return LOOKS.has(def.get("look", "")) and not def.has("model")


static func dress(ctx: DressContext, def: Dictionary, entry: Dictionary) -> bool:
	var look: String = def.look
	var color: Color = def.get("color", DEFAULT_COLOR)
	var metal := color.s < 0.2
	var main := material(color, metal, DressContext.shine(entry))
	var dark := material(color.darkened(0.3), metal, Color.BLACK)
	var strap := material(STRAP_COLOR, false, Color.BLACK)
	var shell := OutfitShell.make(ctx.skeleton, look, SHELL_THICKNESS.get(look, 0.02), main)
	if shell and look in ["vest", "plate"]:
		# Colete/armadura por cima da calça.
		shell.sorting_offset = 0.01
	match look:
		"plate":
			# Ombreiras: a pele do ombro bem engrossada (formato do ombro, dobra junto).
			var pauldron := OutfitShell.make(ctx.skeleton, "pauldron", SHELL_THICKNESS.plate + PAULDRON_EXTRA, dark)
			if pauldron:
				pauldron.sorting_offset = 0.02
		"legs":
			# Cinto e bolsos laterais na coxa: caixinhas coladas na pele (SkinGlue).
			_segment(ctx, "UpperLeg.L", "UpperLeg.L", "UpperLeg.R", -0.25, 1.25, Vector3(0.05, 0, 0.27), strap, Vector3(0, 0.05, 0))
			for side: String in ["L", "R"]:
				var outward := 0.085 if side == "L" else -0.085
				_segment(ctx, "UpperLeg." + side, "UpperLeg." + side, "LowerLeg." + side, 0.3, 0.55, Vector3(0.05, 0, 0.11), dark, Vector3(outward, 0, 0))
	# Bota: só a pele do pé engrossada (uma sola solta numa caixa ficava torta).
	return true


## Material de armadura: lata/aço enferrujado quando a cor é cinza, senão lona/couro sujo.
static func material(color: Color, metal: bool, glow: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.45 if metal else 0.9
	result.metallic = 0.55 if metal else 0.0
	result.albedo_texture = load("res://world/textures/cano_enferrujado.png" if metal else "res://world/textures/sujeira.png")
	result.uv1_triplanar = true
	result.uv1_scale = Vector3.ONE * 3.0
	if glow != Color.BLACK:
		result.emission_enabled = true
		result.emission = glow
		result.emission_energy_multiplier = 0.35
	return result


## Caixa ao longo do osso: de `from_t` a `to_t` do caminho entre os ossos `a` e `b` (na pose de
## parado), presa em `bone` e colada na pele no fim (ctx.glued). `size` = largura,
## (comprimento automático), profundidade.
static func _segment(ctx: DressContext, bone: String, a: String, b: String, from_t: float, to_t: float,
		size: Vector3, box_material: Material, offset := Vector3.ZERO) -> void:
	var bone_index := ctx.skeleton.find_bone(bone)
	var ia := ctx.skeleton.find_bone(a)
	var ib := ctx.skeleton.find_bone(b)
	if bone_index == -1 or ia == -1 or ib == -1:
		return
	var start := ctx.pose[ia].origin.lerp(ctx.pose[ib].origin, from_t)
	var end := ctx.pose[ia].origin.lerp(ctx.pose[ib].origin, to_t)
	var axis := end - start
	var length := maxf(axis.length(), 0.04)
	var up := axis.normalized() if axis.length() > 0.001 else Vector3.UP
	var forward := (Vector3.BACK - up * up.dot(Vector3.BACK)).normalized()
	if forward.length() < 0.1:
		forward = Vector3.FORWARD
	var right := up.cross(forward).normalized()
	var basis := Basis(right, up, right.cross(up)).orthonormalized()
	var center := (start + end) / 2.0 + offset
	var piece := Node3D.new()
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(size.x, length, size.z)
	mesh.mesh = box
	mesh.material_override = box_material
	piece.add_child(mesh)
	ctx.glued.append(ctx.mount(bone, piece, ctx.pose[bone_index].affine_inverse() * Transform3D(basis, center)))
