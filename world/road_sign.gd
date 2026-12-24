@tool
extends Node3D
## Placa de estrada: chapa verde (ou laranja, de aviso) em dois canos, com até duas linhas e uma seta.
## Origem no chão, a frente é +Z. Dá para pôr no /editar e mudar o texto no Inspector.

@export_multiline var text := "LAB 4":
	set(value):
		text = value
		_rebuild()
## Para onde a seta aponta, para quem lê a placa.
@export_enum("nenhuma", "esquerda", "direita", "frente") var arrow := "direita":
	set(value):
		arrow = value
		_rebuild()
@export_enum("estrada", "aviso") var style := "estrada":
	set(value):
		style = value
		_rebuild()
@export var size := Vector2(2.8, 1.2):
	set(value):
		size = value
		_rebuild()

const COLORS := {"estrada": Color(0.10, 0.24, 0.17), "aviso": Color(0.62, 0.30, 0.07)}
const TOP := 3.1


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for child in get_children(true):
		child.free()
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.30, 0.27, 0.24)
	metal.roughness = 0.8
	metal.metallic = 0.4
	var paint := StandardMaterial3D.new()
	paint.albedo_color = COLORS[style]
	paint.roughness = 0.75
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.80, 0.78, 0.70)
	white.roughness = 0.7
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.08, TOP, 0.08), Vector3(side * size.x * 0.36, TOP * 0.5, -0.06), metal)
	var middle := Vector3(0, TOP - size.y * 0.5, 0)
	_box(Vector3(size.x, size.y, 0.04), middle, white)
	_box(Vector3(size.x - 0.08, size.y - 0.08, 0.05), middle, paint)
	var room := size.x - 0.3
	var shift := 0.0
	if arrow != "nenhuma":
		room -= 0.6
		shift = 0.32 if arrow == "esquerda" else -0.32
		var spot := middle + Vector3(-signf(shift) * (size.x * 0.5 - 0.42), 0, 0.08)
		var turn: float = {"esquerda": PI * 0.5, "direita": -PI * 0.5, "frente": 0.0}[arrow]
		var head := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.42, 0.28, 0.01)
		head.mesh = prism
		head.material_override = white
		head.transform = Transform3D(Basis(Vector3.BACK, turn), spot + Basis(Vector3.BACK, turn) * Vector3(0, 0.14, 0))
		head.set_meta(Graphics.TIER_META, ["structure", 0.0])
		add_child(head, false, Node.INTERNAL_MODE_FRONT)
		var tail := _box(Vector3(0.14, 0.28, 0.01), spot, white)
		tail.transform = Transform3D(Basis(Vector3.BACK, turn), spot + Basis(Vector3.BACK, turn) * Vector3(0, -0.13, 0))
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.outline_size = 0
	label.modulate = Color(0.88, 0.86, 0.78)
	label.shaded = true
	label.double_sided = false
	var lines := text.split("\n")
	var longest := 1
	for line in lines:
		longest = maxi(longest, line.length())
	# Cabe na chapa: pela largura (letra ≈ 0,62 da altura) e pela altura das linhas.
	label.pixel_size = minf(room / (longest * 96.0 * 0.62), (size.y - 0.24) / (lines.size() * 96.0 * 1.35))
	label.position = middle + Vector3(shift, 0, 0.09)
	label.set_meta(Graphics.TIER_META, ["structure", 0.0])
	add_child(label, false, Node.INTERNAL_MODE_FRONT)


func _box(dimensions: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	model.mesh = box
	model.material_override = material
	model.position = at
	# Pequena, mas some junto com a placa inteira.
	model.set_meta(Graphics.TIER_META, ["structure", 0.0])
	add_child(model, false, Node.INTERNAL_MODE_FRONT)
	return model
