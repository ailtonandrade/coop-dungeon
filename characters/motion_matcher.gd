extends RefCounted
## Motion matching: em vez de "um clipe por estado" trocando na marra, o banco guarda cada
## quadro dos clipes de locomoção com as suas características (onde estão e para onde vão os pés,
## e a velocidade do corpo). A cada busca acha o quadro que melhor CONTINUA a pose atual e vai
## para a velocidade pedida, e entra nele com uma mistura curta. Troca de direção, de andar
## para correr, arranque e parada saem do mesmo jeito, sem pulo de perna (o "flick").
##
## Genérico: o banco é montado dos clipes que o mapa de animação (AnimSets) já liga às ações de
## locomoção, de qualquer biblioteca (UAL, Mixamo importada...). Carregado por caminho, sem
## class_name.

## Ações que entram no banco. "frente" = o corpo vai para onde olha (dá para usar sem mirar).
const FORWARD_ACTIONS := ["idle", "walk", "move", "sprint"]
const SIDE_ACTIONS := ["walk_back", "walk_left", "walk_right", "walk_fl", "walk_fr", "walk_bl", "walk_br",
	"move_back", "move_left", "move_right", "move_fl", "move_fr", "move_bl", "move_br"]
## Amostragem do banco (s) e intervalo entre buscas (s).
const SAMPLE := 1.0 / 30.0
const SEARCH_EVERY := 0.1
## Pesos: pose (pés) contra trajetória (velocidade). Mais pose = mais contínuo; mais trajetória
## = responde mais rápido ao controle.
const W_POSE := 1.0
const W_VELOCITY := 1.6
## Só troca se o melhor quadro for este tanto melhor que continuar onde está.
const SWITCH_GAIN := 0.12
## Mistura ao entrar no quadro escolhido (s).
const BLEND := 0.2
## Faixa de velocidade de reprodução para casar a velocidade do clipe com a real.
const MIN_RATE := 0.75
const MAX_RATE := 1.35
## Andar acelera só até aqui; o resto da velocidade vem de passada mais longa (stride).
const WALK_MAX_RATE := 1.5
## Passada esticada máxima.
const MAX_STRIDE := 1.35

const FEET := ["Foot.L", "Foot.R"]

## Cache por (biblioteca de clipes + esqueleto): o banco é o mesmo para todos do mesmo corpo.
static var _banks := {}

var _anim: AnimationPlayer
var _bank: Dictionary
var _clip := ""
var _timer := 0.0
var rate := 1.0
## Passada esticada pedida ao LocomotionFeel (velocidade que a cadência não cobre).
var stride := 1.0


## Monta (ou pega do cache) o banco. `clips` = {nome do clipe: true se é de frente}.
func _init(anim: AnimationPlayer, skeleton: Skeleton3D, clips: Dictionary) -> void:
	_anim = anim
	if clips.is_empty():
		return
	# Mesmo corpo e mesmos clipes (mesmas animações carregadas) = mesmo banco.
	var key := "%d|%s|%d" % [skeleton.get_bone_count(), ",".join(PackedStringArray(clips.keys())), anim.get_animation(clips.keys()[0]).get_instance_id()]
	if not _banks.has(key):
		_banks[key] = _build(anim, skeleton, clips)
	_bank = _banks[key]


func ready() -> bool:
	return not _bank.is_empty() and not (_bank.frames as Array).is_empty()


