extends SceneTree
## Transfere (retarget) as animações de captura de movimento da Universal Animation Library do
## Quaternius (UAL1 e UAL2, CC0, esqueleto estilo UE: pelvis, spine_01..., thigh_l...) para o
## esqueleto dos nossos personagens (Quaternius "Root/Body/Hips/...", com os pés presos na raiz)
## e grava uma biblioteca de animação que todos os personagens usam (mesmo esqueleto).
##
## Rodar (os .glb da UAL ficam fora do projeto, são grandes):
##   godot --headless --path coop-dungeon -s tools/retarget_ual.gd -- UAL1.glb UAL2.glb UAL1_RM.glb UAL2_RM.glb
## Os arquivos "_RM" (com o deslocamento gravado, "root motion") só servem para medir a velocidade
## de cada clipe de locomoção: o jogo toca a animação nessa proporção da velocidade real, para o
## pé não deslizar no chão (meta "ground_speed" em m/s e "ground_dir", direção no modelo).
##
## Como funciona:
## 1. Pose de referência em T dos dois lados: a UAL já descansa em T; a nossa parte da pose em que a
##    malha foi presa nos ossos (ligação da pele) e cada osso dos braços, pernas, coluna e dedos é
##    girado (só a direção) até apontar para onde o osso correspondente da UAL aponta.
## 2. A cada quadro, a rotação de cada osso da UAL em relação à pose em T (no espaço do personagem)
##    é aplicada à pose em T do nosso osso correspondente.
## 3. Bacia: anda o mesmo tanto (proporcional à altura do quadril). Pés (controladores na raiz):
##    a rotação vem do pé da UAL e a posição vai para o fim da canela, como no modelo original.

## Corpo feminino (assets/characters/Woman.scn): UAL_TARGET e UAL_OUT no ambiente, ex.
##   UAL_TARGET=res://assets/characters/Woman.scn UAL_OUT=res://assets/animations/ual_humanoid_f.res
var OUT := OS.get_environment("UAL_OUT") if OS.get_environment("UAL_OUT") else "res://assets/animations/ual_humanoid.res"
var TARGET_MODEL := OS.get_environment("UAL_TARGET") if OS.get_environment("UAL_TARGET") else "res://assets/characters/Adventurer.glb"
var SKELETON_PATH := "CharacterArmature/Skeleton3D"
const FPS := 30.0

## Nosso osso -> osso da UAL.
const MAP := {
	"Body": "pelvis", "Abdomen": "spine_01", "Torso": "spine_02", "Chest": "spine_03",
	"Neck": "neck_01", "Head": "Head",
	"Shoulder.L": "clavicle_l", "UpperArm.L": "upperarm_l", "LowerArm.L": "lowerarm_l", "Wrist.L": "hand_l",
	"Shoulder.R": "clavicle_r", "UpperArm.R": "upperarm_r", "LowerArm.R": "lowerarm_r", "Wrist.R": "hand_r",
	"Index2.L": "index_01_l", "Index3.L": "index_02_l", "Index4.L": "index_03_l",
	"Middle2.L": "middle_01_l", "Middle3.L": "middle_02_l", "Middle4.L": "middle_03_l",
	"Ring2.L": "ring_01_l", "Ring3.L": "ring_02_l", "Ring4.L": "ring_03_l",
	"Pinky2.L": "pinky_01_l", "Pinky3.L": "pinky_02_l", "Pinky4.L": "pinky_03_l",
	"Thumb1.L": "thumb_01_l", "Thumb2.L": "thumb_02_l", "Thumb3.L": "thumb_03_l",
	"Index2.R": "index_01_r", "Index3.R": "index_02_r", "Index4.R": "index_03_r",
	"Middle2.R": "middle_01_r", "Middle3.R": "middle_02_r", "Middle4.R": "middle_03_r",
	"Ring2.R": "ring_01_r", "Ring3.R": "ring_02_r", "Ring4.R": "ring_03_r",
	"Pinky2.R": "pinky_01_r", "Pinky3.R": "pinky_02_r", "Pinky4.R": "pinky_03_r",
	"Thumb1.R": "thumb_01_r", "Thumb2.R": "thumb_02_r", "Thumb3.R": "thumb_03_r",
	"UpperLeg.L": "thigh_l", "LowerLeg.L": "calf_l", "Foot.L": "foot_l",
	"UpperLeg.R": "thigh_r", "LowerLeg.R": "calf_r", "Foot.R": "foot_r",
}
## Para levar a nossa pose em A até a T: [nosso osso, ponto para onde aponta (osso), osso UAL,
## ponto UAL]. Em ordem da raiz para as pontas.
const ALIGN := [
	["Abdomen", "Torso", "spine_01", "spine_02"], ["Torso", "Chest", "spine_02", "spine_03"],
	["Chest", "Neck", "spine_03", "neck_01"], ["Neck", "Head", "neck_01", "Head"],
	["UpperArm.L", "LowerArm.L", "upperarm_l", "lowerarm_l"], ["LowerArm.L", "Wrist.L", "lowerarm_l", "hand_l"],
	["Wrist.L", "Middle2.L", "hand_l", "middle_01_l"],
	["UpperArm.R", "LowerArm.R", "upperarm_r", "lowerarm_r"], ["LowerArm.R", "Wrist.R", "lowerarm_r", "hand_r"],
	["Wrist.R", "Middle2.R", "hand_r", "middle_01_r"],
	["UpperLeg.L", "LowerLeg.L", "thigh_l", "calf_l"], ["LowerLeg.L", "@ankle.L", "calf_l", "foot_l"],
	["UpperLeg.R", "LowerLeg.R", "thigh_r", "calf_r"], ["LowerLeg.R", "@ankle.R", "calf_r", "foot_r"],
]
const FINGERS := ["Index", "Middle", "Ring", "Pinky"]
const FINGERS_UAL := ["index", "middle", "ring", "pinky"]

