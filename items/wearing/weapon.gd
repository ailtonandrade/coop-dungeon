extends RefCounted
## Montador: arma (encaixes "melee" e "ranged"). Uma peça na mão e outra no coldre; só uma
## aparece por vez (WeaponCarry.set_drawn).

const DressContext := preload("res://items/wearing/dress_context.gd")
const MountPoints := preload("res://items/wearing/mount_points.gd")
const BackRest := preload("res://items/wearing/back_rest.gd")
const GunGrip := preload("res://items/wearing/gun_grip.gd")


static func handles(_ctx: DressContext, def: Dictionary) -> bool:
	return WeaponCarry.WEAPON_SLOTS.has(def.get("slot", "")) and not MountPoints.of(def).is_empty()


static func dress(ctx: DressContext, def: Dictionary, entry: Dictionary) -> bool:
	var mount := MountPoints.of(def)
	var slot_name: String = def.slot
	var hand: BoneAttachment3D = null
	var grip: Variant = null
	# Arma de fogo sem encaixe próprio na ficha: punho na palma, cano como a captura de mira aponta.
	if GunGrip.handles(String(def.get("look", ""))) and not def.has("mount"):
		grip = GunGrip.local_mount(ctx.skeleton, String(def.get("look", "")))
	if grip is Transform3D:
		hand = ctx.mount(GunGrip.HAND, ctx.build(entry), grip)
	else:
		hand = ctx.attach(ctx.pose, mount[0], ctx.build(entry), mount[1], mount[2])
	if hand:
		hand.set_meta("weapon_slot", slot_name)
		hand.set_meta("weapon_pose", "hand")
	var holster := WeaponCarry.holster_of(def)
	if not holster.is_empty():
		var stowed := ctx.build(entry)
		var fix := WeaponCarry.axis_fix(def)
		if fix != Vector3.ZERO:
			for child in stowed.get_children():
				(child as Node3D).transform = Transform3D(Basis.from_euler(fix * PI / 180.0), Vector3.ZERO) * (child as Node3D).transform
		# Nas costas, o lugar é medido: encostada no corpo ou, com mochila, em pé no lado dela.
		var rest: Variant = null
		if WeaponCarry.on_back(def):
			var id := String(entry.get("id", ""))
			if ctx.pack.is_empty():
				rest = BackRest.seat(ctx, holster[0], id, stowed, holster[2])
			else:
				rest = BackRest.beside(ctx.pack, id, stowed, WeaponCarry.side_of(def))
		var back: BoneAttachment3D = null
		if rest is Transform3D:
			back = ctx.mount_at(holster[0], stowed, rest)
		else:
			back = ctx.attach(ctx.pose, holster[0], stowed, holster[1], holster[2])
		if back:
			back.set_meta("weapon_slot", slot_name)
			back.set_meta("weapon_pose", "holster")
	return true
