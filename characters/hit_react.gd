class_name HitReact
extends SkeletonModifier3D
## Tranco físico do golpe por cima de qualquer animação: o tronco, o pescoço e a cabeça dobram
## para o lado que o golpe empurra e voltam numa mola amortecida (passa um pouco e assenta).
## Assim o impacto aparece mesmo correndo ou atacando, sem trocar de animação.

const BONES := {"Abdomen": 0.4, "Torso": 0.3, "Chest": 0.4, "Neck": 0.2, "Head": 0.45}
const STIFFNESS := 170.0
const DAMPING := 13.0
## Dobra máxima (rad) por unidade de peso (a cadeia toda soma ~1,7x isso).
const MAX_ANGLE := 0.55

var _bones := {}  # índice -> peso
## Giro atual (eixo * ângulo) no espaço do esqueleto, e a velocidade dele.
var _angle := Vector3.ZERO
var _speed := Vector3.ZERO


func setup(skeleton: Skeleton3D) -> void:
	for bone_name: String in BONES:
		var bone := skeleton.find_bone(bone_name)
		if bone != -1:
			_bones[bone] = BONES[bone_name]


## Empurrão para `push` (direção no mundo, para onde o golpe joga o corpo); `strength` 0..1.
func kick(push: Vector3, strength: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or push.length_squared() < 0.0001:
		return
	var local := skeleton.global_basis.inverse() * Vector3(push.x, 0.0, push.z).normalized()
	# Empurrado para a frente/trás, dobra em torno do eixo de lado (e vice-versa).
	var axis := Vector3.UP.cross(local).normalized()
	_speed += axis * (9.0 + 14.0 * clampf(strength, 0.0, 1.0))


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	delta = minf(delta, 0.05)
	_speed += (-STIFFNESS * _angle - DAMPING * _speed) * delta
	_angle += _speed * delta
	if _angle.length() > MAX_ANGLE:
		_angle = _angle.normalized() * MAX_ANGLE
	if _angle.length_squared() < 0.00001 and _speed.length_squared() < 0.0001:
		return
	var axis := _angle.normalized()
	var total := _angle.length()
	for bone: int in _bones:
		var global_rotation := skeleton.get_bone_global_pose(bone).basis.orthonormalized()
		var local_axis := (global_rotation.inverse() * axis).normalized()
		var pose := skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, (pose * Quaternion(local_axis, total * float(_bones[bone]))).normalized())
