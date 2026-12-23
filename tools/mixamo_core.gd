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
## - Nome no jogo e tratamento do movimento: na ficha do clipe (assets/animations/clips/, ver
##   CLIPS_DIR). Arquivo novo ganha ficha sozinho: se o nome é um padrão da Mixamo conhecido
##   ("Walking", "Jogging"...), vira o nome que o jogo procura (CANONICAL); senão, o nome do arquivo.
##
## Carregado por caminho (preload/load), sem class_name.

const ClipPose := preload("res://characters/clip_pose.gd")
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
	"idle": "Idle_Loop", "breathingidle": "Idle_Breathing_Loop", "happyidle": "Idle_Happy_Loop",
	# Arranque, parada e viradas (velocidade variável: o motion matching guarda a de cada quadro).
	"startwalking": "Walk_Start", "walkingfromstanding": "Walk_Start",
	"stopwalking": "Walk_Stop", "walktostop": "Walk_Stop", "walkingtostandingidle": "Walk_Stop",
	"walkingturn180": "Walk_Turn180",
	# Pulo com impulso, queda e aterrissagens.
	"runningjump": "Jump_Run", "jumpingfromasprint": "Jump_Run", "jumpingup": "Jump_Up",
	"fallingtolanding": "Jump_Land", "hardlanding": "Land_Hard", "jumpingdown": "Jump_Down",
	# Escalada: pular e agarrar, pendurado, subir.
	"bracedhang": "Hang_Grab", "hangingidle": "Hang_Idle_Loop", "bracedhangtocrouch": "Hang_ClimbUp",
	"climbingupwall": "Climb_Wall", "freehangclimb": "Hang_Free_ClimbUp", "climbingladder": "Ladder_Up_Loop",
	"jumptohang": "Jump_To_Hang",
	# Corpo a corpo (bastão).
	"standingmeleeattackhorizontal": "Melee_Horizontal", "standingmeleeattackdownward": "Melee_Downward",
	"standingmeleeattackbackhand": "Melee_Backhand", "standingmeleecombattackver1": "Melee_Combo2",
	"standingmeleecomboattackver1": "Melee_Combo2", "standingmeleecomboattackver2": "Melee_Combo3",
	"greatswordslash": "Melee_Heavy",
	# Pistola, reações.
	"pistolwalk": "Walk_Fwd_Loop_Pistol", "pistolstrafeleft": "Jog_Left_Loop_Pistol", "pistolstraferight": "Jog_Right_Loop_Pistol",
	"shooting": "Pistol_Fire", "hitreaction": "Hit_Chest", "standingreactlargefromfront": "Hit_Knockback",
	"walkingbackwardsloop": "Walk_Bwd_Loop",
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
	# "Jump" da Mixamo é o pulo parado inteiro (2,6 s): fica com nome próprio; o impulso do jogo
	# é o "Jumping Up" (Jump_Up).
	"jump": "Jump_InPlace", "fallingidle": "Jump_Loop", "falling": "Jump_Loop", "landing": "Jump_Land",
	"standingdodgeleft": "Dodge_Left", "standingdodgeright": "Dodge_Right", "standtoroll": "Roll_Dive", "sprintingforwardroll": "Roll",
	# "Picking Up" da Mixamo é longo (9,6 s, agacha até o chão): não substitui o pegar rápido.
	"pickingup": "PickUp_Floor", "pickup": "PickUp_Floor",
	"crouchidle": "Crouch_Idle_Loop", "crouchedwalking": "Crouch_Fwd_Loop", "crouchwalk": "Crouch_Fwd_Loop",
	"pistolidle": "Pistol_Idle_Loop", "pistolrun": "Jog_Fwd_Loop_Pistol",
	"deathfromthefront": "Death01", "dying": "Death01",
	"zombiewalk": "Zombie_Walk_Fwd_Loop", "zombierunning": "Zombie_Run_Fwd_Loop", "zombieidle": "Zombie_Idle_Loop",
}
## Fichas dos clipes (characters/anim_clip_def.gd): uma por clipe, com o arquivo de origem, o nome
## no jogo e o tratamento do movimento do corpo (root motion de pulo/aterrissagem/escalada, giro da
## virada). Arquivo sem ficha ganha uma na importação.
const CLIPS_DIR := "res://assets/animations/clips"
const ClipDef := preload("res://characters/anim_clip_def.gd")
## Parte mais baixa da trajetória de cada pé que conta como pisada.
const STANCE_SHARE := 0.3
## Palavras que marcam clipe de locomoção (mede a velocidade no chão).
const LOCOMOTION_WORDS := ["Walk", "Jog", "Sprint", "Run", "Crouch_", "Strafe"]

