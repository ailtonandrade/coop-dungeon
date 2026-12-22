extends RefCounted
## Núcleo do importador de animações da Mixamo (tools/importar_mixamo*.gd).
##
## Pega qualquer animação baixada da Mixamo (.fbx ou .glb, esqueleto "mixamorig") e transfere para
## o esqueleto dos nossos personagens, do mesmo jeito que tools/retarget_ual.gd faz com a UAL:
## 1. Pose de referência em T dos dois lados (a Mixamo descansa em T; a nossa é girada osso a osso
##    até apontar para onde o osso da Mixamo aponta).
## 2. A cada quadro, a rotação de cada osso da Mixamo em relação à pose em T é aplicada ao nosso.
## 3. Bacia anda proporcional à altura do quadril; pés (controladores) vão para o fim da canela.
## Além disso:
## - Arquivo com deslocamento (baixado sem "In Place"): o deslocamento para a frente é tirado
##   (o jogo anda com a física, não com a animação).
## - Velocidade no chão (meta "ground_speed") medida pelo pé que está pisando: é a velocidade com
##   que o pé apoiado anda para trás. O jogo toca o clipe nessa proporção (pé sem deslizar).
## - Nome no jogo: o nome do arquivo. Se for um nome padrão da Mixamo conhecido ("Walking",
##   "Jogging"...), vira o nome que o jogo procura (CANONICAL). Também dá para nomear o arquivo
##   direto com o nome do jogo (ex.: "Jog_Fwd_Loop.fbx").
##
## Carregado por caminho (preload/load), sem class_name.

const FPS := 30.0

## Nosso osso -> osso da Mixamo (sem o prefixo "mixamorig").
const MAP := {
	"Body": "Hips", "Abdomen": "Spine", "Torso": "Spine1", "Chest": "Spine2",
	"Neck": "Neck", "Head": "Head",
	"Shoulder.L": "LeftShoulder", "UpperArm.L": "LeftArm", "LowerArm.L": "LeftForeArm", "Wrist.L": "LeftHand",
	"Shoulder.R": "RightShoulder", "UpperArm.R": "RightArm", "LowerArm.R": "RightForeArm", "Wrist.R": "RightHand",
	"Index2.L": "LeftHandIndex1", "Index3.L": "LeftHandIndex2", "Index4.L": "LeftHandIndex3",
	"Middle2.L": "LeftHandMiddle1", "Middle3.L": "LeftHandMiddle2", "Middle4.L": "LeftHandMiddle3",
	"Ring2.L": "LeftHandRing1", "Ring3.L": "LeftHandRing2", "Ring4.L": "LeftHandRing3",
	"Pinky2.L": "LeftHandPinky1", "Pinky3.L": "LeftHandPinky2", "Pinky4.L": "LeftHandPinky3",
	"Thumb1.L": "LeftHandThumb1", "Thumb2.L": "LeftHandThumb2", "Thumb3.L": "LeftHandThumb3",
	"Index2.R": "RightHandIndex1", "Index3.R": "RightHandIndex2", "Index4.R": "RightHandIndex3",
	"Middle2.R": "RightHandMiddle1", "Middle3.R": "RightHandMiddle2", "Middle4.R": "RightHandMiddle3",
	"Ring2.R": "RightHandRing1", "Ring3.R": "RightHandRing2", "Ring4.R": "RightHandRing3",
	"Pinky2.R": "RightHandPinky1", "Pinky3.R": "RightHandPinky2", "Pinky4.R": "RightHandPinky3",
	"Thumb1.R": "RightHandThumb1", "Thumb2.R": "RightHandThumb2", "Thumb3.R": "RightHandThumb3",
	"UpperLeg.L": "LeftUpLeg", "LowerLeg.L": "LeftLeg", "Foot.L": "LeftFoot",
	"UpperLeg.R": "RightUpLeg", "LowerLeg.R": "RightLeg", "Foot.R": "RightFoot",
}
## Para levar a nossa pose até a T: [nosso osso, ponto para onde aponta, osso Mixamo, ponto Mixamo].
const ALIGN := [
	["Abdomen", "Torso", "Spine", "Spine1"], ["Torso", "Chest", "Spine1", "Spine2"],
	["Chest", "Neck", "Spine2", "Neck"], ["Neck", "Head", "Neck", "Head"],
	["UpperArm.L", "LowerArm.L", "LeftArm", "LeftForeArm"], ["LowerArm.L", "Wrist.L", "LeftForeArm", "LeftHand"],
	["Wrist.L", "Middle2.L", "LeftHand", "LeftHandMiddle1"],
	["UpperArm.R", "LowerArm.R", "RightArm", "RightForeArm"], ["LowerArm.R", "Wrist.R", "RightForeArm", "RightHand"],
	["Wrist.R", "Middle2.R", "RightHand", "RightHandMiddle1"],
	["UpperLeg.L", "LowerLeg.L", "LeftUpLeg", "LeftLeg"], ["LowerLeg.L", "@ankle.L", "LeftLeg", "LeftFoot"],
	["UpperLeg.R", "LowerLeg.R", "RightUpLeg", "RightLeg"], ["LowerLeg.R", "@ankle.R", "RightLeg", "RightFoot"],
]
const FINGERS := ["Index", "Middle", "Ring", "Pinky"]

