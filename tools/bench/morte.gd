extends "res://tools/bench/bench.gd"
## Morte de inimigo: o herói fica parado e o inimigo, a 3 m, leva um golpe fatal empurrando para um
## lado do corpo dele. Mede a queda: ação escolhida, para onde o quadril foi, altura final do
## quadril e do ponto mais baixo, quanto o corpo desliza já no chão e quanto tempo fica.
## Opções: tipo=<Enemy.Kind> lado=tras|frente|esquerda|direita forte=1 cam= tag=

const HIT_AT := 40
const WAIT := 700
const FEET := ["Foot.L", "Foot.R", "Head", "Wrist.L", "Wrist.R", "Hips"]

var _enemy: Enemy
var _bones: Skeleton3D
var _hips_start := Vector3.ZERO
var _hips_settled := Vector3.ZERO
var _facing := Vector3.ZERO
var _action := ""
var _settled := {}
## Segundos do golpe até o quadril passar de 45 cm do chão.
var _fell := -1.0


func _ready() -> void:
	super()
	_enemy = NetReplicator.of(hero).spawn("enemy", {
		"kind": int(options.get("tipo", 0)), "pos": PLACE + Vector3(1.8, 0, float(options.get("z", -2.5))), "aggro": 0.1, "leash": 0.1, "power": 1})
	_enemy._facing = Combat.flat(hero.global_position - _enemy.global_position).normalized()
	subject = _enemy
	shot_half = int(options.get("recorte", 130))
	_bones = _enemy.find_child("Skeleton3D", true, false)


func step() -> void:
	if frame == HIT_AT:
		_facing = _enemy._facing
		_hips_start = _bone("Hips")
		var right := _facing.cross(Vector3.UP)
		var way: Vector3 = {"tras": -_facing, "frente": _facing, "esquerda": -right, "direita": right}[options.get("lado", "tras")]
		_enemy.take_hit(9999.0, way * (8.0 if options.has("forte") else 3.0))
		_action = _enemy._animator.current
	if frame > HIT_AT and is_instance_valid(_enemy):
		if _fell < 0.0 and _bone("Hips").y - _enemy.global_position.y < 0.45:
			_fell = (frame - HIT_AT) / 60.0
		if frame == HIT_AT + 240:
			_hips_settled = _bone("Hips")
			var moved := _hips_settled - _hips_start
			_settled = {"frente": moved.dot(_facing), "lado": moved.dot(_facing.cross(Vector3.UP)), "quadril": _hips_settled.y - _enemy.global_position.y, "baixo": _lowest()}
		if (frame - HIT_AT) % 15 == 0 and frame - HIT_AT <= 240:
			shoot()
	if frame > HIT_AT and (not is_instance_valid(_enemy) or frame > HIT_AT + WAIT):
		print("MORTE tipo %s %s%s | %s, cai em %.2f s, quadril %.2f m para a frente e %.2f para a direita, altura %.2f, ponto mais baixo %.2f, some em %.1f s" % [
				options.get("tipo", 0), options.get("lado", "tras"), " forte" if options.has("forte") else "", _action, _fell,
				_settled.get("frente", NAN), _settled.get("lado", NAN), _settled.get("quadril", NAN), _settled.get("baixo", NAN), (frame - HIT_AT) / 60.0])
		finish()


func _bone(bone_name: String) -> Vector3:
	return _bones.global_transform * _bones.get_bone_global_pose(_bones.find_bone(bone_name)).origin


func _lowest() -> float:
	var low := INF
	for bone_name: String in FEET:
		if _bones.find_bone(bone_name) != -1:
			low = minf(low, _bone(bone_name).y - _enemy.global_position.y)
	return low