## Ligado durante a transferência de uma virada: não tira o deslocamento reto da bacia.
var _keep_drift := false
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
	var defs := load_clip_defs()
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
			var key := source_key(path.get_file(), clip_index, clips.size(), player)
			if not defs.has(key):
				defs[key] = _new_clip_def(key, game_name_for(path.get_file().get_basename(), clip_index, clips.size(), player), defs)
			var def: Resource = defs[key]
			var game_name: String = def.clip
			# Virada: o caminho da bacia fica inteiro no clipe (vira `root_offset` em _extract_root_yaw).
			# Travessia também: o caminho inteiro da bacia vira `root_path` (o jogo dobra até a borda).
			_keep_drift = def.root_yaw or def.root_motion == "traverse"
			var made := _retarget(source, game_name)
			_trim_start(made, def.skip_start)
			if def.root_motion != "none":
				_apply_root_motion(made, def.root_motion, def.on_platform)
			if def.root_yaw:
				_extract_root_yaw(made)
			if library.has_animation(game_name):
				log_lines.append("! %s: já havia um %s (de %s); fica o deste arquivo" % [path.get_file(), game_name, library.get_animation(game_name).get_meta("arquivo", "?")])
			made.set_meta("arquivo", path.get_file())
			library.add_animation(game_name, made)
			if not String(def.get("mirror")).is_empty():
				var mirrored := _mirrored(made)
				library.add_animation(def.mirror, mirrored)
				log_lines.append("✓ %s -> %s (espelho de %s)" % [path.get_file(), def.mirror, game_name])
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


## Fichas de clipe existentes: origem ("arquivo.fbx", ou "arquivo.glb#Clipe" quando o arquivo tem
## vários) -> ficha.
static func load_clip_defs() -> Dictionary:
	var defs := {}
	var dir := ProjectSettings.globalize_path(CLIPS_DIR)
	if not DirAccess.dir_exists_absolute(dir):
		return defs
	for file: String in DirAccess.get_files_at(dir):
		if file.get_extension() == "tres":
			var def: Resource = load(CLIPS_DIR.path_join(file))
			if def and not String(def.get("source")).is_empty():
				defs[def.source] = def
	return defs


## Chave da origem de um clipe (o que vai em `source` na ficha).
static func source_key(file_name: String, clip_index: int, clip_count: int, player: AnimationPlayer) -> String:
	if clip_count <= 1:
		return file_name
	var names := player.get_animation_list()
	return "%s#%s" % [file_name, names[clip_index] if clip_index < names.size() else str(clip_index)]


## Ficha nova para um arquivo que ainda não tem: nome do jogo pelo padrão da Mixamo (CANONICAL),
## sem tratamento de movimento (ajuste na ficha e reimporte). Salva em CLIPS_DIR/<clipe>.tres.
func _new_clip_def(key: String, game_name: String, defs: Dictionary) -> Resource:
	var def: Resource = ClipDef.new()
	def.source = key
	def.clip = game_name
	var file_name := game_name
	var taken := {}
	for other: Resource in defs.values():
		taken[other.resource_path.get_file().get_basename()] = true
	var n := 2
	while taken.has(file_name):
		file_name = "%s_%d" % [game_name, n]
		n += 1
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CLIPS_DIR))
	var path := CLIPS_DIR.path_join(file_name + ".tres")
	ResourceSaver.save(def, path)
	def.take_over_path(path)
	log_lines.append("+ ficha nova: %s -> %s (ajuste em %s)" % [key, game_name, path])
	return def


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
	var remove_drift := not _keep_drift and drift.length() * scale > 0.25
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


