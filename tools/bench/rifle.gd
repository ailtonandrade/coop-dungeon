extends "res://tools/bench/bench.gd"
## Atirar correndo (com ou sem munição) e soltar o gatilho: por quanto tempo a arma fica erguida.
## Opções: arma= balas=<n> segura=<quadros com o gatilho apertado>

var _raised := 0


func step() -> void:
	var hold := int(options.get("segura", 6))
	if frame == 5 and options.has("balas"):
		hero.inventory.ammo = {ItemDB.weapon_ammo(hero.equipped("ranged")): int(options.balas)}
	if frame == 40:
		key(KEY_W, true)
	if frame == 100 or frame == 100 + hold:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT
		click.pressed = frame == 100
		Input.parse_input_event(click)
	if frame >= 100:
		if hero._aim_arm_node.influence > 0.1 or "shoot" in hero._animator.current or "aim" in hero._animator.current:
			_raised = frame - 100
	if frame == 260:
		print("RIFLE balas=%s gatilho %d quadros: arma erguida até %.2f s depois do clique (%.2f s depois de soltar) | mira %s" % [options.get("balas", "0"), hold, _raised / 60.0, maxi(_raised - hold, 0) / 60.0, hero._aim_dir])
		finish()
	if frame > 98 and frame < 220 and frame % 4 == 0:
		shoot()
