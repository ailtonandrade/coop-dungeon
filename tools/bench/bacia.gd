extends "res://tools/bench/bench.gd"
## Confere, para cada ação do herói, a altura da bacia no clipe contra a do corpo parado: um
## clipe com a bacia fora de lugar estica as pernas.


func step() -> void:
	if frame != 5:
		return
	var player := hero._animator._anim
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone("Body")).origin
	print("REPOUSO bacia %s escala %s" % [rest, skeleton.global_basis.get_scale()])
	for action in ["idle", "walk", "move", "sprint", "jump", "jump_run", "hop_down", "climb_up_low", "climb_up_high"]:
		if not hero._animator.has(action):
			continue
		var animation := player.get_animation(hero._animator._clip_for(action))
		for track in animation.get_track_count():
			if animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
				var low := INF
				var high := -INF
				for k in animation.track_get_key_count(track):
					var y: float = (animation.track_get_key_value(track, k) as Vector3).y
					low = minf(low, y)
					high = maxf(high, y)
				print("%s %s y %.2f..%.2f root_path=%d" % [action, animation.track_get_path(track), low, high, (animation.get_meta("root_path", PackedVector3Array()) as PackedVector3Array).size()])
	finish()
