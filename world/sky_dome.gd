extends MeshInstance3D
## O céu do mundo (ceu.gdshader): uma esfera em volta da câmera, pintada com as cores do relógio.
## `paint` é chamado pelo DayNight sempre que a luz muda.

const SHADER := preload("res://world/materials/ceu.gdshader")

var _material := ShaderMaterial.new()


func _init() -> void:
	name = "Ceu"
	add_to_group("sky_dome")
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 24
	ball.rings = 12
	mesh = ball
	_material.shader = SHADER
	_material.render_priority = -100
	_material.set_shader_parameter("ruido", load("res://assets/proprios/chao_ruido.png"))
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Desenhada no infinito: nunca some por distância nem por estar fora da tela.
	custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)


func _ready() -> void:
	# O alcance de visão por tamanho (Graphics) não vale para o céu.
	visibility_range_end = 0.0
	remove_meta(Graphics.RANGE_META)


func paint(top: Color, horizon: Color, sun: DirectionalLight3D, night: float, rain: float) -> void:
	_material.set_shader_parameter("alto", top)
	_material.set_shader_parameter("horizonte", horizon)
	_material.set_shader_parameter("sol_cor", sun.light_color)
	_material.set_shader_parameter("sol_forca", sun.light_energy)
	_material.set_shader_parameter("sol_direcao", sun.basis.z)
	_material.set_shader_parameter("noite", night)
	_material.set_shader_parameter("chuva", rain)
