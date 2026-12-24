extends Control
## Menu principal: criar mundo ou jogar um mundo salvo, sempre em co-op de sofá (todos nesta
## máquina). Navega com mouse, teclado ou controle.

## Páginas com abas (LB/RB, Q/E).
const TabPages := preload("res://ui/tab_pages.gd")

var _screens := {}
var _status: Label
var _name_edit: LineEdit
var _seed_edit: LineEdit
var _worlds_box: VBoxContainer
var _pending_delete := ""
# Tela Personagens
var _char_list: VBoxContainer
var _char_name: LineEdit
var _char_model: OptionButton
var _char_look: VBoxContainer
var _char_save: Button
var _char_preview: CharacterPreview
var _char_info: Label
var _char_delete: Button
var _editing := {}
# Personagem ativo em destaque (lado direito do menu principal)
var _active_card: PanelContainer
var _active_preview: CharacterPreview
var _active_name: Label
var _active_info: Label
var _continue_button: Button


func _ready() -> void:
	# Trocou a qualidade dentro do mundo para outro modo de desenho: reabre agora, no menu.
	if Settings.renderer_pending and not OS.has_feature("editor"):
		Graphics.restart(get_tree())
		return
	InputService.reset()
	Sound.play_ambience("")
	Sound.play_music("menu")
	add_child(MenuBackdrop.new())
	_build_overlay()
	_build_active_card()

	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.offset_left = 90
	column.offset_right = 90 + 620
	column.add_theme_constant_override("separation", 14)
	add_child(column)

	column.add_child(_build_logo())
	_status = UiSkin.label(NetService.last_message, 19, UiSkin.AMBER, "SemiBold", 4)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	column.add_child(_status)
	NetService.status_changed.connect(func(text: String) -> void: _status.text = text)

	_screens.main = _build_main()
	_screens.create = _build_create()
	_screens.worlds = _build_worlds()
	_screens.settings = _build_settings()
	_screens.characters = _build_characters()
	for screen: Control in _screens.values():
		column.add_child(screen)
	_show("main")
	InputService.menu_focus_wanted.connect(_focus_current)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not _screens.main.visible:
		_show("main")
		get_viewport().set_input_as_handled()


func _focus_current() -> void:
	for key: String in _screens:
		if _screens[key].visible:
			_show_focus(key)


func _show(screen_name: String) -> void:
	for key: String in _screens:
		_screens[key].visible = key == screen_name
	# O personagem ativo fica em destaque só na tela principal (as outras usam o espaço).
	if _active_card:
		_active_card.visible = screen_name == "main"
		_refresh_active_card()
	match screen_name:
		"worlds":
			_refresh_worlds()
		"characters":
			_refresh_characters()
	_show_focus(screen_name)


## Marca o primeiro item da tela. Na principal, com mundo para continuar, o "Continuar" (A entra direto).
func _show_focus(screen_name: String) -> void:
	if screen_name == "main" and _continue_button and _continue_button.visible:
		_continue_button.grab_focus.call_deferred()
	else:
		_focus_first(_screens[screen_name])


## Personagem ativo: é com ele que você entra no mundo (troca na tela Personagens).
func _build_active_card() -> void:
	_active_card = PanelContainer.new()
	_active_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_active_card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_active_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_active_card.offset_right = -110
	_active_card.offset_left = -110 - 360
	add_child(_active_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_active_card.add_child(box)
	var header := UiSkin.label("JOGANDO COMO", 14, UiSkin.NEON, "Bold", 3)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(header)
	_active_preview = CharacterPreview.new()
	_active_preview.custom_minimum_size = Vector2(320, 360)
	box.add_child(_active_preview)
	_active_name = UiSkin.title("", 30, UiSkin.AMBER)
	_active_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_active_name)
	_active_info = UiSkin.label("", 15, UiSkin.TEXT, "SemiBold", 3)
	_active_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_active_info)
	# Continuar: volta para o último mundo deste personagem, onde ele parou.
	_continue_button = _button(box, "", func() -> void:
		var last := SaveService.last_world_of(Settings.active_character)
		if not last.is_empty():
			_play(last))
	_continue_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_continue_button.add_theme_color_override("font_color", UiSkin.NEON)
	var change := _button(box, "Trocar personagem", func() -> void: _show("characters"))
	change.alignment = HORIZONTAL_ALIGNMENT_CENTER


