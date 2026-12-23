class_name AimArm
extends SkeletonModifier3D
## Braços da arma esticados por cima de qualquer animação: copia os dois braços (ombro até os
## dedos) do 1º quadro da pose de mira de pistola (captura de movimento, as duas mãos na arma;
## sem ela, o braço direito do "Idle_Gun_Pointing") e aplica depois da animação. Assim, correndo
## de costas ou de lado atirando, os braços continuam apontando a arma.
## Quem liga e desliga é o herói, pelo `influence` (entra e sai suave).

const SOURCES := [["ual/Pistol_Aim_Neutral", ["Shoulder.R", "Shoulder.L"]], ["Idle_Gun_Pointing", ["Shoulder.R"]]]
## Arma comprida (rifle, escopeta, besta): coronha no ombro e as duas mãos na arma, da captura
## de mira de rifle da Mixamo. Sem esse clipe, usa a pose de pistola.
const LONG_SOURCES := [["mixamo/Rifle_Aim_Idle_Loop", ["Shoulder.R", "Shoulder.L"]]]

## Pose em uso: arma comprida ou pistola (quem troca é o herói, pela arma na mão).
var long_gun := false
var _short := {}  # {"pose": {osso: Quaternion}, "roots": {ombro: Quaternion}}
var _long := {}


## Lê a pose do braço da animação de mira. false = o modelo não tem essa animação.
func setup(anim: AnimationPlayer, skeleton: Skeleton3D) -> bool:
	if anim == null:
		return false
	_short = _read(anim, skeleton, SOURCES)
	_long = _read(anim, skeleton, LONG_SOURCES)
	influence = 0.0
	return not _short.is_empty()


## Pose dos braços (osso -> giro local) e giro de cada ombro no espaço do modelo, no 1º quadro
## do primeiro clipe de `sources` que o modelo tem. Vazio = nenhum.
static func _read(anim: AnimationPlayer, skeleton: Skeleton3D, sources: Array) -> Dictionary:
	var source := ""
	var root_names: Array = []
	for option: Array in sources:
		if anim.has_animation(option[0]):
			source = option[0]
			root_names = option[1]
			break
	if source.is_empty():
		return {}
	var arm := {}
	var roots: Array[int] = []
	for root_name: String in root_names:
		var root := skeleton.find_bone(root_name)
		if root == -1:
			continue
		roots.append(root)
		var pending: Array[int] = [root]
		while not pending.is_empty():
			var bone: int = pending.pop_back()
			arm[bone] = true
			for child in skeleton.get_bone_children(bone):
				pending.append(child)
	if roots.is_empty():
		return {}
	var pose := {}
	var clip := anim.get_animation(source)
	for track in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var bone := skeleton.find_bone(String(clip.track_get_path(track)).get_slice(":", 1))
		if arm.has(bone):
			pose[bone] = clip.rotation_track_interpolate(track, 0.0)
	# Giro do ombro no espaço do modelo, montando a pose do clipe pela cadeia de pais.
	var locals: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		locals.append(skeleton.get_bone_rest(bone))
	for track in clip.get_track_count():
		var bone := skeleton.find_bone(String(clip.track_get_path(track)).get_slice(":", 1))
		if bone == -1:
			continue
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			locals[bone].basis = Basis(clip.rotation_track_interpolate(track, 0.0))
		elif clip.track_get_type(track) == Animation.TYPE_POSITION_3D:
			locals[bone].origin = clip.position_track_interpolate(track, 0.0)
	var shoulder_turns := {}
	for root in roots:
		var chain: Array[int] = []
		var current := root
		while current != -1:
			chain.push_front(current)
			current = skeleton.get_bone_parent(current)
		var global := Transform3D.IDENTITY
		for bone in chain:
			global = global * locals[bone]
		shoulder_turns[root] = global.basis.orthonormalized().get_rotation_quaternion()
	return {"pose": pose, "roots": shoulder_turns} if not pose.is_empty() else {}


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	var current: Dictionary = _long if long_gun and not _long.is_empty() else _short
	var pose: Dictionary = current.pose
	var roots: Dictionary = current.roots
	for bone: int in pose:
		skeleton.set_bone_pose_rotation(bone, pose[bone])
	for root: int in roots:
		var parent := skeleton.get_bone_parent(root)
		if parent != -1:
			var parent_rotation := skeleton.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(root, (parent_rotation.inverse() * (roots[root] as Quaternion)).normalized())
