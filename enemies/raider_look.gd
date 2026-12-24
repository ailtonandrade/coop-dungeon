extends RefCounted
## Aparência dos saqueadores da estrada: corpo e cabeça próprios (tools/escultor/saqueador.py) no
## esqueleto do jogo, com todas as animações dele. Um corpo por função e cabeças sorteadas pelo nome
## do nó, que é o mesmo em todas as máquinas da sala.

## De onde vêm o esqueleto, a pele (poses de ligação) e o tocador de animação.
const RIG := "res://assets/characters/Adventurer.glb"
const OWN := "res://assets/proprios/%s.res"


## `look`: {"body": id do corpo, "heads": [ids das cabeças]}.
static func build(look: Dictionary, seed_name: String) -> Node3D:
	var model := (load(RIG) as PackedScene).instantiate() as Node3D
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var skin: Skin
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin and mesh.name.begins_with("Adventurer"):
			skin = mesh.skin
		mesh.get_parent().remove_child(mesh)
		mesh.free()
	var heads: Array = look.heads
	for id: String in [look.body, heads[absi(seed_name.hash()) % heads.size()]]:
		var part := MeshInstance3D.new()
		part.name = id.to_pascal_case()
		part.mesh = load(OWN % id)
		part.skin = skin
		skeleton.add_child(part)
		part.skeleton = NodePath("..")
	return model