## Um passo: `velocity` = velocidade atual (m/s, no espaço do corpo: z = frente),
## `desired` = para onde o controle quer ir (idem), `forward_only` = sem mirar (só clipes de frente).
## Retorna true se trocou de quadro (o animador já foi mandado).
func update(delta: float, velocity: Vector2, desired: Vector2, forward_only: bool) -> bool:
	if not ready():
		return false
	# Velocidade de reprodução casada com a real, para o pé não deslizar.
	var playing := _anim.current_animation
	if playing == _clip and _bank.speeds.has(_clip):
		var natural: float = _bank.speeds[_clip]
		rate = clampf(velocity.length() / natural, MIN_RATE, _max_rate(natural)) if natural > 0.1 else 1.0
		_anim.speed_scale = rate
		stride = clampf(velocity.length() / (natural * rate), 1.0, MAX_STRIDE) if natural > 0.1 else 1.0
	_timer -= delta
	if _timer > 0.0 and playing == _clip:
		return false
	_timer = SEARCH_EVERY
	var aim := velocity.lerp(desired, 0.6)
	var now := _current_frame()
	var best := -1
	var best_cost := INF
	var frames: Array = _bank.frames
	for i in frames.size():
		var f: Dictionary = frames[i]
		if forward_only and not f.forward:
			continue
		var cost := _cost(f, now, aim)
		if cost < best_cost:
			best_cost = cost
			best = i
	if best < 0:
		return false
	var chosen: Dictionary = frames[best]
	if now >= 0:
		var stay := _cost(frames[now], now, aim)
		var same_spot: bool = frames[now].clip == chosen.clip and absf(frames[now].time - chosen.time) < 0.25
		if same_spot or best_cost > stay - SWITCH_GAIN:
			return false
	_clip = chosen.clip
	var natural: float = _bank.speeds.get(_clip, 0.0)
	rate = clampf(velocity.length() / natural, MIN_RATE, _max_rate(natural)) if natural > 0.1 else 1.0
	stride = clampf(velocity.length() / (natural * rate), 1.0, MAX_STRIDE) if natural > 0.1 else 1.0
	_anim.play(_clip, BLEND, 1.0)
	_anim.speed_scale = rate
	_anim.seek(chosen.time, false)
	return true


## Para de controlar (outra ação assumiu): devolve a velocidade normal.
func release() -> void:
	_clip = ""
	_timer = 0.0
	stride = 1.0
	if _anim:
		_anim.speed_scale = 1.0


## Clipe de andar (passeio, ~1 m/s) pode acelerar mais: o andar do herói é 2 m/s.
static func _max_rate(natural: float) -> float:
	return WALK_MAX_RATE if natural < 1.5 else MAX_RATE


func current_clip() -> String:
	return _clip


func _current_frame() -> int:
	if _clip == "" or _anim.current_animation != _clip:
		return -1
	var starts: Dictionary = _bank.starts
	if not starts.has(_clip):
		return -1
	var range_: Vector2i = starts[_clip]
	var index := range_.x + int(round(_anim.current_animation_position / SAMPLE))
	return clampi(index, range_.x, range_.y)


func _cost(f: Dictionary, now: int, aim: Vector2) -> float:
	var cost := 0.0
	if now >= 0:
		var a: PackedFloat32Array = f.pose
		var b: PackedFloat32Array = (_bank.frames[now] as Dictionary).pose
		var scale: PackedFloat32Array = _bank.scale
		var pose := 0.0
		for k in a.size():
			var d := (a[k] - b[k]) / scale[k]
			pose += d * d
		cost += W_POSE * sqrt(pose / a.size())
	# Velocidade: o clipe pode tocar entre MIN_RATE e MAX_RATE, então conta a mais próxima.
	var v: Vector2 = f.velocity
	var reach := aim
	if v.length() > 0.1:
		var stretch := MAX_STRIDE if v.length() < 1.5 else 1.0
		var fit := clampf(aim.dot(v) / v.length_squared(), MIN_RATE, _max_rate(v.length()) * stretch)
		reach = aim - v * fit
	elif aim.length() > 0.0:
		reach = aim
	cost += W_VELOCITY * reach.length()
	return cost