## Nome padrão da Mixamo (minúsculo, sem espaço/traço) -> nome que o jogo procura.
## Os nomes do jogo são os mesmos da UAL: a animação da Mixamo passa na frente da UAL.
const CANONICAL := {
	"idle": "Idle_Loop", "breathingidle": "Idle_Loop", "happyidle": "Idle_Loop",
	"walking": "Walk_Fwd_Loop", "walk": "Walk_Fwd_Loop", "walkingbackwards": "Walk_Bwd_Loop",
	"leftstrafewalking": "Walk_L_Loop", "leftstrafewalk": "Walk_L_Loop",
	"rightstrafewalking": "Walk_R_Loop", "rightstrafewalk": "Walk_R_Loop",
	"jogging": "Jog_Fwd_Loop", "jog": "Jog_Fwd_Loop", "slowrun": "Jog_Fwd_Loop", "standardrun": "Jog_Fwd_Loop",
	"joggingbackwards": "Jog_Bwd_Loop", "runningbackward": "Jog_Bwd_Loop", "runbackwards": "Jog_Bwd_Loop",
	"leftstrafe": "Jog_Left_Loop", "rightstrafe": "Jog_Right_Loop",
	"jogforwarddiagonalleft": "Jog_Fwd_L_Loop", "jogforwarddiagonalright": "Jog_Fwd_R_Loop",
	"running": "Sprint_Loop", "run": "Sprint_Loop", "fastrun": "Sprint_Loop", "sprint": "Sprint_Loop",
	"runtostop": "Sprint_Exit", "runningtostop": "Sprint_Exit",
	"runningturn180": "Turn180_L", "leftturn90": "Turn90_L", "rightturn90": "Turn90_R",
	"leftturn": "Turn90_L", "rightturn": "Turn90_R",
	"jump": "Jump_Start", "fallingidle": "Jump_Loop", "falling": "Jump_Loop", "landing": "Jump_Land",
	"standingdodgeleft": "Dodge_Left", "standingdodgeright": "Dodge_Right", "standtoroll": "Roll", "sprintingforwardroll": "Roll",
	"pickingup": "PickUp_Table", "pickup": "PickUp_Table",
	"crouchidle": "Crouch_Idle_Loop", "crouchedwalking": "Crouch_Fwd_Loop", "crouchwalk": "Crouch_Fwd_Loop",
	"pistolidle": "Pistol_Idle_Loop", "pistolrun": "Jog_Fwd_Loop_Pistol",
	"deathfromthefront": "Death01", "dying": "Death01",
	"zombiewalk": "Zombie_Walk_Fwd_Loop", "zombierunning": "Zombie_Run_Fwd_Loop", "zombieidle": "Zombie_Idle_Loop",
}
## Parte mais baixa da trajetória de cada pé que conta como pisada.
const STANCE_SHARE := 0.3
## Palavras que marcam clipe de locomoção (mede a velocidade no chão).
const LOCOMOTION_WORDS := ["Walk", "Jog", "Sprint", "Run", "Crouch_", "Strafe"]

