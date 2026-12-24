class_name CharacterAnimator
extends RefCounted
## Animação de um personagem (herói ou criatura) sobre o AnimationPlayer do modelo.
## O jogo pede AÇÕES ("move", "slash", "hit"...) e o mapa do tipo de corpo (AnimSets)
## escolhe o clipe. Junta num lugar só: tocar com duração certa, recomeçar, congelar
## (hit-stop), animações montadas por código e o estado que vai pela rede.

const DEFAULT_BLEND := 0.15
## Troca entre clipes de locomoção (direção, andar/trote/sprint): mais longa, para fluir.
const LOCOMOTION_BLEND := 0.22
## Velocidade da animação de locomoção em relação à do clipe: limites (fora disso, troca de clipe).
const MIN_PLAYBACK := 0.55
const MAX_PLAYBACK := 1.7
## Clipes a partir desta velocidade são de corrida (trote, sprint).
const RUN_CLIP_SPEED := 2.5
const RUN_MIN_PLAYBACK := 1.12
const WALK_MAX_PLAYBACK := 2.1
## Abaixo disso (m/s) é andar; acima, trote.
const WALK_MAX_SPEED := 2.2

## Ação e clipe tocando agora.
var current := "":
	set(value):
		current = value
		if _arm_steady:
			_arm_steady.airborne = value in AIR_ACTIONS
var clip := ""
var speed := 1.0
## Sobe a cada recomeço, para os clientes saberem que é um golpe novo e não o mesmo.
var serial := 0

var _anim: AnimationPlayer
var _actions: Dictionary
## Classes novas pelo caminho (não pelo class_name): funciona mesmo com o editor ainda sem
## registrar as classes depois de um git pull.
const HitReactScript := preload("res://characters/hit_react.gd")
var _hit_react: HitReactScript
const FeelScript := preload("res://characters/locomotion_feel.gd")
var _feel: Node
const ArmSteadyScript := preload("res://characters/arm_steady.gd")
var _arm_steady: ArmSteadyScript
## Ações no ar: os braços não trocam de balanço de vez (ArmSteady).
const AIR_ACTIONS := ["jump", "jump_run", "fall"]


## Pés no chão (IK), tronco com peso e braços firmes no ar: só para quem a câmera acompanha de perto (heróis).
func enable_feel(collision_mask: int) -> void:
	if _feel or _hit_react == null:
		return
	var skeleton := _hit_react.get_parent() as Skeleton3D
	if skeleton == null:
		return
	_feel = FeelScript.new()
	_feel.setup(skeleton, collision_mask)
	# Antes do tranco do golpe (que vem por cima).
	skeleton.add_child(_feel)
	skeleton.move_child(_feel, _hit_react.get_index())
	_arm_steady = ArmSteadyScript.new()
	_arm_steady.setup(skeleton)
	skeleton.add_child(_arm_steady)
	skeleton.move_child(_arm_steady, _feel.get_index())


## O pé pisou num degrau (host e clientes): `call` recebe o ponto no mundo.
func on_stair_step(call: Callable) -> void:
	if _feel:
		_feel.stepped = call


## Com os pés numa escada agora?
func on_stairs() -> bool:
	return _feel != null and _feel.on_stairs()


## Arma comprida na mão: no ar, as duas mãos continuam nela.
func set_two_handed(on: bool) -> void:
	if _arm_steady:
		_arm_steady.two_handed = on


