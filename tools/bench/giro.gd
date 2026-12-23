extends "res://tools/bench/bench.gd"
## Troca de direção andando, para cada ângulo: quanto o corpo ainda vai para o lado antigo, quanto
## anda sem ser para onde aponta (derrapada), quanto o pé apoiado escorrega e em quanto tempo já
## vai para o lado novo.
## Opções: ritmo=trote|corrida|passo angulos=45,90,135,180 toque=<quadros soltando as teclas no meio>
## lista cam= tag= (fotos do primeiro ângulo)

const RUN := 75
const AFTER := 80
## Pé apoiado: o mais baixo dos dois, a até isto (m) da menor altura dele na corrida.
const PLANTED := 0.06

var _angles: Array[float] = []
var _case := 0
var _t := 0
var _from := Vector3.ZERO
var _start := Vector3.ZERO
var _start_speed := 0.0
var _now := {}
var _feet := {}
var _floor := {"L": 9.0, "R": 9.0}


func _ready() -> void:
	super()
	for text in String(options.get("angulos", "45,90,135,180")).split(","):
		_angles.append(deg_to_rad(float(text)))


func step() -> void:
	if frame < 30:
		return
	if _case >= _angles.size():
		finish()
		return
	if _t == 0:
		hero.teleport_to(PLACE)
		# Direção de saída: na diagonal da câmera, como W+A.
		var camera := get_viewport().get_camera_3d()
		_from = (Combat.flat(-camera.global_basis.z).normalized() - Combat.flat(camera.global_basis.x).normalized()).normalized()
		_now = {"overshoot": 0.0, "slip": 0.0, "skate": 0.0, "ready": -1, "slow": 99.0, "actions": []}
		_feet = {}
		key(KEY_SHIFT, options.get("ritmo", "") == "corrida")
		hero.walk_mode = options.get("ritmo", "") == "passo"
	var gap := int(options.get("toque", 0))
	if _t < RUN:
		walk_way = _from
	elif _t < RUN + gap:
		walk_way = Vector3.ZERO
	else:
		walk_way = _to()
	if _t == RUN:
		_start = hero.global_position
		_start_speed = Combat.flat(hero.velocity).length()
	walk()
	_t += 1
	if _case == 0 and _t > RUN and _t % 2 == 0:
		shoot()
	if _t > RUN + AFTER:
		print("GIRO %s %s %3.0f° | vai para o lado antigo %3.0f cm, derrapa %3.0f cm, pé apoiado escorrega %3.0f cm | no lado novo a 90%% em %.2f s, mínima %.1f m/s | %s" % [
			options.get("ritmo", "trote"), options.get("cam", "behind"), rad_to_deg(_angles[_case]), _now.overshoot * 100.0, _now.slip * 100.0,
			_now.skate * 100.0, _now.ready / 60.0, _now.slow, _now.actions])
		_t = 0
		_case += 1


func _to() -> Vector3:
	return _from.rotated(Vector3.UP, _angles[_case])


func sample() -> void:
	if _t < 20 or _case >= _angles.size():
		return
	var move := Combat.flat(hero.velocity)
	var skated := 0.0
	var feet := {"L": bone("Foot.L").origin, "R": bone("Foot.R").origin}
	var low := "L" if (feet.L as Vector3).y < (feet.R as Vector3).y else "R"
	if _t < RUN:
		for side: String in feet:
			_floor[side] = minf(_floor[side], (feet[side] as Vector3).y)
	elif _feet.has(low) and (feet[low] as Vector3).y < float(_floor[low]) + PLANTED:
		skated = Combat.flat((feet[low] as Vector3) - (_feet[low] as Vector3)).length()
	_feet = feet
	if _t <= RUN:
		return
	_now.skate += skated
	_now.overshoot = maxf(_now.overshoot, (hero.global_position - _start).dot(_from) if absf(_angles[_case]) > 1.5 else 0.0)
	var facing: Vector3 = hero._facing
	_now.slip += (move - facing * move.dot(facing)).length() / 60.0
	_now.slow = minf(_now.slow, move.length())
	if _now.ready < 0 and move.dot(_to()) > _start_speed * 0.9:
		_now.ready = _t - RUN
	var action := String(hero._animator.current)
	if (_now.actions as Array).is_empty() or _now.actions.back() != action:
		_now.actions.append(action)
	if options.has("lista") and _t < RUN + 60:
		print("f%d v=%.1f corpo/novo %.0f° vel/corpo %.0f° pé %.1f cm %s" % [_t - RUN, move.length(), rad_to_deg(facing.angle_to(_to())), rad_to_deg(facing.angle_to(move)) if move.length() > 0.2 else 0.0, skated * 100.0, action])