## Aplica o root_motion da ficha (ground, land, extract; ver anim_clip_def.gd) ao clipe já transferido.
func _apply_root_motion(anim: Animation, mode: String, on_platform := false) -> void:
	var body_track := _position_track(anim, "Body")
	if body_track == -1 or anim.track_get_key_count(body_track) < 2:
		return
	# Faixas de posição que andam junto com a bacia: as dos ossos presos na mesma raiz que ela
	# (no homem o pé é um controlador preso na raiz; na mulher é filho da canela e fica).
	var body := _tgt.find_bone("Body")
	if body == -1:
		return
	var followers: Array[int] = [body_track]
	for side: String in ["L", "R"]:
		var foot := _tgt.find_bone("Foot." + side)
		var track := _position_track(anim, "Foot." + side)
		if track != -1 and foot != -1 and _tgt.get_bone_parent(foot) == _tgt.get_bone_parent(body):
			followers.append(track)
	var count := anim.track_get_key_count(body_track)
	var first: Vector3 = anim.track_get_key_value(body_track, 0)
	var last: Vector3 = anim.track_get_key_value(body_track, count - 1)
	match mode:
		"ground", "land":
			var stand := minf(first.y, last.y)
			if mode == "land":
				# Começa no primeiro quadro em que a bacia chega à altura de pé (pé tocando o chão).
				for key in count:
					if (anim.track_get_key_value(body_track, key) as Vector3).y <= stand + 0.02:
						_trim_start(anim, anim.track_get_key_time(body_track, key))
						break
				count = anim.track_get_key_count(body_track)
			else:
				# Saída do chão: depois do ponto mais baixo (agachamento) a bacia volta à altura de pé.
				var lowest := 0
				for key in count:
					if anim.track_get_key_time(body_track, key) > anim.length * 0.7:
						break
					if (anim.track_get_key_value(body_track, key) as Vector3).y < (anim.track_get_key_value(body_track, lowest) as Vector3).y:
						lowest = key
				var takeoff := 0.0
				for key in range(lowest, count):
					if (anim.track_get_key_value(body_track, key) as Vector3).y >= stand - 0.02:
						takeoff = anim.track_get_key_time(body_track, key)
						break
				anim.set_meta("takeoff", takeoff)
				# Volta ao chão: depois do ponto mais alto, a bacia desce de novo à altura de pé.
				var highest := -1
				for key in range(lowest, count):
					var t := anim.track_get_key_time(body_track, key)
					if t <= takeoff:
						continue
					if highest == -1 or (anim.track_get_key_value(body_track, key) as Vector3).y > (anim.track_get_key_value(body_track, highest) as Vector3).y:
						highest = key
				var touchdown := anim.length
				if highest != -1:
					for key in range(highest, count):
						if (anim.track_get_key_value(body_track, key) as Vector3).y <= stand - 0.02:
							touchdown = anim.track_get_key_time(body_track, key)
							break
				anim.set_meta("touchdown", touchdown)
			_shift_followers(anim, body_track, followers, func(y: float) -> float: return minf(y, stand) - y)
		"traverse":
			# Caminho da bacia (lado, cima, frente), quadro a quadro desde o primeiro, no espaço do
			# esqueleto. Sai dos ossos: o clipe fica no lugar e quem anda é o corpo (dobrado pelo
			# jogo até os pontos de contato da borda; ver player/traversal/).
			var path := PackedVector3Array()
			var frames := maxi(1, ceili(anim.length * FPS))
			for frame in frames + 1:
				path.append(anim.position_track_interpolate(body_track, minf(frame / FPS, anim.length)) - first)
			anim.set_meta("root_path", path)
			anim.set_meta("root_motion_fps", FPS)
			_shift_followers_3d(anim, body_track, followers, first - Vector3.UP * (_platform_height(anim) if on_platform else 0.0))
		"extract":
			var curve := PackedFloat32Array()
			var frames := maxi(1, ceili(anim.length * FPS))
			for frame in frames + 1:
				curve.append(anim.position_track_interpolate(body_track, minf(frame / FPS, anim.length)).y - first.y)
			anim.set_meta("root_motion", curve)
			anim.set_meta("root_motion_fps", FPS)
			_shift_followers(anim, body_track, followers, func(y: float) -> float: return first.y - y)


