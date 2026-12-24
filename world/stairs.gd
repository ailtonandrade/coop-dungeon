extends StaticBody3D
## Escada de degraus que se sobe andando. O corpo anda numa rampa invisível, rente às quinas dos degraus
## (subir degrau por degrau com a cápsula dá um tranco em cada um), e os pés pisam nos degraus de
## verdade, que ela informa (LocomotionFeel). A rampa fica numa camada só dela: mira, câmera e escalada
## continuam enxergando os degraus.
## Origem: no piso, embaixo da quina do primeiro degrau, no meio da largura. Sobe para -Z.
## Carregada por caminho (sem class_name).

## Sobra do pé (parte do degrau) para trás da quina ao subir e para a frente ao descer.
const FOOT_SHIFT := 0.22
## Grossura da rampa (m).
const PLATE := 0.3
## Quanto a rampa passa acima das quinas (m): rente a elas, a quina segura o corpo.
const CLEAR := 0.03

@export var steps := 12
@export var rise := 0.25
@export var run := 0.29
@export var width := 0.95


func _ready() -> void:
	collision_layer = GameConfig.LAYER_STAIRS
	collision_mask = 0
	var points := PackedVector3Array()
	for x: float in [-width * 0.5, width * 0.5]:
		for end: Vector2 in [Vector2(run * (1.0 + CLEAR / rise), 0.0), Vector2(-(steps - 1) * run, steps * rise + CLEAR)]:
			points.append(Vector3(x, end.y, end.x))
			points.append(Vector3(x, end.y - PLATE, end.x))
	var plate := ConvexPolygonShape3D.new()
	plate.points = points
	var shape := CollisionShape3D.new()
	shape.shape = plate
	add_child(shape)


## Para onde ela sobe (no plano, no mundo).
func uphill() -> Vector3:
	return Combat.flat(-global_basis.z).normalized()


## Onde o pé pisa no degrau que está embaixo de `at`, andando para `way`. Fora dela: Vector3.INF, ou o
## degrau da ponta com `nearest`.
func tread(at: Vector3, way: Vector3, nearest := false) -> Vector3:
	var local := to_local(at)
	var index := floori(-local.z / run)
	if nearest:
		index = clampi(index, 0, steps - 1)
	elif index < 0 or index >= steps or absf(local.x) > width * 0.5 + 0.1:
		return Vector3.INF
	var along := 0.5 - FOOT_SHIFT * way.dot(uphill())
	return to_global(Vector3(clampf(local.x, -width * 0.5 + 0.08, width * 0.5 - 0.08), (index + 1) * rise, -(index + along) * run))