## `only`: começo do nome das ações que este corpo usa (vazio = todas). O tocador indexa todos os clipes
## que recebe, um por um, no primeiro quadro: com as centenas do herói, cada inimigo travava ~50 ms ao nascer.
func _init(model: Node, anim_set: Dictionary, only: Array = []) -> void:
	_actions = anim_set.get("actions", {})
	_anim = model.find_child("AnimationPlayer", true, false)
	if _anim == null:
		return
	# Qualquer esqueleto humanoide fica com os nomes de osso do jogo (animações, IK, roupa).
	RigProfileScript.normalize_model(model)
	if anim_set.get("rig") == "quaternius_humanoid":
		var skeletons := model.find_children("*", "Skeleton3D", true, false)
		if not skeletons.is_empty():
			ProceduralAnims.install(_anim, skeletons[0], model.get_path_to(skeletons[0]))
			_hit_react = HitReactScript.new()
			_hit_react.setup(skeletons[0])
			skeletons[0].add_child(_hit_react)
	# Bibliotecas extras (captura de movimento), depois das montadas por código (que mexem só
	# nos clipes do próprio modelo).
	# O modelo pode trazer as suas (corpo feminino: as mesmas animações nas proporções dela).
	var libraries: Dictionary = model.get_meta("anim_libraries", anim_set.get("libraries", {}))
	for library_name: String in libraries:
		if not _anim.has_animation_library(library_name) and ResourceLoader.exists(libraries[library_name]):
			_anim.add_animation_library(library_name, load(libraries[library_name]))
	if not only.is_empty():
		_keep_only(only)
	for action: String in anim_set.get("loop", []):
		var looped := _clip_for(action)
		if looped:
			_anim.get_animation(looped).loop_mode = Animation.LOOP_LINEAR


## Bibliotecas enxutas já montadas: biblioteca inteira + ações -> só os clipes delas.
static var _slim := {}


func _keep_only(only: Array) -> void:
	var wanted := {}
	for action: String in _actions:
		if only.any(func(start: String) -> bool: return action.begins_with(start)):
			wanted[_clip_for(action)] = true
	for library_name: StringName in _anim.get_animation_library_list():
		var whole := _anim.get_animation_library(library_name)
		var key := [whole, wanted.keys()]
		if not _slim.has(key):
			var slim := AnimationLibrary.new()
			for clip_name: StringName in whole.get_animation_list():
				if wanted.has(String(clip_name) if library_name.is_empty() else "%s/%s" % [library_name, clip_name]):
					slim.add_animation(clip_name, whole.get_animation(clip_name))
			_slim[key] = slim
		_anim.remove_animation_library(library_name)
		_anim.add_animation_library(library_name, _slim[key])


const MatcherScript := preload("res://characters/motion_matcher.gd")
const RigProfileScript := preload("res://characters/rig_profile.gd")
var _matcher: MatcherScript
## Um banco de motion matching por postura: "" = mãos livres; "_rifle" = arma comprida abaixada
## nas duas mãos. A ação da postura é a ação base + sufixo ("walk_rifle"); a que faltar usa a base.
const STANCES := ["", "_rifle"]
var _matchers := {}
var _stance := ""


## Liga o motion matching na locomoção (um banco por postura, montado dos clipes de
## andar/trotar/correr/parado que o mapa de animação liga a cada ação).
func enable_matching() -> void:
	if _anim == null:
		return
	var skeletons := _anim.get_parent().find_children("*", "Skeleton3D", true, false) if _anim.get_parent() else []
	if skeletons.is_empty():
		return
	for stance: String in STANCES:
		if stance != "" and not has("idle" + stance):
			continue
		var clips := {}
		for action: String in MatcherScript.FORWARD_ACTIONS + MatcherScript.SIDE_ACTIONS:
			var found := _clip_for(action + stance) if has(action + stance) else _clip_for(action)
			if found and not clips.has(found):
				clips[found] = action in MatcherScript.FORWARD_ACTIONS
		var matcher := MatcherScript.new(_anim, skeletons[0], clips)
		if matcher.ready():
			_matchers[stance] = matcher
	_matcher = _matchers.get("", null)


## O jogo avisa quando está no ar de verdade (pulo/queda): pernas fecham já na saída.
## Clipe de captura (Mixamo) já traz as pernas do pulo: aí a pose montada por código não entra.
func set_airborne(on: bool) -> void:
	if _feel:
		_feel.airborne = on
		_feel.tuck = 0.0 if clip and _anim.has_animation(clip) and _anim.get_animation(clip).has_meta("mixamo") else 1.0


## Toca a ação a partir de `from` (s do clipe), na velocidade `rate`.
func play_from(action: String, from: float, rate := 1.0, blend := DEFAULT_BLEND) -> bool:
	var found := _clip_for(action)
	if found.is_empty():
		return false
	play(action, _anim.get_animation(found).length / maxf(rate, 0.01), true, blend)
	_anim.seek(clampf(from, 0.0, _anim.get_animation(found).length), true)
	return true