## Animações que vão para o jogo (nome na UAL). As que terminam em _Loop repetem.
const CLIPS := [
	# Parado, andar, correr, sprint, virar.
	"Idle_Loop", "Idle_LookAround_Loop", "Idle_Tired_Loop", "Idle_Talking_Loop", "Idle_FoldArms_Loop", "Idle_TalkingPhone_Loop",
	"Walk_Fwd_Loop", "Walk_Bwd_Loop", "Walk_L_Loop", "Walk_R_Loop", "Walk_Fwd_L_Loop", "Walk_Fwd_R_Loop", "Walk_Bwd_L_Loop", "Walk_Bwd_R_Loop",
	"Walk_Loop", "Walk_Carry_Loop",
	"Jog_Fwd_Loop", "Jog_Bwd_Loop", "Jog_Left_Loop", "Jog_Right_Loop", "Jog_Fwd_L_Loop", "Jog_Fwd_R_Loop", "Jog_Bwd_L_Loop", "Jog_Bwd_R_Loop",
	"Jog_Fwd_LeanL_Loop", "Jog_Fwd_LeanR_Loop",
	"Sprint_Enter", "Sprint_Loop", "Sprint_Exit", "Turn90_L", "Turn90_R", "Turn180_L", "Turn180_R",
	"Crouch_Idle_Loop", "Crouch_Fwd_Loop", "Crouch_Bwd_Loop", "Crouch_Left_Loop", "Crouch_Right_Loop",
	# Pulo, queda, rolar, esquivar, escalar.
	"Jump_Start", "Jump_Loop", "Jump_Land", "Roll", "Dodge_Left", "Dodge_Right", "ClimbUp_1m", "ClimbUp_2m", "ClimbLedge", "StepUp", "SafetyVault",
	# Armas e combate.
	"Pistol_Idle_Loop", "Pistol_Aim_Neutral", "Pistol_Aim_Up", "Pistol_Aim_Down", "Pistol_Shoot", "Pistol_Reload",
	"Punch_Jab", "Punch_Cross", "Kick", "Melee_Hook", "Melee_Uppercut", "Melee_Knee", "Melee_Combo",
	"Sword_Idle", "Sword_Attack", "Sword_Attack_Standing", "Sword_Light_A", "Sword_Light_B", "Sword_Light_C",
	"Sword_Regular_A", "Sword_Regular_B", "Sword_Regular_C", "Sword_Heavy_A", "Sword_Block", "Sword_Dash",
	"OverhandThrow", "Spell_Simple_Shoot",
	# Ações.
	"PickUp_Kneeling", "PickUp_Table", "Interact", "Chest_Open", "Consume", "Drink", "Bandage_Loop", "Fixing_Kneeling",
	"Celebration", "Yes", "Idle_No_Loop", "Surprise",
	# Apanhar e morrer.
	"Hit_Chest", "Hit_Head", "Hit_Stomach", "Hit_Shoulder_L", "Hit_Shoulder_R", "Hit_Knockback", "Death01", "Death02",
	"KipUp", "LayToIdle",
	# Criaturas (zumbi para os corrompidos).
	"Zombie_Idle_Loop", "Zombie_Walk_Fwd_Loop", "Zombie_Run_Fwd_Loop", "Zombie_Bite", "Zombie_Scratch", "Zombie_Spawn",
	# Sentar e conversar (NPCs).
	"Sitting_Idle_Loop", "Sitting_Talking_Loop", "GroundSit_Idle_Loop", "Counter_Idle_Loop",
]

