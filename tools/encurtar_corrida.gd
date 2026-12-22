extends SceneTree
## Encurta a passada do trote da UAL: mistura cada clipe de trote com o andar equivalente
## (rotação dos ossos puxada WALK_WEIGHT para o andar, na mesma fase do passo). O trote
## original abre os pés ~1,3 m; misturado fica ~1,05 m, braço e perna menos esticados.
## Roda uma vez por biblioteca (marca "passada_curta" no clipe e não aplica de novo).
##   godot --headless --path . -s tools/encurtar_corrida.gd
## Depois de refazer o retarget (tools/retarget_ual.gd), rode de novo.

const LIBRARIES := ["res://assets/animations/ual_humanoid.res", "res://assets/animations/ual_humanoid_f.res"]
const WALK_WEIGHT := 0.4
const PAIRS := {
	"Jog_Fwd_Loop": "Walk_Fwd_Loop",
	"Jog_Fwd_L_Loop": "Walk_Fwd_L_Loop",
	"Jog_Fwd_R_Loop": "Walk_Fwd_R_Loop",
	"Jog_Fwd_LeanL_Loop": "Walk_Fwd_Loop",
	"Jog_Fwd_LeanR_Loop": "Walk_Fwd_Loop",
	"Jog_Bwd_Loop": "Walk_Bwd_Loop",
	"Jog_Bwd_L_Loop": "Walk_Bwd_L_Loop",
	"Jog_Bwd_R_Loop": "Walk_Bwd_R_Loop",
}


func _initialize() -> void:
	for path: String in LIBRARIES:
		var library: AnimationLibrary = load(path)
		var changed := 0
		for jog_name: String in PAIRS:
			if not library.has_animation(jog_name) or not library.has_animation(PAIRS[jog_name]):
				continue
			var jog := library.get_animation(jog_name)
			if jog.get_meta("passada_curta", false):
				continue
			_blend(jog, library.get_animation(PAIRS[jog_name]))
			changed += 1
		print("%s: %d clipes encurtados -> %s" % [path.get_file(), changed, ResourceSaver.save(library, path, ResourceSaver.FLAG_COMPRESS)])
	quit()


func _blend(jog: Animation, walk: Animation) -> void:
	for track in jog.get_track_count():
		var type := jog.track_get_type(track)
		if type != Animation.TYPE_ROTATION_3D and type != Animation.TYPE_POSITION_3D:
			continue
		var other := walk.find_track(jog.track_get_path(track), type)
		if other < 0:
			continue
		for key in jog.track_get_key_count(track):
			var time := jog.track_get_key_time(track, key)
			var walk_time := time / jog.length * walk.length
			if type == Animation.TYPE_ROTATION_3D:
				var own: Quaternion = jog.track_get_key_value(track, key)
				jog.track_set_key_value(track, key, own.slerp(walk.rotation_track_interpolate(other, walk_time), WALK_WEIGHT))
			else:
				var own_pos: Vector3 = jog.track_get_key_value(track, key)
				jog.track_set_key_value(track, key, own_pos.lerp(walk.position_track_interpolate(other, walk_time), WALK_WEIGHT))
	# A passada menor anda menos por ciclo: a velocidade de referência cai junto.
	var speed := lerpf(float(jog.get_meta("ground_speed", 0.0)), float(walk.get_meta("ground_speed", 0.0)), WALK_WEIGHT)
	jog.set_meta("ground_speed", speed)
	jog.set_meta("passada_curta", true)