## Muda o ritmo da ação que está tocando, sem recomeçar.
func set_rate(rate: float) -> void:
	if clip and absf(rate - speed) > 0.01:
		speed = rate
		_anim.play(clip, -1.0, rate)


## Instante (s) em que o pé sai do chão no clipe de pulo (o importador marca; 0 se não marcou).
func takeoff_time(action: String) -> float:
	var found := _clip_for(action)
	return float(_anim.get_animation(found).get_meta("takeoff", 0.0)) if found else 0.0


## Instante (s) em que o pé volta ao chão no clipe de pulo (o importador marca; fim do clipe se não marcou).
func touchdown_time(action: String) -> float:
	var found := _clip_for(action)
	if found.is_empty():
		return 0.0
	return float(_anim.get_animation(found).get_meta("touchdown", _anim.get_animation(found).length))


## Subida do corpo gravada no clipe (escalada: ficha do clipe com root_motion "extract"): altura (m) em
## `time`. Sem curva, devolve -1 (quem chama usa o próprio caminho).
func root_rise(action: String, time: float) -> float:
	return _sample_root(action, "root_motion", time, -1.0)


## Subida total do clipe (m) no fim; 0 sem curva.
func root_total(action: String) -> float:
	var curve := _root_curve(action, "root_motion")
	return curve[curve.size() - 1] if not curve.is_empty() else 0.0


## Giro do corpo gravado no clipe de virada (rad em torno do eixo vertical, + = esquerda) em
## `time`; 0 sem curva (ficha do clipe com root_yaw ligado).
func root_yaw(action: String, time: float) -> float:
	return _sample_root(action, "root_yaw", time, 0.0)


## Giro total do clipe de virada (rad); 0 sem curva.
func root_yaw_total(action: String) -> float:
	var curve := _root_curve(action, "root_yaw")
	return curve[curve.size() - 1] if not curve.is_empty() else 0.0


## Caminho do corpo no chão gravado no clipe de virada, desde o começo dela, em `time` (m no mundo;
## y = para a frente que o herói tinha no começo, x = para o lado que o giro positivo leva).
func root_offset(action: String, time: float) -> Vector2:
	var found := _clip_for(action)
	if found.is_empty():
		return Vector2.ZERO
	var animation := _anim.get_animation(found)
	var curve: PackedVector2Array = animation.get_meta("root_offset", PackedVector2Array())
	if curve.is_empty():
		return Vector2.ZERO
	var at := clampf(time, 0.0, animation.length) * float(animation.get_meta("root_motion_fps", 30.0))
	var i := mini(int(at), curve.size() - 1)
	var skeleton := _hit_react.get_parent() as Node3D if _hit_react else null
	var scale := skeleton.global_basis.get_scale().x if skeleton else 1.0
	return curve[i].lerp(curve[mini(i + 1, curve.size() - 1)], at - i) * scale


func _sample_root(action: String, key: String, time: float, missing: float) -> float:
	var curve := _root_curve(action, key)
	if curve.is_empty():
		return missing
	var animation := _anim.get_animation(_clip_for(action))
	var at := clampf(time, 0.0, animation.length) * float(animation.get_meta("root_motion_fps", 30.0))
	var i := mini(int(at), curve.size() - 1)
	return lerpf(curve[i], curve[mini(i + 1, curve.size() - 1)], at - i)


func _root_curve(action: String, key: String) -> PackedFloat32Array:
	var found := _clip_for(action)
	if found.is_empty():
		return PackedFloat32Array()
	return _anim.get_animation(found).get_meta(key, PackedFloat32Array())


## Mãos presas em pontos do mundo ({"L": pos, "R": pos}), com peso 0..1 (0 solta).
func set_hands(targets: Dictionary, weight: float) -> void:
	if _feel:
		_feel.hand_targets = targets
		_feel.hand_weight = weight


## Pés presos em pontos do mundo ({"L": tornozelo, "R": tornozelo}), com peso 0..1 (0 solta).
## Movimento de travessia tocando: a captura conduz o corpo (ver LocomotionFeel.scripted).
func set_scripted(on: bool) -> void:
	if _feel:
		_feel.scripted = on


func set_feet(targets: Dictionary, weight: float) -> void:
	if _feel:
		_feel.foot_targets = targets
		_feel.foot_weight = weight


func matching() -> bool:
	return _matcher != null


