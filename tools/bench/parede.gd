extends "res://tools/bench/bench.gd"
## Correndo contra um muro: quanto a animação ainda corre com o corpo parado, e a volta ao normal
## quando sai de lado. Opções: ritmo=trote|corrida lado=<graus fora da perpendicular> lista cam= tag=

var _stuck := 0
var _running := 0


func _ready() -> void:
	super()
	place("muro3", 0.0)


func step() -> void:
	if frame < 40:
		return
	if frame == 40:
		walk_way = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(float(options.get("lado", 0))))
		key(KEY_SHIFT, options.get("ritmo", "") == "corrida")
	walk()
	if frame > 90 and frame % 3 == 0:
		shoot()
	if frame > 190:
		print("PAREDE %s %s° | corpo parado %d quadros, pernas correndo em %d deles | andou %.1f m de lado" % [options.get("ritmo", "trote"), options.get("lado", 0), _stuck, _running, absf(hero.global_position.x - PLACE.x)])
		finish()


func sample() -> void:
	if frame < 60:
		return
	var real := Combat.flat(hero.get_real_velocity()).length()
	var wanted := Combat.flat(hero._move).length()
	if real < 0.3:
		_stuck += 1
		if wanted > 1.0:
			_running += 1
	if options.has("lista") and frame % 5 == 0:
		print("f%d real %.1f pedido %.1f %s z=%.2f" % [frame, real, wanted, hero._animator.clip, hero.global_position.z])