var _tgt: Skeleton3D
var _target_root: Node3D
var _skeleton_path := ""
var _src: Skeleton3D
var _src_names := {}  # nome limpo -> índice do osso
var _src_to_scene := Transform3D.IDENTITY
var _src_rest_globals: Array[Transform3D] = []
var _tgt_ref_locals: Array[Transform3D] = []
var _tgt_ref_globals: Array[Transform3D] = []
var _bind_globals := {}
var _ankle_local := {}
var _foot_ref_basis := {}
var log_lines: PackedStringArray = []


## Monta uma biblioteca com todos os `files` (caminhos absolutos ou res://) para o corpo
## `target_model` e grava em `out_path`. Retorna quantas animações entraram.
func build(files: Array, target_model: String, out_path: String) -> int:
	_target_root = (load(target_model) as PackedScene).instantiate()
	_tgt = _target_root.find_children("*", "Skeleton3D", true, false)[0]
	_skeleton_path = str(_target_root.get_path_to(_tgt))
	_bind_globals = _binds(_target_root, _tgt)
	var library := AnimationLibrary.new()
	for path: String in files:
		var scene := _open(path)
		if scene == null:
			log_lines.append("✗ %s: não abriu" % path.get_file())
			continue
		var skeletons := scene.find_children("*", "Skeleton3D", true, false)
		var players := scene.find_children("*", "AnimationPlayer", true, false)
		if skeletons.is_empty() or players.is_empty():
			log_lines.append("✗ %s: sem esqueleto ou sem animação" % path.get_file())
			scene.free()
			continue
		_src = skeletons[0]
		_src_names.clear()
		for bone in _src.get_bone_count():
			_src_names[clean_name(_src.get_bone_name(bone))] = bone
		if not _src_names.has("Hips") or not _src_names.has("LeftUpLeg"):
			log_lines.append("✗ %s: não é esqueleto da Mixamo" % path.get_file())
			scene.free()
			continue
		_src_to_scene = _to_root(_src, scene)
		_src_rest_globals = _globals(_src, _rest_locals(_src))
		if not _is_t_pose():
			log_lines.append("✗ %s: o esqueleto não descansa em T (baixe com \"With Skin\" ou do mesmo personagem)" % path.get_file())
			scene.free()
			continue
		_build_target_reference()
		var player: AnimationPlayer = players[0]
		var clips := _clips_of(player)
		for clip_index in clips.size():
			var source: Animation = clips[clip_index]
			var game_name := game_name_for(path.get_file().get_basename(), clip_index, clips.size(), player)
			var made := _retarget(source, game_name)
			if library.has_animation(game_name):
				log_lines.append("! %s: já havia um %s (de %s); fica o deste arquivo" % [path.get_file(), game_name, library.get_animation(game_name).get_meta("arquivo", "?")])
			made.set_meta("arquivo", path.get_file())
			library.add_animation(game_name, made)
			var speed := float(made.get_meta("ground_speed", 0.0))
			log_lines.append("✓ %s -> %s (%.1f s%s)" % [path.get_file(), game_name, made.length,
					", %.2f m/s no chão (%s)" % [speed, made.get_meta("speed_source")] if made.has_meta("ground_speed") else ""])
		scene.free()
	var count := library.get_animation_list().size()
	if count > 0:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_path.get_base_dir()))
		var err := ResourceSaver.save(library, out_path, ResourceSaver.FLAG_COMPRESS)
		log_lines.append("%d animações -> %s (%s)" % [count, out_path, error_string(err)])
	_target_root.free()
	return count