## Locomoção por motion matching (velocidades no espaço do corpo: x = lado, y = frente), no banco
## da postura `stance` (STANCES; sem banco dela, o de mãos livres).
func play_matched(delta: float, velocity: Vector2, desired: Vector2, forward_only: bool, stance := "") -> void:
	if not _matchers.has(stance):
		stance = ""
	if stance != _stance:
		_matcher.release()
		_stance = stance
		_matcher = _matchers[stance]
		current = ""
	if current != "matched":
		_matcher.release()
		current = "matched"
	if _matcher.update(delta, velocity, desired, forward_only):
		clip = _matcher.current_clip()
	speed = _matcher.rate
	if _feel:
		_feel.stride = _matcher.stride


## O modelo sabe fazer essa ação?
## A captura que a ação toca neste corpo (null se não tem).
func animation(action: String) -> Animation:
	var found := _clip_for(action)
	return _anim.get_animation(found) if found else null


## Esqueleto do corpo.
func skeleton() -> Skeleton3D:
	return _hit_react.get_parent() as Skeleton3D if _hit_react else null


func has(action: String) -> bool:
	return not _clip_for(action).is_empty()


func length(action: String) -> float:
	var found := _clip_for(action)
	return _anim.get_animation(found).length if found else 0.0


## Toca a ação. Com `duration`, ajusta a velocidade para durar esse tempo.
## `restart` recomeça mesmo se já estiver tocando. Retorna false se o modelo não sabe.
func play(action: String, duration := 0.0, restart := false, blend := DEFAULT_BLEND) -> bool:
	var found := _clip_for(action)
	if found.is_empty():
		return false
	if current == action and _anim.is_playing() and not restart:
		return true
	if current == "matched" and _matcher:
		_matcher.release()
		if _feel:
			_feel.stride = 1.0
	speed = _anim.get_animation(found).length / duration if duration > 0.0 else 1.0
	_anim.play(found, blend, speed)
	if restart:
		_anim.seek(0.0, true)
		serial += 1
	current = action
	clip = found
	return true


## Locomoção: toca o clipe da ação na velocidade da passada casada com a velocidade real
## (`ground_speed` em m/s), para o pé não deslizar. Clipe sem a medida toca normal.
func play_move(action: String, ground_speed: float, blend := LOCOMOTION_BLEND) -> bool:
	var found := _clip_for(action)
	if found.is_empty():
		return false
	var natural := float(_anim.get_animation(found).get_meta("ground_speed", 0.0))
	var wanted := clampf(ground_speed / natural, MIN_PLAYBACK, MAX_PLAYBACK) if natural > 0.1 and ground_speed > 0.05 else 1.0
	# Corrida (trote/sprint) nunca toca abaixo da cadência própria: os clipes andam mais rápido
	# que o herói, e tocados devagar viram passada longa e lenta (perna esticada). Cadência um
	# pouco acima dá passos curtos e ligeiros; o pé escorrega um tiquinho, ninguém repara.
	if natural >= RUN_CLIP_SPEED:
		wanted = maxf(wanted, RUN_MIN_PLAYBACK)
	# Andar ligeiro: o clipe de andar é um passeio (~1 m/s); deixa acelerar mais que o limite
	# geral para o pé acompanhar o chão no andar do herói (2 m/s).
	elif natural > 0.1 and ground_speed > 0.05:
		wanted = clampf(ground_speed / natural, MIN_PLAYBACK, WALK_MAX_PLAYBACK)
	if current == "matched" and _matcher:
		_matcher.release()
		if _feel:
			_feel.stride = 1.0
	if current == action and _anim.is_playing():
		# Mesmo clipe: só ajusta a velocidade (continua de onde está).
		if absf(wanted - speed) > 0.04:
			speed = wanted
			_anim.play(found, blend, speed)
		return true
	# Troca de clipe de passo (direção, andar/correr): o novo entra no mesmo ponto do passo
	# em que o anterior estava (mesmo pé à frente), senão as pernas dão um salto na troca.
	var phase := -1.0
	if _anim.is_playing() and _is_step_clip(clip) and _is_step_clip(found) and _anim.current_animation == clip:
		var old := _anim.get_animation(clip)
		phase = fposmod(_anim.current_animation_position / old.length - step_phase(old), 1.0)
	speed = wanted
	_anim.play(found, blend, speed)
	if phase >= 0.0:
		var fresh := _anim.get_animation(found)
		_anim.seek(fposmod(phase + step_phase(fresh), 1.0) * fresh.length, false)
	current = action
	clip = found
	return true


