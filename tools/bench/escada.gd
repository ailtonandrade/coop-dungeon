extends "res://tools/bench/bench.gd"
## Escada: sobe e desce andando. Mede tranco do corpo (mudança de velocidade vertical da bacia), quanto o pé
## escorrega pisando, quanto afunda no degrau e quanto a perna estica além do osso.
## Opções: peca= pe=<x,y,z do pé da escada na peça> topo=<m andados até o alto> passo=andar|trote|corrida cam= tag= lista=

var _foot := Vector3.ZERO
var _phase := 0
var _phase_at := 0
var _last := {}
var _stats := {}
var _hips_y := []
var _piece: Node3D
var _still := 0


func _ready() -> void:
	super()
	_piece = place(String(options.get("peca", "cidade/casa_laranja_1")), 0.0)
	var stairs := _piece.get_node(String(options.get("escada", "Escada1"))) as Node3D
	_foot = stairs.global_position
	shot_half = 150


func step() -> void:
	var top := float(options.get("topo", 2.9))
	if frame == 10:
		hero.teleport_to(_foot + Vector3(0, 0.1, 2.2))
		hero._facing = Vector3.FORWARD
	if frame == 40:
		_go(1, Vector3.FORWARD)
	if _phase == 1:
		walk()
		if hero.global_position.z < _foot.z - top:
			_go(2, Vector3.ZERO)
	elif _phase == 2:
		if frame - _phase_at > 40:
			_report("SUBIR")
			_go(3, Vector3.BACK)
	elif _phase == 3:
		walk()
		if hero.global_position.z > _foot.z + 1.2:
			_go(4, Vector3.ZERO)
	elif _phase == 4 and frame - _phase_at > 20:
		_report("DESCER")
		finish()
	if frame > 1500:
		print("ESCADA parou em ", hero.global_position - _foot, " fase ", _phase)
		finish()
	if _phase in [1, 3] and frame % int(options.get("cada", 4)) == 0 and absf(hero.global_position.z - _foot.z + 1.3) < 2.6:
		shoot()


func _go(phase: int, way: Vector3) -> void:
	_phase = phase
	_phase_at = frame
	walk_way = way
	var gait := String(options.get("passo", "trote"))
	if way == Vector3.ZERO:
		for code: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT]:
			key(code, false)
	else:
		hero.walk_mode = gait == "andar"
		key(KEY_SHIFT, gait == "corrida")


func sample() -> void:
	if _phase == 0 or not hero._animator.on_stairs():
		_last.clear()
		_hips_y.clear()
		return
	var feel: Node = hero._animator._feel
	# Bacia em relação à linha da escada: o balanço do corpo, e quanto muda de um quadro para o outro.
	var stairs: Node3D = feel._stairs
	var height := bone("Body").origin.y - stairs.global_position.y + (hero.global_position.z - stairs.global_position.z) * float(stairs.get("rise")) / float(stairs.get("run"))
	_hips_y.append(height)
	if _hips_y.size() > 1:
		_max("tranco cm", absf(height - float(_hips_y[-2])) * 100.0)
	_max("bacia alta", height)
	_stats["bacia baixa"] = minf(float(_stats.get("bacia baixa", 9.0)), height)
	for side: String in ["L", "R"]:
		var at := bone("Foot." + side).origin
		var step_: Dictionary = feel._treads.get(side, {})
		if step_.is_empty():
			continue
		_max("fora do alvo", at.distance_to(step_.at))
		if options.has("lista") and at.distance_to(step_.at) > 0.12:
			print("  f%d %s longe %.2f %s share %.2f pé %s alvo %s goal %s coxa %s corpo %s quadril %.2f vel %.2f" % [frame, side, at.distance_to(step_.at), step_.down, step_.share, at - _foot, (step_.at as Vector3) - _foot, (step_.goal as Vector3) - _foot, bone("UpperLeg." + side).origin - _foot, hero.global_position - _foot, feel._hip_drop, feel._velocity.length()])
		if step_.down and _last.get(side, [false])[0]:
			_max("escorrega", at.distance_to(_last[side][1]))
		if step_.down and not _last.get(side, [true])[0]:
			_stats["passos"] = float(_stats.get("passos", 0.0)) + 1.0
			if options.has("lista"):
				print("f%d %s pisa em z %.2f y %.2f | corpo z %.2f y %.2f bacia %.2f" % [frame, side, at.z - _foot.z, at.y - _foot.y, hero.global_position.z - _foot.z, hero.global_position.y - _foot.y, bone("Body").origin.y - _foot.y])
		_last[side] = [step_.down, at]
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at - Vector3.UP * 0.4, GameConfig.LAYER_SOLID)
		var hit := hero.get_world_3d().direct_space_state.intersect_ray(query)
		if hit:
			_max("afunda", 0.09 - (at.y - (hit.position as Vector3).y))


func _max(id: String, value: float) -> void:
	_stats[id] = maxf(float(_stats.get(id, 0.0)), value)


func _report(title: String) -> void:
	var line := "ESCADA %s %s %s %.1f s |" % [title, options.get("passo", "trote"), hero._animator.clip, 0.0]
	for id: String in _stats:
		line += " %s %.2f" % [id, _stats[id]]
	print(line, " | corpo ", hero.global_position - _foot)
	_stats.clear()
