@tool
extends Node3D
## Fogo do cenário (tambor, fogueira, carro queimando): labaredas e fumaça em chapas baratas, luz que
## treme e uma área que queima quem encosta (dano leve, hazard.gd). Base em y = 0 do nó.

const Hazard := preload("res://world/hazard.gd")
const FLAME := preload("res://world/materials/fogo.gdshader")
const SMOKE := preload("res://world/materials/fumaca.gdshader")
## Longe disso (m) a luz para de tremer: ninguém repara.
const FLICKER_DISTANCE := 40.0

## Largura e altura das labaredas (m).
@export var size := Vector2(0.55, 1.0)
## Quantas labaredas, espalhadas em `spread` (metade do lado, m).
@export_range(1, 6) var flames := 2
@export var spread := Vector2.ZERO
@export var smoke_height := 7.0
@export var light_range := 8.0
@export var light_energy := 2.6
## Meio tamanho da caixa que queima. Zero = só enfeite.
@export var burn := Vector3(0.45, 0.5, 0.45)

static var _flame_material: ShaderMaterial
static var _smoke_material: ShaderMaterial
static var _quad: QuadMesh

var _light: OmniLight3D
var _phase := 0.0


func _ready() -> void:
	if _quad == null:
		var noise: Texture2D = load("res://assets/proprios/chao_ruido.png")
		_flame_material = ShaderMaterial.new()
		_flame_material.shader = FLAME
		_flame_material.set_shader_parameter("ruido", noise)
		_flame_material.render_priority = 1
		_smoke_material = ShaderMaterial.new()
		_smoke_material.shader = SMOKE
		_smoke_material.set_shader_parameter("ruido", noise)
		_quad = QuadMesh.new()
		_quad.center_offset = Vector3(0, 0.5, 0)
	_phase = fposmod(global_position.x * 0.37 + global_position.z * 0.73, 10.0)
	for i in flames:
		var turn := TAU * i / flames + _phase
		var at := Vector3(cos(turn) * spread.x, 0.0, sin(turn) * spread.y) if flames > 1 else Vector3.ZERO
		var grow := 1.0 - 0.22 * (i % 3)
		_sheet(_flame_material, at, Vector3(size.x, size.y, 1.0) * grow, 60.0, _phase + i * 0.37)
	if smoke_height > 0.0:
		_sheet(_smoke_material, Vector3.UP * size.y * 0.45, Vector3(size.x * 2.0 + smoke_height * 0.34, smoke_height, 1.0), 90.0, _phase)
	if light_range > 0.0:
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.52, 0.20)
		_light.light_energy = light_energy
		_light.omni_range = light_range
		_light.omni_attenuation = 1.3
		_light.distance_fade_enabled = true
		_light.distance_fade_begin = 32.0
		_light.distance_fade_length = 10.0
		_light.position.y = size.y * 0.7 + 0.2
		add_child(_light)
	set_process(_light != null and not Engine.is_editor_hint())
	if burn != Vector3.ZERO and not Engine.is_editor_hint():
		var area := Hazard.new()
		area.damage = GameConfig.FIRE_DAMAGE
		area.interval = GameConfig.HAZARD_INTERVAL
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = burn * 2.0
		shape.shape = box
		shape.position.y = burn.y
		area.add_child(shape)
		add_child(area)


func _sheet(material: ShaderMaterial, at: Vector3, sheet_scale: Vector3, reach: float, phase: float) -> void:
	var sheet := MeshInstance3D.new()
	sheet.mesh = _quad
	sheet.material_override = material
	sheet.position = at
	sheet.scale = sheet_scale
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.visibility_range_end = reach
	sheet.set_instance_shader_parameter("fase", fposmod(phase, 10.0))
	# A chapa gira sozinha no shader: a caixa tem de valer para qualquer lado.
	sheet.custom_aabb = AABB(Vector3(-1.0, 0.0, -sheet_scale.x), Vector3(2.0, 1.1, sheet_scale.x * 2.0))
	add_child(sheet)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(global_position) > FLICKER_DISTANCE * FLICKER_DISTANCE:
		return
	var t := Time.get_ticks_msec() * 0.001 + _phase * 11.0
	_light.light_energy = light_energy * (0.82 + 0.12 * sin(t * 9.1) + 0.10 * sin(t * 15.7 + 1.3) + 0.06 * sin(t * 31.0))