var _src: Skeleton3D
var _tgt: Skeleton3D
var _src_rest_globals: Array[Transform3D] = []
var _tgt_ref_locals: Array[Transform3D] = []
var _tgt_ref_globals: Array[Transform3D] = []
## Pé: posição do pé no espaço da canela (como no modelo) e a rotação de referência (pose do modelo).
var _ankle_local := {}
var _foot_ref_basis := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Passe os caminhos dos .glb da UAL depois de --")
		quit(1)
		return
	var target: Node3D = (load(TARGET_MODEL) as PackedScene).instantiate()
	_tgt = target.find_children("*", "Skeleton3D", true, false)[0]
	SKELETON_PATH = str(target.get_path_to(_tgt))
	_build_target_reference(target)
	var library := AnimationLibrary.new()
	var made := 0
	var speeds := {}
	for path in args:
		if path.get_file().get_basename().ends_with("_RM"):
			_read_speeds(path, speeds)
	for path in args:
		if path.get_file().get_basename().ends_with("_RM"):
			continue
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(path, state) != OK:
			push_error("Não abriu " + path)
			continue
		var scene: Node3D = doc.generate_scene(state)
		_src = scene.find_children("*", "Skeleton3D", true, false)[0]
		var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
		_src_rest_globals = _globals(_src, _rest_locals(_src))
		for clip_name: String in CLIPS:
			if library.has_animation(clip_name) or not player.has_animation(clip_name):
				continue
			library.add_animation(clip_name, _retarget(player.get_animation(clip_name), clip_name))
			made += 1
		scene.free()
	# Velocidade de cada clipe (na escala do nosso personagem: quadril mais baixo, passo menor).
	var hip_scale := _tgt_ref_globals[_tgt.find_bone("Body")].origin.y / 0.92
	for clip_name: String in speeds:
		if library.has_animation(clip_name):
			var motion: Vector2 = speeds[clip_name]
			library.get_animation(clip_name).set_meta("ground_speed", motion.length() * hip_scale)
			library.get_animation(clip_name).set_meta("ground_dir", motion.normalized() if motion.length() > 0.01 else Vector2.ZERO)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var err := ResourceSaver.save(library, OUT, ResourceSaver.FLAG_COMPRESS)
	print("animações transferidas: %d -> %s (%s)" % [made, OUT, error_string(err)])
	for clip_name: String in library.get_animation_list():
		if clip_name.contains("Walk") or clip_name.contains("Jog") or clip_name.contains("Sprint") or clip_name.contains("Run") or clip_name.contains("Crouch_"):
			print("  %-24s %.2f m/s" % [clip_name, float(library.get_animation(clip_name).get_meta("ground_speed", 0.0))])
	var missing := CLIPS.filter(func(c: String) -> bool: return not library.has_animation(c))
	if not missing.is_empty():
		print("não achadas: ", missing)
	target.free()
	quit()