## Quanto o pé está à frente do quadril (coxa + canela, ossos apontam para +Y local).
static func _foot_reach(animation: Animation, thigh: int, shin: int, time: float) -> float:
	var upper := animation.rotation_track_interpolate(thigh, time)
	var lower := animation.rotation_track_interpolate(shin, time)
	return (upper * (Vector3.UP + lower * Vector3.UP)).z


## Instante do impacto do golpe (s, no clipe): quando o braço direito gira mais rápido.
func impact_time(action: String) -> float:
	var found := _clip_for(action)
	if found.is_empty():
		return 0.0
	var animation := _anim.get_animation(found)
	if animation.has_meta("impact"):
		return float(animation.get_meta("impact"))
	var tracks := []
	for track in animation.get_track_count():
		var bone := String(animation.track_get_path(track)).get_slice(":", 1)
		if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D and bone in ["UpperArm.R", "LowerArm.R"]:
			tracks.append(track)
	var best := 0.0
	var best_time := 0.0
	var step := 1.0 / 60.0
	var time := 0.0
	while time < animation.length - step and not tracks.is_empty():
		var turn := 0.0
		for track: int in tracks:
			turn += animation.rotation_track_interpolate(track, time).angle_to(animation.rotation_track_interpolate(track, time + step))
		if turn > best:
			best = turn
			best_time = time
		time += step
	animation.set_meta("impact", best_time)
	return best_time


static func _is_step_clip(name: String) -> bool:
	return name.contains("Walk") or name.contains("Jog") or name.contains("Sprint") or name.begins_with("Run")


## Fração do clipe em que a coxa esquerda está mais à frente que a direita (início do passo).
## Medida nas próprias trilhas de rotação das coxas e guardada no clipe.
static func step_phase(animation: Animation) -> float:
	if animation.has_meta("step_phase"):
		return float(animation.get_meta("step_phase"))
	var tracks := {}
	for track in animation.get_track_count():
		if animation.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			tracks[String(animation.track_get_path(track)).get_slice(":", 1)] = track
	var best := 0.0
	if tracks.has("UpperLeg.L") and tracks.has("UpperLeg.R") and tracks.has("LowerLeg.L") and tracks.has("LowerLeg.R"):
		var most := -INF
		for i in 48:
			var time := animation.length * i / 48.0
			var reach := _foot_reach(animation, tracks["UpperLeg.L"], tracks["LowerLeg.L"], time) \
					- _foot_reach(animation, tracks["UpperLeg.R"], tracks["LowerLeg.R"], time)
			if reach > most:
				most = reach
				best = float(i) / 48.0
	animation.set_meta("step_phase", best)
	return best


## Reação ao golpe: tranco físico no tronco e, com `animate`, a animação de impacto pelo lado
## de onde veio (`push` é para onde o golpe empurra, no mundo; `facing`, para onde o corpo olha).
## Golpe pesado derruba para trás. Retorna a ação tocada ("" se só o tranco).
## O tranco em si vai pelo efeito do golpe (kick), que roda em todas as máquinas.
func react(push: Vector3, facing: Vector3, heavy: bool, duration := 0.0) -> String:
	var action := "hit"
	var flat := Vector3(push.x, 0.0, push.z)
	if heavy and has("hit_heavy"):
		action = "hit_heavy"
	elif flat.length() > 0.01 and facing.length() > 0.01:
		var dir := flat.normalized()
		var forward := dir.dot(facing)
		var right := dir.dot(facing.cross(Vector3.UP))
		if absf(right) > absf(forward):
			# Empurrado para a direita = golpe veio da esquerda (ombro esquerdo).
			action = "hit_left" if right > 0.0 else "hit_right"
		elif forward < 0.0:
			# Empurrado para trás = golpe de frente: peito, barriga ou cabeça.
			action = ["hit", "hit_stomach", "hit_head"][randi() % 3]
	if not has(action):
		action = "hit"
	play(action, duration, true, 0.05)
	return action


