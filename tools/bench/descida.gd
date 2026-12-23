extends "res://tools/bench/bench.gd"
## Descida: começa em cima de uma peça e anda para fora dela (ou para dentro: de frente para o
## teto, do capô). Mede quanto o corpo sobe antes de cair, a maior invasão de colisão, onde pousa
## e quanto o pé de apoio escorrega.
## Opções: peca=<prefab> x= z= y= (partida, no espaço da peça) para=<graus> vizinho=<x da 2ª peça> cam= tag=

var _start_y := 0.0
var _rise := -9.0
var _hips_rise := -9.0
var _hips_start := 0.0
var _buried := 0
var _moves := {}
var _went := false
var _still := 0
var _trail: Array[String] = []


func _ready() -> void:
	super()
	var piece := place(String(options.get("peca", "vehicle_pickup")), 0.0)
	if options.has("vizinho"):
		place("vehicle_pickup", float(options.vizinho))
	piece.name = "BenchPiece"
	hero.set_physics_process(false)


func step() -> void:
	if frame == 10:
		hero.set_physics_process(true)
		hero.teleport_to(PLACE + Vector3(float(options.get("x", 0)), float(options.get("y", 3.6)), -6 + float(options.get("z", 0))))
	elif frame == 150:
		_start_y = hero.global_position.y
		var way := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(float(options.get("para", 0))))
		hero._facing = way
		walk_way = way
	elif frame > 150:
		walk()
		_watch()
	if frame > 146 and frame % 3 == 0:
		shoot()


func _watch() -> void:
	var hips := bone("Body").origin.y
	if hero.state == Player.State.CLIMBING:
		_went = true
		_moves[hero._animator.current] = true
	if _hips_start == 0.0:
		_hips_start = hips
	_rise = maxf(_rise, hero.global_position.y - _start_y)
	_hips_rise = maxf(_hips_rise, hips - _hips_start)
	if _inside():
		_buried += 1
	_trail.append("f%d y%.2f bacia%.2f %s%s" % [frame, hero.global_position.y, hips, hero._animator.current, " DENTRO" if _inside() else ""])
	_still = _still + 1 if hero.state == Player.State.NORMAL and hero.is_on_floor() and hero.global_position.y < _start_y - 0.4 else 0
	if _still > 25 or frame > 410:
		if options.has("lista"):
			print("\n".join(_trail))
		print("DESCIDA %s x=%s z=%s para=%s | saiu de %.2f, parou em %.2f | corpo subiu %.0f cm, bacia subiu %.0f cm | quadros dentro de colisão %d, terminou dentro: %s | %s" % [options.get("peca", "vehicle_pickup"), options.get("x", "0"), options.get("z", "0"), options.get("para", "0"), _start_y, hero.global_position.y, _rise * 100, _hips_rise * 100, _buried, _inside(), _moves.keys()])
		finish()


## O tronco (da bacia à cabeça, na pose que aparece na tela) está dentro de alguma peça sólida?
func _inside() -> bool:
	var hips := bone("Body").origin
	var head := bone("Head").origin
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = SphereShape3D.new()
	(query.shape as SphereShape3D).radius = 0.13
	query.collision_mask = GameConfig.LAYER_SOLID
	query.exclude = [hero.get_rid()]
	for share: float in [0.0, 0.33, 0.66, 1.0]:
		query.transform.origin = hips.lerp(head, share)
		if not hero.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			return true
	return false