## Altura (m) em que o pé mais baixo começa o clipe, acima de onde ele fica no corpo em pé.
func _platform_height(anim: Animation) -> float:
	var pose := ClipPose.globals_at(_tgt, anim, 0.0)
	var height := INF
	for side: String in ["L", "R"]:
		var foot := _tgt.find_bone("Foot." + side)
		if foot != -1:
			height = minf(height, pose[foot].origin.y - _tgt.get_bone_global_rest(foot).origin.y)
	return height if height != INF else 0.0


## Virada (ficha com root_yaw ligado): tira do clipe o giro da bacia em torno do eixo vertical e o
## caminho dela no chão, e guarda os dois para o jogo mover o corpo junto:
## - `root_yaw`: giro acumulado (rad por quadro, a FPS; + = da frente +Z para +X do modelo).
## - `root_offset`: deslocamento no chão desde o começo (m, no espaço do esqueleto no início da
##   virada: y do Vector2 = para a frente, x = para o lado +X).
## Os ossos presos na raiz (bacia; no homem, os pés) recebem o contrário dos dois: com o corpo
## andando e girando como o clipe manda, o pé de apoio fica parado no chão.
func _extract_root_yaw(anim: Animation) -> void:
	var body := _tgt.find_bone("Body")
	if body == -1:
		return
	var root_parent := _tgt.get_bone_parent(body)
	var body_rotation := -1
	for track in anim.get_track_count():
		if anim.track_get_type(track) == Animation.TYPE_ROTATION_3D and String(anim.track_get_path(track)).ends_with(":Body"):
			body_rotation = track
	if body_rotation == -1:
		return
	# Espaço da raiz -> espaço do esqueleto (Y para cima), para medir e desfazer o giro no eixo vertical.
	var root_basis := _tgt.get_bone_global_rest(root_parent).basis.orthonormalized() if root_parent != -1 else Basis.IDENTITY
	var up := (root_basis.inverse() * Vector3.UP).normalized()
	# Giro da frente da bacia (+Z do modelo) quadro a quadro, desenrolado (passa de 180° sem pular).
	var frames := maxi(1, ceili(anim.length * FPS))
	var curve := PackedFloat32Array()
	var previous := 0.0
	var total := 0.0
	for frame in frames + 1:
		var forward := root_basis * (anim.rotation_track_interpolate(body_rotation, minf(frame / FPS, anim.length)) * Vector3.BACK)
		var yaw := atan2(forward.x, forward.z)
		if frame == 0:
			previous = yaw
		total += wrapf(yaw - previous, -PI, PI)
		previous = yaw
		curve.append(total)
	# Travessia que dá meia-volta: o corpo termina reto com a parede (múltiplo de 180°); o que a
	# captura girou a mais ou a menos fica na pose.
	if anim.has_meta("root_path"):
		var missing := roundf(total / PI) * PI - total
		for frame in curve.size():
			curve[frame] += missing * smoothstep(0.0, 1.0, float(frame) / frames)
	anim.set_meta("root_yaw", curve)
	anim.set_meta("root_motion_fps", FPS)
	# Caminho da bacia no chão (espaço do esqueleto), quadro a quadro, desde o primeiro.
	var body_position := _position_track(anim, "Body")
	var offsets := PackedVector2Array()
	if body_position != -1:
		var start := root_basis * anim.position_track_interpolate(body_position, 0.0)
		for frame in frames + 1:
			var at := root_basis * anim.position_track_interpolate(body_position, minf(frame / FPS, anim.length)) - start
			offsets.append(Vector2(at.x, at.z))
		anim.set_meta("root_offset", offsets)
	for track in anim.get_track_count():
		var bone := _tgt.find_bone(String(anim.track_get_path(track)).get_slice(":", 1))
		if bone == -1 or _tgt.get_bone_parent(bone) != root_parent:
			continue
		var type := anim.track_get_type(track)
		if type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_POSITION_3D:
			continue
		for key in anim.track_get_key_count(track):
			var at := anim.track_get_key_time(track, key) * FPS
			var i := mini(int(at), curve.size() - 1)
			var j := mini(i + 1, curve.size() - 1)
			var undo := Quaternion(up, -lerpf(curve[i], curve[j], at - i))
			var value: Variant = anim.track_get_key_value(track, key)
			if type == Animation.TYPE_ROTATION_3D:
				anim.track_set_key_value(track, key, (undo * (value as Quaternion)).normalized())
				continue
			# Posição: tira o caminho (quem anda é o corpo) e depois o giro.
			var moved := Vector3.ZERO
			if not offsets.is_empty():
				var o := offsets[i].lerp(offsets[j], at - i)
				moved = root_basis.inverse() * Vector3(o.x, 0.0, o.y)
			anim.track_set_key_value(track, key, undo * ((value as Vector3) - moved))