## "mixamorig:Hips", "mixamorig_Hips", "mixamorig1:Hips" -> "Hips".
static func clean_name(bone_name: String) -> String:
	var lower := bone_name.to_lower()
	var at := lower.find("mixamorig")
	if at == -1:
		return bone_name
	var rest := bone_name.substr(at + 9)
	while not rest.is_empty() and (rest[0].is_valid_int() or rest[0] in [":", "_"]):
		rest = rest.substr(1)
	return rest


## Nome no jogo: nome do arquivo (padrão Mixamo conhecido vira o nome do jogo).
static func game_name_for(file_base: String, clip_index: int, clip_count: int, player: AnimationPlayer) -> String:
	var base := file_base
	# Arquivo com várias animações (ex.: um .glb com Idle/Walk/Run): usa o nome de cada uma.
	if clip_count > 1:
		base = String(player.get_animation_list()[clip_index]) if clip_index < player.get_animation_list().size() else "%s_%d" % [file_base, clip_index]
	var key := base.to_lower().replace(" ", "").replace("_", "").replace("-", "").replace("(", "").replace(")", "")
	if CANONICAL.has(key):
		return CANONICAL[key]
	return base.replace(" ", "_")


static func _open(path: String) -> Node3D:
	var absolute := ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
	var document: Variant
	var state: Variant
	if absolute.get_extension().to_lower() == "fbx":
		document = FBXDocument.new()
		state = FBXState.new()
	else:
		document = GLTFDocument.new()
		state = GLTFState.new()
	if document.append_from_file(absolute, state) != OK:
		return null
	return document.generate_scene(state)


## Clipes de verdade do arquivo (o FBX da Mixamo traz um "Take 001" vazio junto).
static func _clips_of(player: AnimationPlayer) -> Array:
	var clips: Array = []
	for clip_name: StringName in player.get_animation_list():
		var clip := player.get_animation(clip_name)
		if clip.length < 0.05 or clip.get_track_count() < 5 or String(clip_name).to_lower() in ["tpose", "t-pose", "take 001"]:
			continue
		clips.append(clip)
	if clips.is_empty():
		for clip_name: StringName in player.get_animation_list():
			if player.get_animation(clip_name).get_track_count() > 0:
				clips.append(player.get_animation(clip_name))
	return clips


func _bone(mixamo_name: String) -> int:
	return _src_names.get(mixamo_name, -1)


## Braços na horizontal no descanso (pose em T)?
func _is_t_pose() -> bool:
	for side: String in ["Left", "Right"]:
		var arm := _bone(side + "Arm")
		var forearm := _bone(side + "ForeArm")
		if arm == -1 or forearm == -1:
			return false
		var direction := (_src_rest_globals[forearm].origin - _src_rest_globals[arm].origin).normalized()
		if absf(direction.y) > 0.5:
			return false
	return true