## Mostra o ativo (sem nenhum ainda, cria um para começar).
func _refresh_active_card() -> void:
	var active := SaveService.load_character(Settings.active_character)
	if active.is_empty():
		var characters := SaveService.list_characters()
		if characters.is_empty():
			active = Characters.create()
			SaveService.save_character(active)
		else:
			active = characters[0]
		Settings.set_active_character(active.id)
	_active_preview.show_character(active)
	_active_name.text = active.name.to_upper()
	_active_info.text = Txt.t("Nível %d · %s") % [Characters.level_of(active), Txt.t(Characters.MODELS.get(active.model, Characters.MODELS.values()[0]))]
	var last := SaveService.last_world_of(active.id)
	_continue_button.visible = not last.is_empty()
	_continue_button.text = Txt.t("Continuar · %s") % str(last.get("name", "")) if not last.is_empty() else ""


## Visual

## Escurece a esquerda (onde fica o menu) e as bordas, com faíscas de solda subindo.
func _build_overlay() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.02, 0.02, 0.03, 0.92))
	gradient.set_color(1, Color(0.02, 0.02, 0.03, 0.0))
	gradient.add_point(0.45, Color(0.02, 0.02, 0.03, 0.75))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_to = Vector2(1, 0)
	var side := TextureRect.new()
	side.texture = texture
	side.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	side.offset_right = 1100
	side.stretch_mode = TextureRect.STRETCH_SCALE
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(side)

	var vignette := ColorRect.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = preload("res://ui/skin/menu_overlay.gdshader")
	vignette.material = material
	add_child(vignette)

	var sparks := CPUParticles2D.new()
	sparks.amount = 70
	sparks.lifetime = 6.0
	sparks.preprocess = 6.0
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(1200, 10)
	sparks.direction = Vector2(0.15, -1)
	sparks.spread = 20.0
	sparks.gravity = Vector2(0, -8)
	sparks.initial_velocity_min = 25.0
	sparks.initial_velocity_max = 70.0
	sparks.scale_amount_min = 1.5
	sparks.scale_amount_max = 3.5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.75, 0.3, 0.0))
	ramp.add_point(0.15, Color(1.0, 0.6, 0.2, 0.9))
	ramp.set_color(1, Color(1.0, 0.25, 0.4, 0.0))
	sparks.color_ramp = ramp
	add_child(sparks)
	var place := func() -> void:
		var view := get_viewport_rect().size
		sparks.position = Vector2(view.x / 2.0, view.y + 10)
		sparks.emission_rect_extents = Vector2(view.x / 2.0, 10)
	place.call()
	get_viewport().size_changed.connect(place)

	var version := UiSkin.label(Txt.t("v%s · protótipo") % NetService.GAME_VERSION, 14, UiSkin.DIM, "Regular", 3)
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	version.grow_vertical = Control.GROW_DIRECTION_BEGIN
	version.offset_left = 24
	version.offset_bottom = -16
	add_child(version)
	# Versão nova no GitHub: cartão de aviso (e selo no canto depois de "Depois").
	add_child(UpdatePanel.new())

	var hints := UiSkin.prompt("A  confirmar      B  voltar      LB / RB  abas", "Enter  confirmar      Esc  voltar      Q / E  abas", 15, UiSkin.TEXT, "SemiBold", 3)
	hints.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hints.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hints.offset_right = -24
	hints.offset_bottom = -16
	add_child(hints)


## Logo: título em estêncil com o "glitch" do chip (cópias ciano e magenta tremendo).
func _build_logo() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(620, 104)
	box.add_child(stack)
	var layers: Array[Label] = []
	for color: Color in [UiSkin.NEON, UiSkin.NEON_PINK, UiSkin.AMBER]:
		var layer := UiSkin.title(GameConfig.GAME_TITLE.to_upper(), 88, color)
		layer.add_theme_constant_override("outline_size", 0 if color != UiSkin.AMBER else 12)
		layer.add_theme_constant_override("shadow_offset_y", 0)
		if color != UiSkin.AMBER:
			layer.modulate.a = 0.75
		stack.add_child(layer)
		layers.append(layer)
	var glitch := func() -> void:
		var strong := randf() < 0.18
		var amount := 6.0 if strong else 1.5
		layers[0].position = Vector2(-amount, randf_range(-1, 1))
		layers[1].position = Vector2(amount, randf_range(-1, 1))
		layers[2].position = Vector2(randf_range(-2, 2), 0) if strong else Vector2.ZERO
	var timer := Timer.new()
	timer.wait_time = 0.09
	timer.autostart = true
	timer.timeout.connect(glitch)
	stack.add_child(timer)

	var line := ColorRect.new()
	line.color = UiSkin.BRASS
	line.custom_minimum_size = Vector2(0, 2)
	box.add_child(line)
	box.add_child(Control.new())
	return box


