extends "res://tools/bench/bench.gd"
## Atirador inimigo contra o herói parado: o que ele tem na mão, a que distância atira, de quanto
## em quanto tempo, velocidade e dano da bala, e onde a bala nasce em relação ao cano.
## Opções: tipo=1 (pistola) | 4 (rifle) | 0 e 2 (corpo a corpo) | 3 (laser) longe=<m> cam= tag=

const TIME := 600

var _enemy: Enemy
var _seen := {}
var _shots_at: Array[int] = []
var _hurt: Array[float] = []
var _hp := 0.0
var _info := ""
var _hits: PackedStringArray = []


func _ready() -> void:
	super()
	_enemy = NetReplicator.of(hero).spawn("enemy", {
		"kind": int(options.get("tipo", 1)), "pos": PLACE + Vector3(1.5, 0, -float(options.get("longe", 8))), "aggro": 40.0, "leash": 60.0, "power": 1})
	subject = _enemy
	shot_half = 90
	_hp = hero.health.hp


func step() -> void:
	if hero.health.hp < _hp:
		_hurt.append(_hp - hero.health.hp)
		hero.health.hp = hero.health.max_hp
	_hp = hero.health.hp
	for node in get_tree().current_scene.find_children("*", "Projectile", true, false):
		var bullet := node as Projectile
		if _seen.has(bullet.get_instance_id()):
			continue
		_seen[bullet.get_instance_id()] = true
		_shots_at.append(frame)
		bullet.body_entered.connect(func(body: Node3D) -> void: _hits.append(String(body.name)))
		if _info.is_empty():
			_info = "%s a %.0f m/s, nasce a %.2f m da mão, alvo a %.1f m" % [bullet._style, bullet.velocity.length(), bullet._from.distance_to(_hand()), _enemy.global_position.distance_to(hero.global_position)]
	if frame > 40 and frame % 8 == 0 and frame < 230:
		shoot()
	if frame > TIME:
		var gaps := PackedFloat32Array()
		for i in range(1, _shots_at.size()):
			gaps.append((_shots_at[i] - _shots_at[i - 1]) / 60.0)
		print("TIROTEIO tipo %s | %s | %d tiros, intervalos %s s, danos %s, bateram em %s" % [options.get("tipo", 1), _info, _shots_at.size(), gaps, _hurt, _hits])
		finish()


func _hand() -> Vector3:
	var bones: Skeleton3D = _enemy.find_child("Skeleton3D", true, false)
	return bones.global_transform * bones.get_bone_global_pose(bones.find_bone("Wrist.R")).origin
