class_name AimArm
extends SkeletonModifier3D
## Braços da arma esticados por cima de qualquer animação: copia os dois braços (ombro até os
## dedos) do 1º quadro da pose de mira de pistola (captura de movimento, as duas mãos na arma;
## sem ela, o braço direito do "Idle_Gun_Pointing") e aplica depois da animação. Assim, correndo
## de costas ou de lado atirando, os braços continuam apontando a arma.
## Quem liga e desliga é o herói, pelo `influence` (entra e sai suave).

const SOURCES := [["ual/Pistol_Aim_Neutral", ["Shoulder.R", "Shoulder.L"]], ["Idle_Gun_Pointing", ["Shoulder.R"]]]

var _pose := {}  # índice do osso -> rotação local (Quaternion)
## Ombro -> giro dele no espaço do modelo, na pose de mira: o ombro segue isso (não o tronco, que
## as corridas torcem), e o resto do braço segue os giros locais.
var _roots := {}


## Lê a pose do braço da animação de mira. false = o modelo não tem essa animação.
func setup(anim: AnimationPlayer, skeleton: Skeleton3D) -> bool:
	if anim == null:
		return false
	var source := ""
	var root_names: Array = []
	for option: Array in SOURCES:
		if anim.has_animation(option[0]):
			source = option[0]
			root_names = option[1]
			break
	if source.is_empty():
		return false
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
		return false
	var clip := anim.get_animation(source)
	for track in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var bone := skeleton.find_bone(String(clip.track_get_path(track)).get_slice(":", 1))
		if arm.has(bone):
			_pose[bone] = clip.rotation_track_interpolate(track, 0.0)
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
	for root in roots:
		var chain: Array[int] = []
		var current := root
		while current != -1:
			chain.push_front(current)
			current = skeleton.get_bone_parent(current)
		var global := Transform3D.IDENTITY
		for bone in chain:
			global = global * locals[bone]
		_roots[root] = global.basis.orthonormalized().get_rotation_quaternion()
	influence = 0.0
	return not _pose.is_empty()


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	for bone: int in _pose:
		skeleton.set_bone_pose_rotation(bone, _pose[bone])
	for root: int in _roots:
		var parent := skeleton.get_bone_parent(root)
		if parent != -1:
			var parent_rotation := skeleton.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion()
			skeleton.set_bone_pose_rotation(root, (parent_rotation.inverse() * (_roots[root] as Quaternion)).normalized())