## Telas

func _build_main() -> Control:
	var box := _vbox()
	_button(box, "Novo mundo", func() -> void: _show("create"))
	_button(box, "Meus mundos", func() -> void: _show("worlds"))
	_button(box, "Personagens", func() -> void: _show("characters"))
	_button(box, "Configurações", func() -> void: _show("settings"))
	if not OS.has_feature("web"):
		_button(box, "Sair", func() -> void: get_tree().quit())
	return box


## Personagens desta máquina (até 5): criar, mudar nome e visual, apagar.
func _build_characters() -> Control:
	var box := _vbox()
	box.add_child(_label("Personagens", 34))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var left := _vbox()
	left.custom_minimum_size = Vector2(300, 0)
	row.add_child(left)
	_char_list = _vbox()
	left.add_child(_char_list)
	var editor := _vbox()
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(editor)
	_char_name = LineEdit.new()
	_char_name.placeholder_text = "Nome do personagem"
	_char_name.max_length = Characters.NAME_MAX
	_style_input(_char_name)
	_char_name.text_changed.connect(func(text: String) -> void: _edit_character("name", text))
	editor.add_child(_char_name)
	_char_model = OptionButton.new()
	for model: String in Characters.MODELS:
		_char_model.add_item(Txt.t(Characters.MODELS[model]))
	_char_model.custom_minimum_size = Vector2(0, 48)
	_char_model.item_selected.connect(func(index: int) -> void: _edit_character("model", Characters.MODELS.keys()[index]))
	UiSkin.step_with_sides(_char_model)
	editor.add_child(_char_model)
	# Aparência: cabelo, barba, pele e cor do cabelo (◀ ▶ em cada linha).
	_char_look = _vbox()
	editor.add_child(_char_look)
	for field: Array in [["hair", "Cabelo"], ["beard", "Barba"], ["skin", "Pele"], ["hair_color", "Cor do cabelo"]]:
		var line := HBoxContainer.new()
		_char_look.add_child(line)
		var key: String = field[0]
		_button(line, "◀", func() -> void: _step_look(key, -1))
		var value := _label("", 16, UiSkin.TEXT)
		value.custom_minimum_size = Vector2(260, 0)
		value.set_meta("look_field", [key, field[1]])
		line.add_child(value)
		_button(line, "▶", func() -> void: _step_look(key, 1))
	_char_info = _label("", 16, UiSkin.DIM)
	editor.add_child(_char_info)
	var actions := HBoxContainer.new()
	editor.add_child(actions)
	_button(actions, "Sortear nome", func() -> void:
		_char_name.text = Characters.random_name(String(_editing.get("model", "")))
		_edit_character("name", _char_name.text))
	_char_delete = _button(actions, "Apagar", _delete_character)
	_char_save = _button(editor, "Salvar", _save_character)
	# Prévia grande à direita, parada; ◀ ▶ embaixo giram o boneco.
	var stage := _vbox()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(stage)
	_char_preview = CharacterPreview.new()
	_char_preview.custom_minimum_size = Vector2(420, 560)
	_char_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.add_child(_char_preview)
	var turn := HBoxContainer.new()
	turn.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_child(turn)
	_button(turn, "◀", func() -> void: _char_preview.turn(-PI / 4.0))
	_button(turn, "▶", func() -> void: _char_preview.turn(PI / 4.0))
	_button(box, "Voltar", func() -> void: _show("main"))
	return box


