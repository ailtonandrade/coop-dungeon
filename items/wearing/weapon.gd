extends RefCounted
## Montador: arma (encaixes "melee" e "ranged"). Uma peça na mão e outra no coldre; só uma
## aparece por vez (WeaponCarry.set_drawn).

const DressContext := preload("res://items/wearing/dress_context.gd")
const MountPoints := preload("res://items/wearing/mount_points.gd")
const TwoHandGrip := preload("res://items/wearing/two_hand_grip.gd")
## Armas compridas: seguradas com as duas mãos (encaixe calculado por TwoHandGrip).
const LONG_GUN_LOOKS := ["rifle", "shotgun", "crossbow"]


static func handles(_ctx: DressContext, def: Dictionary) -> bool:
	return WeaponCarry.WEAPON_SLOTS.has(def.get("slot", "")) and not MountPoints.of(def).is_empty()


static func dress(ctx: DressContext, def: Dictionary, entry: Dictionary) -> bool:
	var mount := MountPoints.of(def)
	var slot_name: String = def.slot
	var hand: BoneAttachment3D = null
	var grip: Variant = null
	if LONG_GUN_LOOKS.has(String(def.get("look", ""))) and not def.has("mount"):
		grip = TwoHandGrip.local_mount(ctx.skeleton)
	if grip is Transform3D:
		hand = ctx.mount(TwoHandGrip.HAND, ctx.build(entry), grip)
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
		var back := ctx.attach(ctx.pose, holster[0], stowed, holster[1], holster[2])
		if back:
			back.set_meta("weapon_slot", slot_name)
			back.set_meta("weapon_pose", "holster")
	return true
