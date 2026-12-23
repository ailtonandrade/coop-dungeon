extends SkeletonModifier3D
## Braços firmes no ar: num pulo ou numa queda, os braços continuam de onde estavam e seguem o
## clipe devagar, com o pulso travado, em vez de trocarem de vez o balanço da corrida pelo do
## clipe (a arma dava um "flick" e os braços abriam). Arma comprida: os dois braços ficam como
## estavam, segurando ela. No chão, volta suave para a animação.
## Quem liga é o animador, pela ação que está tocando. Carregado pelo caminho (sem class_name).

const ARM := ["Shoulder.", "UpperArm.", "LowerArm."]
const WRIST := "Wrist."
## Quanto o braço se aproxima do clipe por segundo, no ar (1/s).
const FOLLOW := 1.6
## Tempo (s) para devolver os braços à animação depois do pouso.
const RETURN_TIME := 0.3

## No ar (pulo, queda).
var airborne := false
## Segurando arma comprida: os braços não seguem o clipe.
var two_handed := false
var _arm: Array[int] = []
var _wrists: Array[int] = []
var _held := {}
var _weight := 0.0


func setup(skeleton: Skeleton3D) -> void:
	for side: String in ["L", "R"]:
		for part: String in ARM:
			_arm.append(skeleton.find_bone(part + side))
		_wrists.append(skeleton.find_bone(WRIST + side))
	_arm.erase(-1)
	_wrists.erase(-1)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if airborne:
		_weight = 1.0
	else:
		_weight = move_toward(_weight, 0.0, delta / RETURN_TIME)
	if _weight == 0.0:
		# No chão só guarda a pose que apareceu, para o próximo pulo partir dela.
		for bone: int in _arm + _wrists:
			_held[bone] = skeleton.get_bone_pose_rotation(bone)
		return
	var follow := 0.0 if two_handed else 1.0 - exp(-FOLLOW * delta)
	for bone: int in _arm:
		_hold(skeleton, bone, follow)
	for bone: int in _wrists:
		_hold(skeleton, bone, 0.0)


func _hold(skeleton: Skeleton3D, bone: int, follow: float) -> void:
	var animated := skeleton.get_bone_pose_rotation(bone)
	if airborne:
		_held[bone] = (_held.get(bone, animated) as Quaternion).slerp(animated, follow)
	var shown := animated.slerp(_held.get(bone, animated), smoothstep(0.0, 1.0, _weight))
	skeleton.set_bone_pose_rotation(bone, shown)