func _build_target_reference() -> void:
	var rest_globals := _target_globals(_rest_locals(_tgt))
	var ref_globals: Array[Transform3D] = []
	for bone in _tgt.get_bone_count():
		ref_globals.append(_bind_globals.get(bone, rest_globals[bone]))
	_tgt_ref_locals = []
	for bone in _tgt.get_bone_count():
		var parent := _tgt.get_bone_parent(bone)
		_tgt_ref_locals.append((ref_globals[parent].affine_inverse() if parent != -1 else Transform3D.IDENTITY) * ref_globals[bone])
	for side: String in ["L", "R"]:
		var foot := _tgt.find_bone("Foot." + side)
		var shin := _tgt.find_bone("LowerLeg." + side)
		_ankle_local[side] = ref_globals[shin].affine_inverse() * ref_globals[foot].origin
	var pairs: Array = ALIGN.duplicate()
	for side: String in ["L", "R"]:
		var mixamo_side := "Left" if side == "L" else "Right"
		for finger: String in FINGERS:
			for k in 2:
				pairs.append(["%s%d.%s" % [finger, k + 2, side], "%s%d.%s" % [finger, k + 3, side],
						"%sHand%s%d" % [mixamo_side, finger, k + 1], "%sHand%s%d" % [mixamo_side, finger, k + 2]])
		pairs.append(["Thumb1." + side, "Thumb2." + side, mixamo_side + "HandThumb1", mixamo_side + "HandThumb2"])
		pairs.append(["Thumb2." + side, "Thumb3." + side, mixamo_side + "HandThumb2", mixamo_side + "HandThumb3"])
	for pair: Array in pairs:
		var bone := _tgt.find_bone(pair[0])
		var src_bone := _bone(pair[2])
		var src_to := _bone(pair[3])
		if bone == -1 or src_bone == -1 or src_to == -1:
			continue
		var globals := _target_globals(_tgt_ref_locals)
		var to_point: Vector3
		if String(pair[1]).begins_with("@ankle."):
			to_point = globals[bone] * (_ankle_local[String(pair[1]).get_slice(".", 1)] as Vector3)
		else:
			var to_bone := _tgt.find_bone(pair[1])
			if to_bone == -1:
				continue
			to_point = globals[to_bone].origin
		var have := (to_point - globals[bone].origin).normalized()
		var want := (_src_rest_globals[src_to].origin - _src_rest_globals[src_bone].origin).normalized()
		if have.length() < 0.5 or want.length() < 0.5:
			continue
		var parent := _tgt.get_bone_parent(bone)
		var parent_global := globals[parent] if parent != -1 else Transform3D.IDENTITY
		var new_global := Transform3D(Basis(Quaternion(have, want)) * globals[bone].basis, globals[bone].origin)
		_tgt_ref_locals[bone] = parent_global.affine_inverse() * new_global
	_tgt_ref_globals = _target_globals(_tgt_ref_locals)
	for side: String in ["L", "R"]:
		var foot := _tgt.find_bone("Foot." + side)
		var shin := _tgt.find_bone("LowerLeg." + side)
		var foot_ref := _tgt_ref_globals[shin] * ref_globals[shin].affine_inverse() * ref_globals[foot]
		_ankle_local[side] = _tgt_ref_globals[shin].affine_inverse() * foot_ref.origin
		_foot_ref_basis[side] = foot_ref.basis.orthonormalized()


