extends SceneTree
## O corpo feminino do pacote vem com as coxas presas na raiz do esqueleto: a bacia desce e as
## pernas ficam. Aqui a coxa passa a ser filha da bacia, como no corpo masculino, e os clipes já
## transferidos (biblioteca da UAL, cujos originais ficam fora do projeto) são convertidos para o
## novo pai. Pode rodar de novo sem estragar nada. tools/protagonistas.gd chama fix_skeleton()
## quando gera o corpo do zero.
##
##   godot --headless --path . -s tools/pernas_na_bacia.gd   (depois: tools/importar_mixamo.gd)

const BODY := "res://assets/characters/Woman.scn"
const CLIPS := "res://assets/animations/ual_humanoid_f.res"
const LEGS := ["UpperLeg.L", "UpperLeg.R"]
const PELVIS := "Body"


func _initialize() -> void:
	var model := (load(BODY) as PackedScene).instantiate()
	var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	if not fix_skeleton(skeleton):
		print("As pernas já estão na bacia.")
		model.free()
		quit()
		return
	var library := load(CLIPS) as AnimationLibrary
	for clip in library.get_animation_list():
		_fix_clip(library.get_animation(clip))
	var packed := PackedScene.new()
	packed.pack(model)
	print("Corpo: ", error_string(ResourceSaver.save(packed, BODY, ResourceSaver.FLAG_COMPRESS)))
	print("%d clipes: %s" % [library.get_animation_list().size(), error_string(ResourceSaver.save(library, CLIPS, ResourceSaver.FLAG_COMPRESS))])
	model.free()
	quit()


## Prende as coxas na bacia sem mexer na pose de repouso. Falso se já estavam.
static func fix_skeleton(skeleton: Skeleton3D) -> bool:
	var pelvis := skeleton.find_bone(PELVIS)
	var changed := false
	for leg: String in LEGS:
		var bone := skeleton.find_bone(leg)
		if skeleton.get_bone_parent(bone) == pelvis:
			continue
		var rest := skeleton.get_bone_global_rest(pelvis).affine_inverse() * skeleton.get_bone_global_rest(bone)
		skeleton.set_bone_parent(bone, pelvis)
		skeleton.set_bone_rest(bone, rest)
		skeleton.reset_bone_pose(bone)
		changed = true
	return changed


## Giro da coxa: era em relação à raiz; passa a ser em relação à bacia (que tem a mesma raiz).
static func _fix_clip(clip: Animation) -> void:
	var pelvis := _rotation_track(clip, PELVIS)
	if pelvis == -1:
		return
	for leg: String in LEGS:
		var track := _rotation_track(clip, leg)
		if track == -1:
			continue
		for key in clip.track_get_key_count(track):
			var turned := clip.rotation_track_interpolate(pelvis, clip.track_get_key_time(track, key)).inverse() * (clip.track_get_key_value(track, key) as Quaternion)
			clip.track_set_key_value(track, key, turned.normalized())


static func _rotation_track(clip: Animation, bone: String) -> int:
	for track in clip.get_track_count():
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D and String(clip.track_get_path(track)).ends_with(":" + bone):
			return track
	return -1