## Cópia espelhada (esquerda <-> direita) de um clipe já pronto no esqueleto do jogo. Em cada
## quadro, a pose de cada osso no espaço do esqueleto é refletida no plano do meio do corpo e vai
## para o osso do outro lado (".L" <-> ".R"); depois volta para o espaço do pai. Giro e passo de
## lado gravados (root_yaw, root_offset) trocam de sinal.
func _mirrored(anim: Animation) -> Animation:
	var out := anim.duplicate(true) as Animation
	var rest := _rest_locals(_tgt)
	var rest_globals := _target_globals(rest)
	# Eixo esquerda-direita do esqueleto: de um ombro ao outro.
	var axis := Vector3.RIGHT
	var left := _tgt.find_bone("UpperArm.L")
	var right := _tgt.find_bone("UpperArm.R")
	if left != -1 and right != -1:
		axis = (rest_globals[left].origin - rest_globals[right].origin).normalized()
	var flip := Basis(Vector3.RIGHT - 2.0 * axis * axis.x, Vector3.UP - 2.0 * axis * axis.y, Vector3.BACK - 2.0 * axis * axis.z)
	# Faixas por osso: [rotação, posição, escala].
	var tracks := {}
	for track in anim.get_track_count():
		var bone := _tgt.find_bone(String(anim.track_get_path(track)).get_slice(":", 1))
		if bone == -1:
			continue
		var slots: Array = tracks.get(bone, [-1, -1, -1])
		match anim.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				slots[0] = track
			Animation.TYPE_POSITION_3D:
				slots[1] = track
			Animation.TYPE_SCALE_3D:
				slots[2] = track
		tracks[bone] = slots
	var other := PackedInt32Array()
	for bone in _tgt.get_bone_count():
		other.append(_counterpart(bone))
	for slots: Array in tracks.values():
		for track: int in slots:
			if track != -1:
				while out.track_get_key_count(track) > 0:
					out.track_remove_key(track, 0)
	var frames := maxi(1, ceili(anim.length * FPS))
	for frame in frames + 1:
		var time := minf(frame / FPS, anim.length)
		var locals := rest.duplicate()
		for bone: int in tracks:
			var slots: Array = tracks[bone]
			if slots[0] != -1:
				locals[bone].basis = Basis(anim.rotation_track_interpolate(slots[0], time)).scaled(locals[bone].basis.get_scale())
			if slots[1] != -1:
				locals[bone].origin = anim.position_track_interpolate(slots[1], time)
		var globals := _target_globals(locals)
		var mirrored: Array[Transform3D] = []
		mirrored.resize(globals.size())
		for bone in globals.size():
			var source := globals[other[bone]]
			mirrored[bone] = Transform3D(flip * source.basis * flip, flip * source.origin)
		for bone: int in tracks:
			var slots: Array = tracks[bone]
			var parent := _tgt.get_bone_parent(bone)
			var local := (mirrored[parent].affine_inverse() if parent != -1 else Transform3D.IDENTITY) * mirrored[bone]
			if slots[0] != -1:
				out.rotation_track_insert_key(slots[0], time, Quaternion(local.basis.orthonormalized()))
			if slots[1] != -1:
				out.position_track_insert_key(slots[1], time, local.origin)
			var twin: Array = tracks.get(other[bone], [-1, -1, -1])
			if slots[2] != -1 and twin[2] != -1:
				out.scale_track_insert_key(slots[2], time, anim.scale_track_interpolate(twin[2], time))
	if anim.has_meta("root_yaw"):
		var yaw := PackedFloat32Array()
		for value in anim.get_meta("root_yaw") as PackedFloat32Array:
			yaw.append(-value)
		out.set_meta("root_yaw", yaw)
	if anim.has_meta("root_offset"):
		var offsets := PackedVector2Array()
		for value in anim.get_meta("root_offset") as PackedVector2Array:
			offsets.append(Vector2(-value.x, value.y))
		out.set_meta("root_offset", offsets)
	out.set_meta("espelho_de", anim.get_meta("arquivo", ""))
	return out


