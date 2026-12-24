extends RefCounted
## Material de um modelo próprio: cor, normal e ORM (sombra, aspereza, metal) assados pelo escultor.

const OUT := "res://assets/proprios/"


static func make(skin: String, tint := Color.WHITE) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.resource_name = skin
	material.albedo_color = tint
	material.albedo_texture = load(OUT + skin + "_cor.png")
	material.normal_enabled = true
	material.normal_texture = load(OUT + skin + "_normal.png")
	var orm: Texture2D = load(OUT + skin + "_orm.png")
	material.ao_enabled = true
	material.ao_texture = orm
	material.ao_light_affect = 0.4
	material.roughness_texture = orm
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	material.metallic = 1.0
	material.metallic_texture = orm
	material.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	return material