## Pose em T do nosso esqueleto (ver o comentário do topo).
func _build_target_reference(target: Node3D) -> void:
	# Referência = a pose em que a malha foi presa nos ossos (ligação da pele), não o "descanso"
	# do esqueleto: neste modelo o descanso tem as pernas abertas e giradas, e a pele deforma em
	# relação à ligação. Osso sem pele (raiz, polos) fica no descanso.
	var binds := _bind_globals(target)
	var rest_globals := _globals(_tgt, _rest_locals(_tgt))
	var ref_globals: Array[Transform3D] = []
	for bone in _tgt.get_bone_count():
		ref_globals.append(binds.get(bone, rest_globals[bone]))
	_tgt_ref_locals = []
	for bone in _tgt.get_bone_count():
		var parent := _tgt.get_bone_parent(bone)
		_tgt_ref_locals.append((ref_globals[parent].affine_inverse() if parent != -1 else Transform3D.IDENTITY) * ref_globals[bone])
	for side: String in ["L", "R"]:
		var foot := _tgt.find_bone("Foot." + side)
		var shin := _tgt.find_bone("LowerLeg." + side)
		_ankle_local[side] = ref_globals[shin].affine_inverse() * ref_globals[foot].origin
	var src_doc := GLTFDocument.new()
	var src_state := GLTFState.new()
	src_doc.append_from_file(OS.get_cmdline_user_args()[0], src_state)
	var src_scene: Node3D = src_doc.generate_scene(src_state)
	var src: Skeleton3D = src_scene.find_children("*", "Skeleton3D", true, false)[0]
	var src_globals := _globals(src, _rest_locals(src))
	var pairs: Array = ALIGN.duplicate()
	for side: String in ["L", "R"]:
		var s := side.to_lower()
		for f in FINGERS.size():
			for k in 2:
				pairs.append(["%s%d.%s" % [FINGERS[f], k + 2, side], "%s%d.%s" % [FINGERS[f], k + 3, side],
						"%s_0%d_%s" % [FINGERS_UAL[f], k + 1, s], "%s_0%d_%s" % [FINGERS_UAL[f], k + 2, s]])
		pairs.append(["Thumb1.%s" % side, "Thumb2.%s" % side, "thumb_01_%s" % s, "thumb_02_%s" % s])
		pairs.append(["Thumb2.%s" % side, "Thumb3.%s" % side, "thumb_02_%s" % s, "thumb_03_%s" % s])
	for pair: Array in pairs:
		var bone := _tgt.find_bone(pair[0])
		var src_bone := src.find_bone(pair[2])
		var src_to := src.find_bone(pair[3])
		if bone == -1 or src_bone == -1 or src_to == -1:
			continue
		var globals := _globals(_tgt, _tgt_ref_locals)
		var to_point: Vector3
		if String(pair[1]).begins_with("@ankle."):
			var side := String(pair[1]).get_slice(".", 1)
			to_point = globals[bone] * (_ankle_local[side] as Vector3)
		else:
			var to_bone := _tgt.find_bone(pair[1])
			if to_bone == -1:
				continue
			to_point = globals[to_bone].origin
		var have := (to_point - globals[bone].origin).normalized()
		var want := (src_globals[src_to].origin - src_globals[src_bone].origin).normalized()
		if have.length() < 0.5 or want.length() < 0.5:
			continue
		var swing := Basis(Quaternion(have, want))
		var parent := _tgt.get_bone_parent(bone)
		var parent_global := globals[parent] if parent != -1 else Transform3D.IDENTITY
		var new_global := Transform3D(swing * globals[bone].basis, globals[bone].origin)
		_tgt_ref_locals[bone] = parent_global.affine_inverse() * new_global
	_tgt_ref_globals = _globals(_tgt, _tgt_ref_locals)
	# Pés na pose em T: presos na canela já alinhada do jeito que o modelo foi feito (pose de
	# ligação), senão o sapato (meio pé, meio canela na pele) estica.
	for side: String in ["L", "R"]:
		var foot := _tgt.find_bone("Foot." + side)
		var shin := _tgt.find_bone("LowerLeg." + side)
		var shin_bind: Transform3D = ref_globals[shin]
		var foot_bind: Transform3D = ref_globals[foot]
		var foot_ref := _tgt_ref_globals[shin] * shin_bind.affine_inverse() * foot_bind
		_ankle_local[side] = _tgt_ref_globals[shin].affine_inverse() * foot_ref.origin
		_foot_ref_basis[side] = foot_ref.basis.orthonormalized()
	src_scene.free()


