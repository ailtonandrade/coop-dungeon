extends "res://tools/bench/bench.gd"
## Trocar de arma atacando: cada clique (direito, direito, esquerdo, esquerdo), o que ficou na mão,
## quantas balas saíram e se golpeou. Opções: arma=<id de longe> segura=<quadros apertado> cam= tag=

const CLICKS := [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_LEFT, MOUSE_BUTTON_LEFT]
const EVERY := 60

var _bullets := 0
var _slashed := false


func _ready() -> void:
	super()
	var gun := {"id": String(options.get("arma", "pistola_9mm")), "uid": 991, "power": 2, "rarity": "common"}
	hero.inventory.equipment["melee"] = {"id": "sword", "uid": 990, "power": 2, "rarity": "common"}
	hero.inventory.equipment["ranged"] = gun
	hero.inventory.ammo = {ItemDB.weapon_ammo(gun): 50}
	hero.inventory.changed.emit()
	hero.draw_weapon("melee")


func step() -> void:
	var t := frame - 40
	if t < 0:
		return
	var index := floori(t / float(EVERY))
	var hold := int(options.get("segura", 6))
	if index < CLICKS.size() and t % EVERY in [0, hold]:
		var click := InputEventMouseButton.new()
		click.button_index = CLICKS[index]
		click.pressed = t % EVERY == 0
		Input.parse_input_event(click)
		if click.pressed:
			_bullets = _ammo()
			_slashed = false
	_slashed = _slashed or hero.state == Player.State.ATTACKING
	if t % EVERY == EVERY - 1 and index < CLICKS.size():
		print("PUXAR clique %d (%s) | na mão: %s, tiros %d, golpeou %s" % [index + 1, "direito" if CLICKS[index] == MOUSE_BUTTON_RIGHT else "esquerdo", hero.drawn_weapon, _bullets - _ammo(), _slashed])
	if t % 6 == 2:
		shoot()
	if index >= CLICKS.size():
		finish()


func _ammo() -> int:
	return int(hero.inventory.ammo.values()[0])