func _refresh_characters(select_id := "") -> void:
	for child in _char_list.get_children():
		child.queue_free()
	var characters := SaveService.list_characters()
	if select_id.is_empty() and not _editing.is_empty():
		select_id = _editing.id
	_editing = {}
	if select_id.is_empty():
		select_id = Settings.active_character
	for character in characters:
		var active: bool = character.id == Settings.active_character
		var text := Txt.t("%s%s  ·  nível %d") % ["▶ " if active else "", character.name, Characters.level_of(character)]
		_button(_char_list, text, _select_character.bind(character.id))
		if character.id == select_id or (select_id.is_empty() and _editing.is_empty()):
			_editing = character
	if characters.size() < Characters.MAX:
		_button(_char_list, Txt.t("+ Novo personagem (%d/%d)") % [characters.size(), Characters.MAX], func() -> void:
			var created := Characters.create()
			SaveService.save_character(created)
			Settings.set_active_character(created.id)
			_refresh_characters(created.id))
	_show_editing()


## Escolher na lista já deixa o personagem como ativo (é com ele que você entra no mundo).
func _select_character(character_id: String) -> void:
	_pending_delete = ""
	Settings.set_active_character(character_id)
	_refresh_characters(character_id)


func _show_editing() -> void:
	var has := not _editing.is_empty()
	_refresh_look()
	for control: Control in [_char_name, _char_model, _char_save, _char_delete, _char_look]:
		control.visible = has
	_char_preview.show_character(_editing)
	if not has:
		_char_info.text = "Nenhum personagem ainda: crie um."
		return
	_char_name.text = _editing.name
	_char_model.select(Characters.MODELS.keys().find(_editing.model))
	_char_info.text = Txt.t("%s · nível %d · ▶ é com ele que você entra no mundo") % [Txt.t(Characters.MODELS.get(_editing.model, Characters.MODELS.values()[0])), Characters.level_of(_editing)]
	_char_delete.text = "Apagar"


func _edit_character(field: String, value: Variant) -> void:
	if _editing.is_empty():
		return
	_editing[field] = value
	if field == "model":
		_editing.name = Characters.name_after_swap(String(_editing.name), String(value))
		_char_name.text = _editing.name
	SaveService.save_character(_editing)
	_editing = SaveService.load_character(_editing.id)
	_char_preview.show_character(_editing)
	_refresh_look()
	_char_info.text = Txt.t("%s · nível %d") % [Txt.t(Characters.MODELS.get(_editing.model, Characters.MODELS.values()[0])), Characters.level_of(_editing)]


func _step_look(key: String, step: int) -> void:
	if _editing.is_empty():
		return
	var look: Dictionary = Characters.sanitize(_editing).look
	var sizes := {"hair": Characters.hairs_for(String(_editing.get("model", ""))).size(), "beard": Characters.BEARDS.size(), "skin": Characters.SKIN_TONES.size(),
		"hair_color": Characters.HAIR_COLORS.size()}
	look[key] = wrapi(int(look[key]) + step, 0, sizes[key])
	_edit_character("look", look)


func _refresh_look() -> void:
	if _char_look == null or _editing.is_empty():
		return
	var clean := Characters.sanitize(_editing)
	var look: Dictionary = clean.look
	var female := Characters.is_female(clean.model)
	for line in _char_look.get_children():
		var value: Label = line.get_child(1)
		var field: Array = value.get_meta("look_field")
		line.visible = not (female and field[0] == "beard")
		var text := ""
		match field[0]:
			"hair": text = Characters.HAIR_NAMES[Characters.hairs_for(clean.model)[look.hair]]
			"beard": text = Characters.BEARD_NAMES[look.beard]
			"skin": text = Characters.SKIN_NAMES[look.skin]
			"hair_color": text = Characters.HAIR_COLOR_NAMES[look.hair_color]
		value.text = "%s: %s" % [Txt.t(field[1]), Txt.t(text)]


## Salvar: grava o nome digitado e a aparência, deixa ele como ativo e volta ao menu.
func _save_character() -> void:
	if _editing.is_empty():
		return
	_edit_character("name", _char_name.text)
	Settings.set_active_character(_editing.id)
	_show("main")


## Apagar pede confirmação (o personagem leva junto inventário e nível).
func _delete_character() -> void:
	if _editing.is_empty():
		return
	if _pending_delete != _editing.id:
		_pending_delete = _editing.id
		_char_delete.text = "Confirmar? (perde itens e nível)"
		return
	_pending_delete = ""
	SaveService.delete_character(_editing.id)
	if Settings.active_character == _editing.id:
		var rest := SaveService.list_characters()
		Settings.set_active_character(rest[0].id if not rest.is_empty() else "")
	_editing = {}
	_refresh_characters()


