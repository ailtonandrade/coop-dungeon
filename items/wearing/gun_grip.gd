extends RefCounted
## Encaixe de arma de fogo na mão, calculado pela captura de mira, sem número ajustado no olho:
##  - o punho da arma (GRIP_POINT, no espaço da arma) fica no meio da palma direita;
##  - arma comprida (LONG_LOOKS): o cano aponta da mão direita para a esquerda (a que segura o
##    guarda-mão) na mira de rifle; as capturas de rifle abaixado seguram no mesmo lugar (medido:
##    mão esquerda a 2-4 cm do cano em todas);
##  - arma curta (pistola, besta de pregos): o cano aponta para a frente do corpo na mira de pistola;
##  - o "para cima" da arma é o mais perto possível do para cima do corpo.
## O resultado é a posição da arma no espaço do pulso direito.
##
## Eixos das armas de item_visuals: +Y = para o cano, -Z = para cima (o cabo desce para +Z),
## origem no alto do cabo. Carregado por caminho (preload), sem class_name.

const HAND := "Wrist.R"
const SUPPORT := "Wrist.L"
## Armas compridas (coronha no ombro, duas mãos).
const LONG_LOOKS := ["rifle", "shotgun", "crossbow", "longbow"]
## Armas de fogo curtas (uma mão; a outra só apoia na mira).
const SHORT_LOOKS := ["pistol", "bow"]
## Captura de referência de cada tipo: [biblioteca, clipe].
const LONG_CLIP := ["mixamo", "Rifle_Aim_Idle_Loop"]
const SHORT_CLIP := ["ual", "Pistol_Aim_Neutral"]
## Meio do cabo, no espaço da arma: é ele que fica no meio da palma.
const GRIP_POINT := Vector3(0.0, 0.0, 0.035)
## Palma: do pulso até a base do dedo médio, esta fração.
const PALM_SHARE := 0.6


static func handles(look: String) -> bool:
	return LONG_LOOKS.has(look) or SHORT_LOOKS.has(look)


## Transformação da arma no espaço do osso HAND, ou null se faltar osso ou captura.
static func local_mount(skeleton: Skeleton3D, look: String) -> Variant:
	var hand := skeleton.find_bone(HAND)
	var support := skeleton.find_bone(SUPPORT)
	if hand == -1 or support == -1:
		return null
	var long := LONG_LOOKS.has(look)
	var reference: Array = LONG_CLIP if long else SHORT_CLIP
	var clip := _clip(skeleton, reference[0], reference[1])
	if clip == null:
		return null
	var globals := _pose_globals_at(skeleton, clip, 0.0)
	var palm := _palm(skeleton, globals, hand, "R")
	var forward := (_palm(skeleton, globals, support, "L") - palm) if long else Vector3.BACK
	forward = forward.normalized()
	if forward.length() < 0.5:
		return null
	var up := (Vector3.UP - forward * forward.dot(Vector3.UP)).normalized()
	# Base da arma: Y = cano, Z = para baixo (o -Z dela é o para cima), X fecha a mão direita.
	var basis := Basis(forward.cross(-up).normalized(), forward, -up)
	var gun := Transform3D(basis, palm - basis * GRIP_POINT)
	return globals[hand].affine_inverse() * gun


## A captura na biblioteca do corpo deste esqueleto (o corpo feminino tem as dele).
static func _clip(skeleton: Skeleton3D, library: String, clip: String) -> Animation:
	var path := ""
	var node: Node = skeleton
	while node:
		if node.has_meta("anim_libraries"):
			path = String((node.get_meta("anim_libraries") as Dictionary).get(library, ""))
			break
		node = node.get_parent()
	if path.is_empty():
		path = String((load("res://characters/anims/humanoid.tres").get("libraries") as Dictionary).get(library, ""))
	var loaded := load(path) as AnimationLibrary if ResourceLoader.exists(path) else null
	if loaded == null or not loaded.has_animation(clip):
		return null
	return loaded.get_animation(clip)


## Pose global (espaço do esqueleto) de cada osso no instante `time` da captura.
static func _pose_globals_at(skeleton: Skeleton3D, clip: Animation, time: float) -> Array[Transform3D]:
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


static func _global_of(skeleton: Skeleton3D, locals: Array[Transform3D], globals: Array[Transform3D], done: Dictionary, bone: int) -> Transform3D:
	if not done.has(bone):
		var parent := skeleton.get_bone_parent(bone)
		globals[bone] = (_global_of(skeleton, locals, globals, done, parent) if parent != -1 else Transform3D.IDENTITY) * locals[bone]
		done[bone] = true
	return globals[bone]


## Meio da palma: do pulso até a base do dedo médio (sem o dedo, o próprio pulso).
static func _palm(skeleton: Skeleton3D, globals: Array[Transform3D], wrist: int, side: String) -> Vector3:
	var finger := skeleton.find_bone("Middle1." + side)
	if finger == -1:
		return globals[wrist].origin
	return globals[wrist].origin.lerp(globals[finger].origin, PALM_SHARE)
