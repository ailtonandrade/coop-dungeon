extends "res://tools/bench/bench.gd"
## Caminho, palmas e pés de uma captura no corpo do herói, a cada décimo de segundo: para escrever a ficha
## dela (player/traversal/moves). Opções: clipe=<biblioteca/nome>

const MoveClip := preload("res://player/traversal/move_clip.gd")


func _ready() -> void:
	super()
	var player := hero.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var clip_name := String(options.get("clipe", "mixamo/Climb_Short_Fence"))
	if not player.has_animation(clip_name):
		print("CLIPE não achei %s em %s" % [clip_name, Array(player.get_animation_list()).filter(func(n: String) -> bool: return n.to_lower().contains("climb") or n.to_lower().contains("fence"))])
		get_tree().quit()
		return
	var to_hero := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * (hero.global_transform.affine_inverse() * skeleton.global_transform)
	var clip := MoveClip.of(player.get_animation(clip_name), skeleton, to_hero)
	print("CLIPE %s %.2f s" % [clip_name, clip.length])
	var t := 0.0
	while t <= clip.length:
		var line := []
		var path := clip.at(clip.path, t)
		for series: PackedVector3Array in [clip.palm_l, clip.palm_r, clip.foot_l, clip.foot_r, clip.hips]:
			var at := clip.at(series, t) + path
			line.append("(%.2f %.2f %.2f)" % [at.x, at.y, at.z])
		print("CLIPE %.1f corpo (%.2f %.2f) mãos %s %s pés %s %s bacia %s" % ([t, path.y, path.z] + line))
		t += 0.1
	get_tree().quit()
