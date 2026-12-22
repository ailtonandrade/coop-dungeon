extends RefCounted
## Modelos dos aparelhos que o herói carrega no corpo: o chip implantado ("chip") e o
## dispositivo de pulso ("wristdev"). Feitos em código, sem arquivo de modelo.
## Também mede o braço do personagem, para o dispositivo abraçar o antebraço.

const DEVICE_SCREEN := Color(0.35, 1.0, 0.72)
const BOARD := Color(0.08, 0.22, 0.14)
const GOLD := Color(0.85, 0.66, 0.3)
const RUBBER := Color(0.1, 0.1, 0.11)
## Folga entre a pulseira e a pele (m).
const WRIST_GAP := 0.004


## Chip: placa pequena com o processador, os contatos dourados e um LED na cor do item.
## Deitado no plano XZ, frente para +Y.
static func chip(color: Color, shine: Color) -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3(0.05, 0.004, 0.032), Vector3.ZERO, _material(BOARD, 0.6, 0.0, shine))
	_box(root, Vector3(0.022, 0.005, 0.018), Vector3(-0.006, 0.004, 0.0), _material(RUBBER, 0.4, 0.2))
	for i in 6:
		_box(root, Vector3(0.004, 0.002, 0.007), Vector3(-0.02 + i * 0.008, 0.003, -0.0145), _material(GOLD, 0.3, 0.9))
	_box(root, Vector3(0.007, 0.004, 0.007), Vector3(0.016, 0.004, 0.006), _light(color))
	return root


## Dispositivo de pulso para um antebraço de raios `radii` (x = lado, y = costas do braço).
## Eixo do braço em +Y (para a mão), costas do braço em +Z: pulseira de borracha em volta e,
## por cima, a caixa com a tela acesa, um botão giratório e duas teclas.
static func wrist_device(radii: Vector2, color: Color, shine: Color) -> Node3D:
	var root := Node3D.new()
	var rx := radii.x + WRIST_GAP
	var rz := radii.y + WRIST_GAP
	var strap := MeshInstance3D.new()
	var band := CylinderMesh.new()
	band.top_radius = 1.0
	band.bottom_radius = 1.0
	band.height = 0.045
	band.radial_segments = 18
	band.rings = 1
	strap.mesh = band
	strap.scale = Vector3(rx + 0.004, 1.0, rz + 0.004)
	strap.material_override = _material(RUBBER, 0.8, 0.0)
	root.add_child(strap)
	var case_material := _material(color, 0.5, 0.4, shine)
	var top := rz + 0.004
	_box(root, Vector3(0.044, 0.056, 0.016), Vector3(0, 0, top + 0.008), case_material)
	_box(root, Vector3(0.034, 0.038, 0.002), Vector3(0, 0.004, top + 0.0165), _light(DEVICE_SCREEN))
	_box(root, Vector3(0.008, 0.006, 0.004), Vector3(-0.01, -0.022, top + 0.017), _material(RUBBER, 0.5, 0.0))
	_box(root, Vector3(0.008, 0.006, 0.004), Vector3(0.01, -0.022, top + 0.017), _material(RUBBER, 0.5, 0.0))
	var knob := MeshInstance3D.new()
	var dial := CylinderMesh.new()
	dial.top_radius = 0.007
	dial.bottom_radius = 0.007
	dial.height = 0.008
	knob.mesh = dial
	knob.rotation_degrees = Vector3(0, 0, 90)
	knob.position = Vector3(0.026, 0.008, top + 0.008)
	knob.material_override = _material(GOLD.darkened(0.3), 0.4, 0.8)
	root.add_child(knob)
	return root


## Raios do membro (lado, costas) no ponto `center`, no referencial `frame` (y = eixo do membro,
## z = costas): o maior afastamento da pele numa fatia fina em volta do eixo. Pele = malhas do
## corpo no espaço do esqueleto (pose da malha). Sem pele por perto, `fallback`.
static func limb_radii(skeleton: Skeleton3D, center: Vector3, frame: Basis, fallback: Vector2) -> Vector2:
	var radii := Vector2.ZERO
	var inverse := frame.inverse()
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false, false):
		if mesh.mesh == null or mesh.skin == null or mesh.has_meta("equipment_piece"):
			continue
		for surface in mesh.mesh.get_surface_count():
			for vertex: Vector3 in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var local := inverse * (mesh.transform * vertex - center)
				if absf(local.y) > 0.015 or Vector2(local.x, local.z).length() > 0.09:
					continue
				radii = Vector2(maxf(radii.x, absf(local.x)), maxf(radii.y, absf(local.z)))
	return radii if radii.x > 0.01 and radii.y > 0.01 else fallback


static func _light(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.6
	return material


static func _material(color: Color, roughness: float, metallic: float, glow := Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if glow != Color.BLACK:
		material.emission_enabled = true
		material.emission = glow
		material.emission_energy_multiplier = 0.35
	return material


static func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = pos
	parent.add_child(mesh)
