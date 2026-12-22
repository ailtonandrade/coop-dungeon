extends RefCounted
## Montador: peça com ossos própria (ficha com "Vestir no corpo" e um modelo). Cada malha com
## pele (Skin) do modelo passa a seguir o esqueleto do personagem, ligada pelos nomes dos
## ossos, e dobra junto com as animações.

const DressContext := preload("res://items/wearing/dress_context.gd")


static func handles(_ctx: DressContext, def: Dictionary) -> bool:
	return def.get("wear", false) and def.get("model") is PackedScene


static func dress(ctx: DressContext, def: Dictionary, entry: Dictionary) -> bool:
	var source: Node = def.model.instantiate()
	var shine := DressContext.shine(entry)
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null:
			continue
		var worn := MeshInstance3D.new()
		worn.name = "Veste_" + mesh.name
		worn.mesh = mesh.mesh
		worn.skin = mesh.skin
		for i in mesh.get_surface_override_material_count():
			worn.set_surface_override_material(i, mesh.get_surface_override_material(i))
		worn.set_meta(DressContext.ATTACH_META, true)
		ctx.skeleton.add_child(worn)
		worn.skeleton = NodePath("..")
		if shine != Color.BLACK:
			DressContext.glow(worn, shine)
	source.free()
	return true