## Quedas de captura: o ator demora a desabar; no jogo o corpo cede mais depressa.
const DEATH_RATE := 1.25


## Morte: cai para onde o golpe empurrou (`push`, no mundo; `facing` = frente do corpo), voando se
## foi pesado e de frente. Sem direção (ou sem a queda dela), sorteia entre as que o modelo tem.
func play_death(push := Vector3.ZERO, facing := Vector3.ZERO, heavy := false) -> void:
	var flat := Vector3(push.x, 0.0, push.z)
	if flat.length() > 0.01 and facing.length() > 0.01:
		var forward := flat.normalized().dot(facing)
		var right := flat.normalized().dot(facing.cross(Vector3.UP))
		var action := "death_forward" if forward > 0.0 else "death_back"
		if absf(right) > absf(forward):
			action = "death_right" if right > 0.0 else "death_left"
		elif heavy and forward < 0.0 and has("death_fly"):
			action = "death_fly"
		if has(action):
			play(action, length(action) / DEATH_RATE, true, 0.12)
			return
	var options: Array[String] = []
	for action: String in ["death", "death_alt"]:
		if has(action):
			options.append(action)
	if not options.is_empty():
		play(options[randi() % options.size()], 0.0, true, 0.1)


## Só o tranco (clientes: vem pelo efeito do golpe, que já chega em todas as máquinas).
func kick(push: Vector3, heavy: bool) -> void:
	if _hit_react:
		_hit_react.kick(push, 1.0 if heavy else 0.5)


func is_playing(action: String) -> bool:
	return current == action and _anim != null and _anim.is_playing()


## Congela (hit-stop) ou solta.
func set_frozen(frozen: bool) -> void:
	if _anim:
		_anim.speed_scale = 0.0 if frozen else 1.0


func net_state() -> Array:
	return [current, clip, speed, serial]


## Cliente: repete o que o host tocou (recomeça quando o número do golpe muda).
func apply_net_state(s: Array) -> void:
	var net_clip: String = s[1]
	if _anim and _anim.has_animation(net_clip) and (s[3] != serial or net_clip != _anim.current_animation):
		_anim.play(net_clip, DEFAULT_BLEND, s[2])
		if s[3] != serial:
			_anim.seek(0.0, true)
	elif _anim and _anim.has_animation(net_clip) and absf(float(s[2]) - speed) > 0.04:
		# Mesmo clipe, velocidade nova (locomoção): continua de onde está.
		_anim.play(net_clip, DEFAULT_BLEND, s[2])
	current = s[0]
	clip = net_clip
	speed = s[2]
	serial = s[3]


## Ação das pernas pela velocidade e pela direção do movimento em relação a para onde o corpo
## olha (8 direções): parado; andando ("walk_*") ou trotando ("move_*"); para a frente com o
## sprint ligado, "sprint". Serve para quem anda olhando para outro lugar (herói mirando,
## atirador recuando de frente para o alvo).
const _DIRECTIONS := ["", "_fr", "_right", "_br", "_back", "_bl", "_left", "_fl"]


static func locomotion_action(velocity: Vector3, facing: Vector3, min_speed := 0.5, sprinting := false) -> String:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var ground_speed := horizontal.length()
	if ground_speed < min_speed:
		return "idle"
	var dir := horizontal.normalized()
	var flat_facing := Vector3(facing.x, 0.0, facing.z).normalized() if Vector3(facing.x, 0.0, facing.z).length() > 0.01 else dir
	var forward := dir.dot(flat_facing)
	var right := dir.dot(flat_facing.cross(Vector3.UP))
	var sector := posmod(roundi(atan2(right, forward) / (PI / 4.0)), 8)
	if sector == 0 and sprinting:
		return "sprint"
	var base := "walk" if ground_speed < WALK_MAX_SPEED else "move"
	return base + _DIRECTIONS[sector]


func _clip_for(action: String) -> String:
	if _anim == null:
		return ""
	for candidate: String in _actions.get(action, []):
		# A mesma animação vinda da Mixamo (se importada) passa na frente da UAL.
		if candidate.begins_with("ual/") and _anim.has_animation("mixamo/" + candidate.substr(4)):
			return "mixamo/" + candidate.substr(4)
		if _anim.has_animation(candidate):
			return candidate
	return ""
