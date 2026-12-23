extends "res://tools/bench/bench.gd"
## Subida: anda até uma peça, pula e escala. Mede quanto pé, joelho e bacia passam para dentro da
## superfície (raio de fora até o osso, na altura dele) e o maior buraco entre a mão e a quina.
## Opções: peca=<prefab|muro1.2> lado=<graus em volta da peça> desvio=<m para o lado> corpo= cam= tag= lista

const LedgeFinder := preload("res://player/climb/ledge_finder.gd")
const PARTS := {"pé": "Foot.", "joelho": "LowerLeg."}

var _deep := {"pé": 0.0, "joelho": 0.0, "bacia": 0.0}
var _deep_frames := 0
var _climb := 0
var _action := ""
var _away := Vector3.ZERO
var _done_at := 0
var _start_y := 0.0
var _piece: Node3D


func _ready() -> void:
	super()
	_piece = place(String(options.get("peca", "vehicle_pickup")), 0.0)
	_away = Vector3.BACK.rotated(Vector3.UP, deg_to_rad(float(options.get("lado", 0))))


func step() -> void:
	if frame == 10:
		hero.teleport_to(PLACE + Vector3(0, 0.5, -6) + _away * float(options.get("dist", 4.2)) + _away.cross(Vector3.UP) * float(options.get("desvio", 0)))
		hero._facing = -_away
	elif frame == 60:
		walk_way = -_away
	elif frame > 60 and _done_at == 0:
		walk()
		key(KEY_SPACE, frame % 20 < 4 and Combat.flat(hero.velocity).length() < 0.6 and frame > 80)
	if hero.state == Player.State.CLIMBING:
		_climb += 1
		_action = hero._animator.current
		if _climb % 2 == 0:
			shoot()
	elif _climb > 0 and _done_at == 0:
		_done_at = frame
		key(KEY_W, false)
		key(KEY_S, false)
		key(KEY_A, false)
		key(KEY_D, false)
	elif _done_at > 0 and frame % 3 == 0:
		shoot()
	if (_done_at > 0 and frame > _done_at + 20) or frame > 420:
		if _climb == 0:
			print("SUBIDA sem movimento, última busca: ", LedgeFinder.last_reason)
		print("SUBIDA %s %s lado=%s %s %d quadros | dentro da superfície: pé %.0f cm, joelho %.0f cm, bacia %.0f cm, em %d quadros | y %.2f, %.2f m além do centro" % [options.get("peca", "vehicle_pickup"), options.get("corpo", "Adventurer"), options.get("lado", "0"), _action, _climb, _deep["pé"] * 100, _deep["joelho"] * 100, _deep["bacia"] * 100, _deep_frames, hero.global_position.y, -_away.dot(hero.global_position - _piece.global_position)])
		finish()


func sample() -> void:
	if hero.state != Player.State.CLIMBING:
		return
	var worst := 0.0
	for part: String in PARTS:
		for side: String in ["L", "R"]:
			var depth := _depth(bone(PARTS[part] + side).origin)
			_deep[part] = maxf(_deep[part], depth)
			worst = maxf(worst, depth)
	var hips := _depth(bone("Body").origin)
	_deep["bacia"] = maxf(_deep["bacia"], hips)
	if maxf(worst, hips) > 0.03:
		_deep_frames += 1
	if options.has("lista"):
		print("f%d t%.2f pé %.2f/%.2f joelho %.2f/%.2f bacia %.2f" % [frame, hero._traversal._runner._time if hero._traversal._runner else 0.0, _depth(bone("Foot.L").origin), _depth(bone("Foot.R").origin), _depth(bone("LowerLeg.L").origin), _depth(bone("LowerLeg.R").origin), hips])


## Quanto (m) `at` está para dentro da peça, vindo do lado de onde o herói sobe.
func _depth(at: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(at + _away * 1.5, at, GameConfig.LAYER_SOLID)
	query.exclude = [hero.get_rid()]
	var hit := hero.get_world_3d().direct_space_state.intersect_ray(query)
	var front := (hit.position as Vector3).distance_to(at) if hit and absf((hit.normal as Vector3).y) < 0.7 else 0.0
	if _action != "vault" or front == 0.0:
		return front
	# Passando por cima de coisa fina: só está dentro dela se a face de trás também está à frente do osso.
	query = PhysicsRayQueryParameters3D.create(at - _away * 0.5, at, GameConfig.LAYER_SOLID)
	query.exclude = [hero.get_rid()]
	hit = hero.get_world_3d().direct_space_state.intersect_ray(query)
	return minf(front, (hit.position as Vector3).distance_to(at)) if hit else 0.0