## Osso do outro lado (".L" <-> ".R"); o próprio osso se for do meio.
func _counterpart(bone: int) -> int:
	var bone_name := _tgt.get_bone_name(bone)
	var twin := ""
	if bone_name.ends_with(".L"):
		twin = bone_name.trim_suffix(".L") + ".R"
	elif bone_name.ends_with(".R"):
		twin = bone_name.trim_suffix(".R") + ".L"
	var found := _tgt.find_bone(twin) if not twin.is_empty() else -1
	return found if found != -1 else bone


## Desloca em Y as faixas `followers` por `offset(y_da_bacia)` em cada quadro.
static func _shift_followers(anim: Animation, body_track: int, followers: Array[int], offset: Callable) -> void:
	var shifts := {}
	for key in anim.track_get_key_count(body_track):
		var time := anim.track_get_key_time(body_track, key)
		shifts[snappedf(time, 0.0001)] = float(offset.call((anim.track_get_key_value(body_track, key) as Vector3).y))
	for track in followers:
		for key in anim.track_get_key_count(track):
			var time := snappedf(anim.track_get_key_time(track, key), 0.0001)
			var value: Vector3 = anim.track_get_key_value(track, key)
			value.y += float(shifts.get(time, 0.0))
			anim.track_set_key_value(track, key, value)


## Tira de cada faixa em `followers` o caminho da bacia (posição dela menos `first`), nos três
## eixos: o clipe fica parado no lugar em que começou.
static func _shift_followers_3d(anim: Animation, body_track: int, followers: Array[int], first: Vector3) -> void:
	var shifts := {}
	for key in anim.track_get_key_count(body_track):
		shifts[snappedf(anim.track_get_key_time(body_track, key), 0.0001)] = first - (anim.track_get_key_value(body_track, key) as Vector3)
	for track in followers:
		for key in anim.track_get_key_count(track):
			var time := snappedf(anim.track_get_key_time(track, key), 0.0001)
			var shift: Vector3 = shifts.get(time, Vector3.ZERO)
			anim.track_set_key_value(track, key, (anim.track_get_key_value(track, key) as Vector3) + shift)


## Corta o começo do clipe até `start` (s): todas as faixas andam para trás no tempo.
static func _trim_start(anim: Animation, start: float) -> void:
	if start <= 0.001:
		return
	for track in anim.get_track_count():
		var kept: Array = []
		var at_start: Variant = null
		match anim.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				at_start = anim.rotation_track_interpolate(track, start)
			Animation.TYPE_POSITION_3D:
				at_start = anim.position_track_interpolate(track, start)
		for key in anim.track_get_key_count(track):
			var time := anim.track_get_key_time(track, key)
			if time > start + 0.0001:
				kept.append([time - start, anim.track_get_key_value(track, key)])
		while anim.track_get_key_count(track) > 0:
			anim.track_remove_key(track, 0)
		if at_start != null:
			anim.track_insert_key(track, 0.0, at_start)
		for pair: Array in kept:
			anim.track_insert_key(track, pair[0], pair[1])
	anim.length = maxf(anim.length - start, 0.05)


static func _position_track(anim: Animation, bone_name: String) -> int:
	for track in anim.get_track_count():
		if anim.track_get_type(track) == Animation.TYPE_POSITION_3D and String(anim.track_get_path(track)).ends_with(":" + bone_name):
			return track
	return -1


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