## Banco: para cada quadro, posição e velocidade dos pés (relativas à bacia, no chão) e a
## velocidade do corpo que o clipe representa (ground_speed/ground_dir, clipes no lugar).
static func _build(anim: AnimationPlayer, skeleton: Skeleton3D, clips: Dictionary) -> Dictionary:
	var feet: Array[int] = []
	for foot: String in FEET:
		feet.append(skeleton.find_bone(foot))
	if feet.has(-1):
		return {}
	var pelvis := skeleton.get_bone_parent(skeleton.find_bone("UpperLeg.L"))
	var frames := []
	var starts := {}
	var speeds := {}
	var top_speed := 0.0
	for clip_name: String in clips:
		var animation := anim.get_animation(clip_name)
		if animation == null:
			continue
		var speed := float(animation.get_meta("ground_speed", 0.0))
		var dir: Vector2 = animation.get_meta("ground_dir", Vector2(0, 1))
		var velocity := Vector2(dir.x, dir.y) * speed if not clip_name.to_lower().contains("idle") else Vector2.ZERO
		speeds[clip_name] = velocity.length()
		top_speed = maxf(top_speed, velocity.length())
		var tracks := _tracks(animation)
		var first := frames.size()
		var count := maxi(int(animation.length / SAMPLE), 1)
		for n in count + 1:
			var time := minf(n * SAMPLE, animation.length)
			var now := _feet_at(skeleton, tracks, animation, time, feet, pelvis)
			var ahead := _feet_at(skeleton, tracks, animation, fposmod(time + SAMPLE, animation.length) if animation.loop_mode != Animation.LOOP_NONE else minf(time + SAMPLE, animation.length), feet, pelvis)
			var pose := PackedFloat32Array()
			for k in now.size():
				pose.append_array([now[k].x, now[k].y, now[k].z])
			for k in now.size():
				var v: Vector3 = (ahead[k] - now[k]) / SAMPLE
				pose.append_array([v.x, v.y, v.z])
			frames.append({"clip": clip_name, "time": time, "pose": pose, "velocity": velocity, "forward": clips[clip_name]})
		starts[clip_name] = Vector2i(first, frames.size() - 1)
	if frames.is_empty():
		return {}
	# Escala de cada característica (desvio padrão), para nenhuma dominar a conta.
	var dims: int = (frames[0].pose as PackedFloat32Array).size()
	var scale := PackedFloat32Array()
	scale.resize(dims)
	for k in dims:
		var mean := 0.0
		for f: Dictionary in frames:
			mean += f.pose[k]
		mean /= frames.size()
		var variance := 0.0
		for f: Dictionary in frames:
			variance += pow(f.pose[k] - mean, 2.0)
		scale[k] = maxf(sqrt(variance / frames.size()), 0.02)
	return {"frames": frames, "starts": starts, "speeds": speeds, "scale": scale, "speed_scale": top_speed}


static func _tracks(animation: Animation) -> Dictionary:
	var tracks := {}
	for t in animation.get_track_count():
		var bone := String(animation.track_get_path(t)).get_slice(":", 1)
		if bone.is_empty():
			continue
		if not tracks.has(bone):
			tracks[bone] = [-1, -1]
		match animation.track_get_type(t):
			Animation.TYPE_POSITION_3D:
				tracks[bone][0] = t
			Animation.TYPE_ROTATION_3D:
				tracks[bone][1] = t
	return tracks


## Posição dos pés no corpo (cinemática direta dos trilhos), relativa à bacia no plano do chão.
static func _feet_at(skeleton: Skeleton3D, tracks: Dictionary, animation: Animation, time: float, feet: Array[int], pelvis: int) -> Array:
	var cache := {}
	var result := []
	var base := _global(skeleton, tracks, animation, time, pelvis, cache).origin if pelvis >= 0 else Vector3.ZERO
	for foot in feet:
		var at := _global(skeleton, tracks, animation, time, foot, cache).origin
		result.append(Vector3(at.x - base.x, at.y, at.z - base.z))
	return result


static func _global(skeleton: Skeleton3D, tracks: Dictionary, animation: Animation, time: float, bone: int, cache: Dictionary) -> Transform3D:
	if cache.has(bone):
		return cache[bone]
	var rest := skeleton.get_bone_rest(bone)
	var local := rest
	var channels: Array = tracks.get(skeleton.get_bone_name(bone), [-1, -1])
	if channels[1] >= 0:
		local.basis = Basis(animation.rotation_track_interpolate(channels[1], time)).scaled(rest.basis.get_scale())
	if channels[0] >= 0:
		local.origin = animation.position_track_interpolate(channels[0], time)
	var parent := skeleton.get_bone_parent(bone)
	var result := local if parent < 0 else _global(skeleton, tracks, animation, time, parent, cache) * local
	cache[bone] = result
	return result