func _build_settings() -> Control:
	var box := _vbox()
	# Abas (LB/RB, Q/E ou clique): uma página por vez cabe em qualquer tela.
	var pages := TabPages.new()
	pages.custom_minimum_size = Vector2(620, 0)
	pages.add_page("Configurações", SettingsPanel.new())
	pages.add_page("Voz", VoicePanel.new())
	box.add_child(pages)
	_button(box, "Voltar", func() -> void: _show("main"))
	return box


func _build_create() -> Control:
	var box := _vbox()
	box.add_child(_label("Novo mundo", 34))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Nome do mundo"
	_name_edit.text = Txt.t("Mundo de %s") % NetService.player_name
	_style_input(_name_edit)
	box.add_child(_name_edit)
	_seed_edit = LineEdit.new()
	_seed_edit.placeholder_text = "Semente (vazio = aleatória)"
	_style_input(_seed_edit)
	box.add_child(_seed_edit)
	_button(box, "Criar e jogar", _create_world)
	_button(box, "Voltar", func() -> void: _show("main"))
	return box


func _build_worlds() -> Control:
	var box := _vbox()
	box.add_child(_label("Meus mundos", 34))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 380)
	scroll.follow_focus = true
	box.add_child(scroll)
	_worlds_box = _vbox()
	_worlds_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_worlds_box)
	_button(box, "Voltar", func() -> void: _show("main"))
	return box


## Ações

func _create_world() -> void:
	var world_name := _name_edit.text.strip_edges()
	if world_name.is_empty():
		world_name = Txt.t("Mundo de %s") % NetService.player_name
	var seed_text := _seed_edit.text.strip_edges()
	var world_seed := randi()
	if seed_text.is_valid_int():
		world_seed = seed_text.to_int()
	elif not seed_text.is_empty():
		world_seed = seed_text.hash()
	var world := SaveService.new_world(world_name, world_seed, "offline")
	SaveService.save_world(world)
	_play(world)


## Todo mundo é co-op de sofá: mundo antigo, de quando dava para abrir na rede, vira de sofá também.
func _play(world: Dictionary) -> void:
	world["visibility"] = "offline"
	world.erase("password")
	if NetService.play_world(world) != OK:
		_status.text = NetService.last_message


func _refresh_worlds() -> void:
	for child in _worlds_box.get_children():
		child.queue_free()
	var worlds := SaveService.list_worlds()
	if worlds.is_empty():
		_worlds_box.add_child(_label("Nenhum mundo ainda. Crie um em \"Novo mundo\".", 22))
		return
	for world in worlds:
		var row := HBoxContainer.new()
		_worlds_box.add_child(row)
		var play := _button(row, str(world.name), _play.bind(world))
		play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var delete := _button(row, "Apagar", Callable())
		delete.pressed.connect(_delete_world.bind(str(world.id), delete))


## Apagar pede confirmação: o primeiro aperto troca o texto, o segundo apaga.
func _delete_world(world_id: String, button: Button) -> void:
	if _pending_delete != world_id:
		_pending_delete = world_id
		button.text = "Confirmar?"
		return
	_pending_delete = ""
	SaveService.delete_world(world_id)
	_refresh_worlds()
	_focus_first(_screens.worlds)


## Peças de interface

func _vbox() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	return box


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 54)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 22)
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button


func _label(text: String, size: int, color := UiSkin.TEXT) -> Label:
	if size >= 30:
		return UiSkin.title(text.to_upper(), size, UiSkin.AMBER)
	return UiSkin.label(text, size, color, "SemiBold", 4)


func _style_input(edit: LineEdit) -> void:
	edit.custom_minimum_size = Vector2(0, 52)
	edit.add_theme_font_size_override("font_size", 20)


## Foca o primeiro botão da tela (com controle, caixas de texto pedem teclado virtual).
func _focus_first(root: Control) -> void:
	for node in root.find_children("*", "Button", true, false):
		var control := node as Control
		if control.focus_mode == Control.FOCUS_ALL and control.is_visible_in_tree() and not control.is_queued_for_deletion() \
				and not (control is Button and control.disabled):
			control.grab_focus.call_deferred()
			return