func _retarget(source: Animation, game_name: String) -> Animation:
	var out := Animation.new()
	out.length = source.length
	if game_name.ends_with("_Loop"):
		out.loop_mode = Animation.LOOP_LINEAR
	out.set_meta("mixamo", true)
	var tracks := {}
	for bone in _tgt.get_bone_count():
		var bone_name := _tgt.get_bone_name(bone)
		if not (MAP.has(bone_name) and _bone(MAP[bone_name]) != -1) and bone_name != "Hips":
			continue
		var path := NodePath("%s:%s" % [_skeleton_path, bone_name])
		var rotation_track := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(rotation_track, path)
		var position_track := -1
		if bone_name == "Body" or bone_name.begins_with("Foot."):
			position_track = out.add_track(Animation.TYPE_POSITION_3D)
			out.track_set_path(position_track, path)
		tracks[bone] = [rotation_track, position_track]
	var src_tracks := _source_tracks(source)
	var pelvis := _bone("Hips")
	var body := _tgt.find_bone("Body")
	var scale := _tgt_ref_globals[body].origin.y / maxf(_src_rest_globals[pelvis].origin.y, 0.01)
	var frames := maxi(1, ceili(source.length * FPS))
	# Deslocamento da bacia ao longo do clipe (arquivo sem "In Place"): tira a parte reta.
	var hips_start := _globals(_src, _source_locals(source, src_tracks, 0.0))[pelvis].origin
	var hips_end := _globals(_src, _source_locals(source, src_tracks, source.length))[pelvis].origin
	var drift := Vector3(hips_end.x - hips_start.x, 0.0, hips_end.z - hips_start.z)
	var remove_drift := drift.length() * scale > 0.25
	var order := _order(_tgt)
	for side: String in ["L", "R"]:
		var foot_index := _tgt.find_bone("Foot." + side)
		order.erase(foot_index)
		order.append(foot_index)
	var feet_track: Array = []  # por quadro: [pé L, pé R] no espaço do modelo
	for frame in frames + 1:
		var time := minf(frame / FPS, source.length)
		var src_globals := _globals(_src, _source_locals(source, src_tracks, time))
		var locals := _tgt_ref_locals.duplicate()
		var globals: Array[Transform3D] = []
		globals.resize(_tgt.get_bone_count())
		for bone in order:
			var parent := _tgt.get_bone_parent(bone)
			var parent_global := globals[parent] if parent != -1 else Transform3D.IDENTITY
			var global := parent_global * _tgt_ref_locals[bone]
			var bone_name := _tgt.get_bone_name(bone)
			var src_bone := _bone(MAP.get(bone_name, "")) if MAP.has(bone_name) else -1
			if src_bone != -1:
				var delta := src_globals[src_bone].basis.orthonormalized() * _src_rest_globals[src_bone].basis.orthonormalized().inverse()
				if bone_name.begins_with("Foot."):
					var side := bone_name.get_slice(".", 1)
					var shin := _tgt.find_bone("LowerLeg." + side)
					global = Transform3D(delta * (_foot_ref_basis[side] as Basis), globals[shin] * (_ankle_local[side] as Vector3))
				else:
					global = Transform3D(delta * _tgt_ref_globals[bone].basis, global.origin)
					if bone == body:
						var moved := src_globals[pelvis].origin - _src_rest_globals[pelvis].origin
						if remove_drift:
							moved -= drift * (time / maxf(source.length, 0.001)) + Vector3(hips_start.x - _src_rest_globals[pelvis].origin.x, 0.0, hips_start.z - _src_rest_globals[pelvis].origin.z)
						global.origin = _tgt_ref_globals[body].origin + moved * scale
			globals[bone] = global
			locals[bone] = parent_global.affine_inverse() * global
		feet_track.append([globals[_tgt.find_bone("Foot.L")].origin, globals[_tgt.find_bone("Foot.R")].origin])
		for bone: int in tracks:
			var pair: Array = tracks[bone]
			out.rotation_track_insert_key(pair[0], time, Quaternion(locals[bone].basis.orthonormalized()))
			if pair[1] != -1:
				out.position_track_insert_key(pair[1], time, locals[bone].origin)
	if LOCOMOTION_WORDS.any(func(word: String) -> bool: return game_name.contains(word)):
		# Com deslocamento gravado (baixado sem "In Place"): velocidade exata. Sem: estimada
		# pelo pé apoiado (erra uns 10-40%).
		var motion := Vector2(drift.x, drift.z) * scale / maxf(source.length, 0.001) if remove_drift else _ground_motion(feet_track)
		if motion.length() > 0.05:
			out.set_meta("ground_speed", motion.length())
			out.set_meta("ground_dir", motion.normalized())
			out.set_meta("speed_source", "deslocamento" if remove_drift else "estimada")
	return out


## Velocidade do corpo pelo pé apoiado: enquanto pisa, o pé anda para trás na mesma velocidade
## em que o corpo anda para a frente. "Pisando" = os quadros em que aquele pé está na parte mais
## baixa da trajetória dele (na corrida o tornozelo sobe na pisada, por isso a altura é relativa a
## cada pé, não ao chão). Mediana das velocidades desses quadros.
static func _ground_motion(feet: Array) -> Vector2:
	if feet.size() < 4:
		return Vector2.ZERO
	var samples: Array = []
	for side in 2:
		var heights: Array = []
		for pair: Array in feet:
			heights.append((pair[side] as Vector3).y)
		heights.sort()
		var limit: float = heights[int(heights.size() * STANCE_SHARE)]
		for i in feet.size() - 1:
			var now: Vector3 = feet[i][side]
			var next: Vector3 = feet[i + 1][side]
			if now.y > limit or next.y > limit:
				continue
			var step := (next - now) * FPS
			samples.append(-Vector2(step.x, step.z))
	if samples.is_empty():
		return Vector2.ZERO
	var xs: Array = samples.map(func(sample: Vector2) -> float: return sample.x)
	var zs: Array = samples.map(func(sample: Vector2) -> float: return sample.y)
	xs.sort()
	zs.sort()
	return Vector2(xs[xs.size() / 2], zs[zs.size() / 2])