func _retarget(source: Animation, clip_name: String) -> Animation:
	var out := Animation.new()
	out.length = source.length
	if clip_name.ends_with("_Loop"):
		out.loop_mode = Animation.LOOP_LINEAR
	var tracks := {}
	for bone in _tgt.get_bone_count():
		var bone_name := _tgt.get_bone_name(bone)
		if not MAP.has(bone_name) and not bone_name in ["Hips"]:
			continue
		var path := NodePath("%s:%s" % [SKELETON_PATH, bone_name])
		var rotation_track := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(rotation_track, path)
		var position_track := -1
		if bone_name == "Body" or bone_name.begins_with("Foot."):
			position_track = out.add_track(Animation.TYPE_POSITION_3D)
			out.track_set_path(position_track, path)
		tracks[bone] = [rotation_track, position_track]
	var src_tracks := _source_tracks(source)
	var pelvis := _src.find_bone("pelvis")
	var body := _tgt.find_bone("Body")
	var scale := _tgt_ref_globals[body].origin.y / maxf(_src_rest_globals[pelvis].origin.y, 0.01)
	var frames := maxi(1, ceili(source.length * FPS))
	for frame in frames + 1:
		var time := minf(frame / FPS, source.length)
		var src_globals := _globals(_src, _source_locals(source, src_tracks, time))
		var locals := _tgt_ref_locals.duplicate()
		var globals: Array[Transform3D] = []
		globals.resize(_tgt.get_bone_count())
		# Pés por último: estão presos na raiz, mas a posição vem do fim da canela.
		var order := _order(_tgt)
		for side: String in ["L", "R"]:
			var foot_index := _tgt.find_bone("Foot." + side)
			order.erase(foot_index)
			order.append(foot_index)
		for bone in order:
			var parent := _tgt.get_bone_parent(bone)
			var parent_global := globals[parent] if parent != -1 else Transform3D.IDENTITY
			var global := parent_global * _tgt_ref_locals[bone]
			var bone_name := _tgt.get_bone_name(bone)
			if MAP.has(bone_name):
				var src_bone := _src.find_bone(MAP[bone_name])
				var delta := src_globals[src_bone].basis.orthonormalized() * _src_rest_globals[src_bone].basis.orthonormalized().inverse()
				if bone_name.begins_with("Foot."):
					var side := bone_name.get_slice(".", 1)
					var shin := _tgt.find_bone("LowerLeg." + side)
					global = Transform3D(delta * (_foot_ref_basis[side] as Basis), globals[shin] * (_ankle_local[side] as Vector3))
				else:
					global = Transform3D(delta * _tgt_ref_globals[bone].basis, global.origin)
					if bone == body:
						global.origin = _tgt_ref_globals[body].origin + (src_globals[pelvis].origin - _src_rest_globals[pelvis].origin) * scale
			globals[bone] = global
			locals[bone] = parent_global.affine_inverse() * global
		for bone: int in tracks:
			var pair: Array = tracks[bone]
			out.rotation_track_insert_key(pair[0], time, Quaternion(locals[bone].basis.orthonormalized()))
			if pair[1] != -1:
				out.position_track_insert_key(pair[1], time, locals[bone].origin)
	return out


## Deslocamento médio por segundo (x, z) do osso "root" de cada clipe com root motion.
static func _read_speeds(path: String, speeds: Dictionary) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return
	var scene: Node3D = doc.generate_scene(state)
	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	for clip_name: StringName in player.get_animation_list():
		var clip := player.get_animation(clip_name)
		for track in clip.get_track_count():
			if clip.track_get_type(track) != Animation.TYPE_POSITION_3D or not String(clip.track_get_path(track)).ends_with(":root"):
				continue
			var count := clip.track_get_key_count(track)
			if count < 2 or clip.length <= 0.0:
				continue
			var delta: Vector3 = clip.track_get_key_value(track, count - 1) - clip.track_get_key_value(track, 0)
			speeds[String(clip_name)] = Vector2(delta.x, delta.z) / clip.length
	scene.free()


## Trilhas do clipe de origem por osso: {osso: [trilha de rotação, trilha de posição]}.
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


static func _globals(skeleton: Skeleton3D, locals: Array[Transform3D]) -> Array[Transform3D]:
	var globals: Array[Transform3D] = []
	globals.resize(skeleton.get_bone_count())
	for bone in _order(skeleton):
		var parent := skeleton.get_bone_parent(bone)
		globals[bone] = (globals[parent] if parent != -1 else Transform3D.IDENTITY) * locals[bone]
	return globals


## Pose de ligação da pele (como o modelo foi feito), por osso.
static func _bind_globals(model: Node) -> Dictionary:
	var result := {}
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null:
			continue
		for i in mesh.skin.get_bind_count():
			var bone := skeleton.find_bone(String(mesh.skin.get_bind_name(i)))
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
