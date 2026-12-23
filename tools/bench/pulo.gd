extends "res://tools/bench/bench.gd"
## Pulo com arma na mão: quanto a mão da arma gira no corpo, quanto o pulso dobra e quanto as
## mãos abrem, antes, durante e depois do pulo.
## Opções: arma=<id|nada> ritmo=parado|trote|corrida lista cam= tag=

var _phase := "chao"
var _last := {}
var _worst := {}


func step() -> void:
	match frame:
		40:
			key(KEY_W, options.get("ritmo", "trote") != "parado")
			key(KEY_SHIFT, options.get("ritmo", "") == "corrida")
		110:
			_phase = "pulo"
			key(KEY_SPACE, true)
		114:
			key(KEY_SPACE, false)
		210:
			for phase: String in _worst:
				var w: Dictionary = _worst[phase]
				print("PULO %s %s %-6s | mão gira até %4.0f°/s, soma %4.0f° | pulso até %4.0f°/s, dobra varia %3.0f° | mão aberta %.2f m, alta %.2f m" % [options.get("arma", "sword"), options.get("ritmo", "trote"), phase, w.hand, w.hand_sum, w.wrist, w.bend_max - w.bend_min, w.side, w.high])
			finish()
	if frame > 104 and frame < 184 and frame % 2 == 0:
		shoot()


func sample() -> void:
	if frame < 80:
		return
	if _phase == "pulo" and frame > 130 and hero.is_on_floor():
		_phase = "pousou"
	var body := hero.global_transform.affine_inverse()
	var hand := (body * bone("Wrist.R")).basis.get_rotation_quaternion()
	var arm := (body * bone("LowerArm.R")).basis.get_rotation_quaternion()
	var now := {"hand": hand, "wrist": arm.inverse() * hand}
	var w: Dictionary = _worst.get_or_add(_phase, {"hand": 0.0, "hand_sum": 0.0, "wrist": 0.0, "wrist_sum": 0.0, "side": 0.0, "high": 0.0, "bend_min": 999.0, "bend_max": 0.0})
	for side: String in ["L", "R"]:
		var at := (body * bone("Wrist." + side)).origin
		w.side = maxf(w.side, absf(at.x))
		w.high = maxf(w.high, at.y)
	var bend := rad_to_deg((now.wrist as Quaternion).get_angle())
	w.bend_min = minf(w.bend_min, bend)
	w.bend_max = maxf(w.bend_max, bend)
	for part: String in ["hand", "wrist"]:
		if _last.has(part):
			var turned := rad_to_deg((_last[part] as Quaternion).angle_to(now[part]))
			w[part] = maxf(w[part], turned * 60.0)
			w[part + "_sum"] += turned
			now[part + "_step"] = turned
	if options.has("lista"):
		print("f%d %s %s mão %.1f° pulso %.1f° dobra %.0f° y=%.2f" % [frame, _phase, hero._animator.current, now.get("hand_step", 0.0), now.get("wrist_step", 0.0), bend, hero.global_position.y])
	_last = now
