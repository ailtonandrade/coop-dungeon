extends RefCounted
## Pose de um clipe num instante, calculada direto das faixas (sem tocar a animação): a pose
## global (espaço do esqueleto) de cada osso. Serve para medir a captura antes de usá-la: onde
## estão as mãos no instante em que agarram a quina (travessia), onde a mão segura a arma (GunGrip).
## Carregada pelo caminho (sem class_name).

## Fração do pulso até a base do dedo médio que conta como o meio da palma.
const PALM_SHARE := 0.6


## Pose global (espaço do esqueleto) de cada osso no instante `time` de `clip`.
static func globals_at(skeleton: Skeleton3D, clip: Animation, time: float) -> Array[Transform3D]:
	var locals: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		locals.append(skeleton.get_bone_rest(bone))
	for track in clip.get_track_count():
		var bone := skeleton.find_bone(String(clip.track_get_path(track)).get_slice(":", 1))
		if bone == -1:
			continue
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			locals[bone].basis = Basis(clip.rotation_track_interpolate(track, time))
		elif clip.track_get_type(track) == Animation.TYPE_POSITION_3D:
			locals[bone].origin = clip.position_track_interpolate(track, time)
	var globals: Array[Transform3D] = []
	globals.resize(skeleton.get_bone_count())
	var done := {}
	for bone in skeleton.get_bone_count():
		_global_of(skeleton, locals, globals, done, bone)
	return globals


## Meio da palma da mão `side` ("L"/"R") na pose `globals`: do pulso até a base do dedo médio.
static func palm(skeleton: Skeleton3D, globals: Array[Transform3D], side: String) -> Vector3:
	var wrist := skeleton.find_bone("Wrist." + side)
	var finger := skeleton.find_bone("Middle1." + side)
	if wrist == -1:
		return Vector3.ZERO
	if finger == -1:
		return globals[wrist].origin
	return globals[wrist].origin.lerp(globals[finger].origin, PALM_SHARE)


## Posição (espaço do esqueleto) do osso `bone_name` na pose `globals`; ZERO se não existe.
static func bone(skeleton: Skeleton3D, globals: Array[Transform3D], bone_name: String) -> Vector3:
	var index := skeleton.find_bone(bone_name)
	return globals[index].origin if index != -1 else Vector3.ZERO


static func _global_of(skeleton: Skeleton3D, locals: Array[Transform3D], globals: Array[Transform3D], done: Dictionary, index: int) -> Transform3D:
	if not done.has(index):
		var parent := skeleton.get_bone_parent(index)
		globals[index] = (_global_of(skeleton, locals, globals, done, parent) if parent != -1 else Transform3D.IDENTITY) * locals[index]
		done[index] = true
	return globals[index]
