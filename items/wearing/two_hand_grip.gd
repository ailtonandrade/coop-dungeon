extends RefCounted
## Encaixe de arma comprida (rifle, escopeta, besta) segurada com as duas mãos, calculado pela
## captura de mira de rifle (GRIP_CLIP), sem número ajustado no olho:
##  - o punho da arma fica na palma da mão direita;
##  - o cano aponta da mão direita para a mão esquerda (a que segura o guarda-mão);
##  - o "para cima" da arma é o mais perto possível do para cima do corpo.
## O resultado é a posição da arma no espaço do pulso direito; na pose de mira (AimArm usa a
## mesma captura) as duas mãos ficam na arma.
##
## Eixos das armas de item_visuals: +Y = para o cano, -Z = para cima, origem no punho.
## Carregado por caminho (preload), sem class_name.

const GRIP_CLIP := "Rifle_Aim_Idle_Loop"
const LIBRARY := "res://assets/animations/mixamo_humanoid.res"
const HAND := "Wrist.R"
const SUPPORT := "Wrist.L"
## Palma: do pulso até a base do dedo médio, esta fração (o punho fica no meio da mão).
const PALM_SHARE := 0.6


## Transformação da arma no espaço do osso HAND, ou null se faltar osso ou captura.
static func local_mount(skeleton: Skeleton3D) -> Variant:
	var hand := skeleton.find_bone(HAND)
	var support := skeleton.find_bone(SUPPORT)
	if hand == -1 or support == -1:
		return null
	var clip := _clip(skeleton)
	if clip == null:
		return null
	var globals := _pose_globals(skeleton, clip)
	var palm := _palm(skeleton, globals, hand, "R")
	var other := _palm(skeleton, globals, support, "L")
	var forward := (other - palm).normalized()
	if forward.length() < 0.5:
		return null
	var up := (Vector3.UP - forward * forward.dot(Vector3.UP)).normalized()
	# Base da arma: Y = cano, Z = para baixo (o -Z dela é o para cima), X fecha a mão direita.
	var y_axis := forward
	var z_axis := -up
	var x_axis := y_axis.cross(z_axis).normalized()
	var gun := Transform3D(Basis(x_axis, y_axis, z_axis), palm)
	return globals[hand].affine_inverse() * gun


## A captura de mira de rifle na biblioteca do corpo deste esqueleto (a feminina tem a dela).
static func _clip(skeleton: Skeleton3D) -> Animation:
	var path := LIBRARY
	var node: Node = skeleton
	while node:
		if node.has_meta("anim_libraries"):
			path = String((node.get_meta("anim_libraries") as Dictionary).get("mixamo", LIBRARY))
			break
		node = node.get_parent()
	var library := load(path) as AnimationLibrary
	if library == null or not library.has_animation(GRIP_CLIP):
		return null
	return library.get_animation(GRIP_CLIP)


## Pose global (espaço do esqueleto) de cada osso no 1º quadro da captura.
static func _pose_globals(skeleton: Skeleton3D, clip: Animation) -> Array[Transform3D]:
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
	var globals: Array[Transform3D] = []
	globals.resize(skeleton.get_bone_count())
	for bone in skeleton.get_bone_count():
		globals[bone] = Transform3D.IDENTITY
	var done := {}
	for bone in skeleton.get_bone_count():
		_global_of(skeleton, locals, globals, done, bone)
	return globals


static func _global_of(skeleton: Skeleton3D, locals: Array[Transform3D], globals: Array[Transform3D], done: Dictionary, bone: int) -> Transform3D:
	if done.has(bone):
		return globals[bone]
	var parent := skeleton.get_bone_parent(bone)
	var parent_global := _global_of(skeleton, locals, globals, done, parent) if parent != -1 else Transform3D.IDENTITY
	globals[bone] = parent_global * locals[bone]
	done[bone] = true
	return globals[bone]


## Meio da palma: do pulso até a base do dedo médio (sem o dedo, o próprio pulso).
static func _palm(skeleton: Skeleton3D, globals: Array[Transform3D], wrist: int, side: String) -> Vector3:
	var finger := skeleton.find_bone("Middle1." + side)
	if finger == -1:
		return globals[wrist].origin
	return globals[wrist].origin.lerp(globals[finger].origin, PALM_SHARE)