func _source_tracks(source: Animation) -> Dictionary:
	var result := {}
	for track in source.get_track_count():
		var bone := _src.find_bone(String(source.track_get_path(track)).get_slice(":", 1))
		if bone == -1:
			continue
		var pair: Array = result.get(bone, [-1, -1])
		match source.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				pair[0] = track
			Animation.TYPE_POSITION_3D:
				pair[1] = track
		result[bone] = pair
	return result


func _source_locals(source: Animation, tracks: Dictionary, time: float) -> Array[Transform3D]:
	var locals := _rest_locals(_src)
	for bone: int in tracks:
		var pair: Array = tracks[bone]
		if pair[0] != -1:
			locals[bone].basis = Basis(source.rotation_track_interpolate(pair[0], time))
		if pair[1] != -1:
			locals[bone].origin = source.position_track_interpolate(pair[1], time)
	return locals


static func _rest_locals(skeleton: Skeleton3D) -> Array[Transform3D]:
	var locals: Array[Transform3D] = []
	for bone in skeleton.get_bone_count():
		locals.append(skeleton.get_bone_rest(bone))
	return locals


## Globais do esqueleto de ORIGEM já no espaço da cena (metros, Y para cima): a Mixamo vem em
## centímetros e às vezes deitada (Z para cima), com a escala/rotação num nó acima do esqueleto.
func _globals(skeleton: Skeleton3D, locals: Array[Transform3D]) -> Array[Transform3D]:
	var globals: Array[Transform3D] = []
	globals.resize(skeleton.get_bone_count())
	for bone in _order(skeleton):
		var parent := skeleton.get_bone_parent(bone)
		globals[bone] = (globals[parent] if parent != -1 else Transform3D.IDENTITY) * locals[bone]
	for bone in globals.size():
		var scene_global := _src_to_scene * globals[bone]
		globals[bone] = Transform3D(scene_global.basis.orthonormalized(), scene_global.origin)
	return globals


func _target_globals(locals: Array[Transform3D]) -> Array[Transform3D]:
	var globals: Array[Transform3D] = []
	globals.resize(_tgt.get_bone_count())
	for bone in _order(_tgt):
		var parent := _tgt.get_bone_parent(bone)
		globals[bone] = (globals[parent] if parent != -1 else Transform3D.IDENTITY) * locals[bone]
	return globals


## Transformação do esqueleto até a raiz da cena (nós acima dele, fora da árvore).
static func _to_root(node: Node3D, root: Node) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		if current is Node3D:
			result = (current as Node3D).transform * result
		current = current.get_parent()
	return result


static func _binds(model: Node, skeleton: Skeleton3D) -> Dictionary:
	var result := {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null:
			continue
		for i in mesh.skin.get_bind_count():
			var bone := mesh.skin.get_bind_bone(i)
			if String(mesh.skin.get_bind_name(i)) != "":
				bone = skeleton.find_bone(String(mesh.skin.get_bind_name(i)))
			if bone != -1 and not result.has(bone):
				result[bone] = mesh.skin.get_bind_pose(i).affine_inverse()
	return result


static func _order(skeleton: Skeleton3D) -> Array[int]:
	var order: Array[int] = []
	var pending: Array[int] = []
	for bone in skeleton.get_bone_count():
		if skeleton.get_bone_parent(bone) == -1:
			pending.append(bone)
	while not pending.is_empty():
		var bone: int = pending.pop_front()
		order.append(bone)
		for child in skeleton.get_bone_children(bone):
			pending.append(child)
	return order
