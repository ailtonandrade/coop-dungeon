class_name CharacterPreview
extends SubViewportContainer
## Prévia 3D de um personagem (escolha e criação de personagem); gira só pelas setas.

var _viewport: SubViewport
var _holder: Node3D
var _model: Node3D
var _shown := ""


func _init() -> void:
	stretch = true
	custom_minimum_size = Vector2(220, 260)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	add_child(_viewport)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 30, 0)
	_viewport.add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -150, 0)
	fill.light_energy = 0.4
	_viewport.add_child(fill)
	var camera := Camera3D.new()
	camera.fov = 24.0
	camera.position = Vector3(0, 1.0, 5.0)
	_viewport.add_child(camera)
	camera.look_at_from_position(camera.position, Vector3(0, 0.95, 0))
	_holder = Node3D.new()
	_viewport.add_child(_holder)


## Mostra o personagem (troca o modelo só se mudou).
func show_character(data: Dictionary) -> void:
	var key := "%s|%s|%s" % [data.get("model", ""), data.get("chip_color", 0), data.get("look", {})]
	if key == _shown:
		return
	_shown = key
	if _model:
		_model.queue_free()
	if data.is_empty():
		_model = null
		return
	_model = Characters.build_model(data)
	_holder.add_child(_model)
	# Parado como no jogo (a mesma animação; o corpo feminino tem a dela).
	var anim: AnimationPlayer = _model.find_child("AnimationPlayer", true, false)
	if anim:
		var libraries: Dictionary = _model.get_meta("anim_libraries", AnimSets.get_set("humanoid").libraries)
		for library_name: String in libraries:
			if not anim.has_animation_library(library_name) and ResourceLoader.exists(libraries[library_name]):
				anim.add_animation_library(library_name, load(libraries[library_name]))
		if anim.has_animation("mixamo/Idle_Loop"):
			anim.get_animation("mixamo/Idle_Loop").loop_mode = Animation.LOOP_LINEAR
			anim.play("mixamo/Idle_Loop")
		elif anim.has_animation("ual/Idle_Loop"):
			anim.get_animation("ual/Idle_Loop").loop_mode = Animation.LOOP_LINEAR
			anim.play("ual/Idle_Loop")
		elif anim.has_animation("Idle"):
			anim.play("Idle")
	# Como fica no jogo: o equipamento dele (arma na mão, a outra no coldre), sem as armas
	# que já vêm no modelo.
	var inventory: Variant = data.get("inventory")
	ItemVisuals.dress(_model, Inventory.from_dict(inventory).visual() if inventory is Dictionary and not inventory.is_empty() else [])


## Gira o boneco (◀ ▶ da tela); parado o resto do tempo.
func turn(step: float) -> void:
	_holder.rotation.y += step
