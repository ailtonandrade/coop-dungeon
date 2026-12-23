extends "res://tools/bench/bench.gd"
## Medidas de uma captura no corpo do herói, para escrever a ficha de um movimento de travessia:
## a cada passo, o caminho do corpo e as alturas (e frente) de palmas, pés e bacia no mundo da captura.
## Opções: clipe=<biblioteca/nome> passo=<quadros> corpo=

const MoveClip := preload("res://player/traversal/move_clip.gd")


func step() -> void:
	if frame < 30:
		return
	var animation: Animation = hero._animator._anim.get_animation(String(options.get("clipe", "")))
	var node := hero.global_transform.orthonormalized()
	var forward := -node.basis.z
	var space := Transform3D(Basis(Vector3.UP.cross(forward).normalized(), Vector3.UP, forward), node.origin)
	var clip := MoveClip.of(animation, skeleton, space.affine_inverse() * skeleton.global_transform)
	print("CLIPE %s %.2f s" % [options.get("clipe", ""), clip.length])
	var every := int(options.get("passo", 2))
	for i in range(0, clip.path.size(), every):
		var line := "CLIPE t%.2f" % (i / clip.fps)
		for part: Array in [["corpo", PackedVector3Array()], ["mãoE", clip.palm_l], ["mãoD", clip.palm_r], ["péE", clip.foot_l], ["péD", clip.foot_r], ["bacia", clip.hips]]:
			var series: PackedVector3Array = part[1]
			var at := clip.path[i] + (series[i] if series.size() > 0 else Vector3.ZERO)
			line += " | %s %5.2f %5.2f %5.2f" % [part[0], at.x, at.y, at.z]
		print(line)
	finish()
