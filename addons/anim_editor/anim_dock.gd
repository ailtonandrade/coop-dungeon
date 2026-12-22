@tool
extends VBoxContainer
## Painel "Animações": o lugar de dizer "tal animação, em tal situação".
##
## Em cima, o conjunto de um tipo de corpo (fichas em characters/anims/): cada AÇÃO que o jogo
## pede ("jump", "turn180", "slash"...) e os clipes que fazem essa ação, em ordem de preferência.
## Ações herdadas da base aparecem em cinza; editar uma cria a troca só neste conjunto.
## Embaixo, os clipes que existem (fichas em assets/animations/clips/): de que arquivo vêm e como o
## importador trata o movimento do corpo. Duplo clique num clipe põe ele na frente da ação escolhida.
##
## Animação nova da Mixamo: salve o .fbx em assets/animations/mixamo/, clique "Importar Mixamo"
## (cria a ficha do clipe), ajuste a ficha se precisar (pulo, aterrissagem, escalada, virada),
## importe de novo e ligue o clipe a uma ação aqui.

const SetDef := preload("res://characters/anim_set_def.gd")
const ClipDef := preload("res://characters/anim_clip_def.gd")
const SETS_DIR := "res://characters/anims"
const CLIPS_DIR := "res://assets/animations/clips"
const MIXAMO_DIR := "res://assets/animations/mixamo"
const INHERITED := Color(0.6, 0.6, 0.6)

var _set_picker := OptionButton.new()
var _actions := Tree.new()
var _new_action := LineEdit.new()
var _clips := Tree.new()
var _filter := LineEdit.new()
var _status := Label.new()
var _sets: Array[Resource] = []
var _current: Resource


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var top := HBoxContainer.new()
	top.add_child(_label("Corpo:"))
	_set_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_picker.item_selected.connect(func(_i: int) -> void: _select_set(_set_picker.selected))
	top.add_child(_set_picker)
	top.add_child(_button("Ficha", "Abre a ficha do conjunto no Inspector", func() -> void:
		if _current:
			EditorInterface.edit_resource(_current)))
	add_child(top)

	add_child(_label("Ações (duplo clique na coluna para editar; clipes separados por vírgula):"))
	_actions.columns = 3
	_actions.column_titles_visible = true
	_actions.set_column_title(0, "Ação")
	_actions.set_column_title(1, "Clipes (o 1º que existir)")
	_actions.set_column_title(2, "Repete")
	_actions.set_column_expand(2, false)
	_actions.set_column_custom_minimum_width(2, 60)
	_actions.hide_root = true
	_actions.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_actions.custom_minimum_size.y = 240
	_actions.item_edited.connect(_on_action_edited)
	add_child(_actions)

	var add := HBoxContainer.new()
	_new_action.placeholder_text = "nova ação (ex.: vault)"
	_new_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add.add_child(_new_action)
	add.add_child(_button("Adicionar", "Cria a ação neste conjunto", _add_action))
	add.add_child(_button("Remover", "Tira a ação escolhida deste conjunto (volta a herdar da base, se houver)", _remove_action))
	add_child(add)

	add_child(HSeparator.new())
	var clip_bar := HBoxContainer.new()
	_filter.placeholder_text = "procurar clipe"
	_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter.text_changed.connect(func(_t: String) -> void: _fill_clips())
	clip_bar.add_child(_filter)
	clip_bar.add_child(_button("Importar Mixamo", "Transfere os .fbx de assets/animations/mixamo/ para os corpos (cria a ficha de quem não tem)", _import))
	clip_bar.add_child(_button("Pasta", "Abre a pasta onde salvar os .fbx da Mixamo", func() -> void:
		OS.shell_open(ProjectSettings.globalize_path(MIXAMO_DIR))))
	add_child(clip_bar)
	_clips.columns = 4
	_clips.column_titles_visible = true
	for i in 4:
		_clips.set_column_title(i, ["Clipe", "Arquivo", "Movimento", "Virada"][i])
	_clips.hide_root = true
	_clips.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_clips.custom_minimum_size.y = 200
	_clips.item_activated.connect(_use_clip)
	_clips.item_selected.connect(func() -> void:
		var def: Variant = _clips.get_selected().get_metadata(0)
		if def is Resource:
			EditorInterface.edit_resource(def))
	add_child(_clips)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	_load_sets()
	_fill_clips()


func _load_sets() -> void:
	_sets.clear()
	_set_picker.clear()
	for file in ResourceLoader.list_directory(SETS_DIR):
		if file.ends_with(".tres"):
			var def := load(SETS_DIR.path_join(file)) as Resource
			if def and def.get_script() == SetDef:
				_sets.append(def)
				_set_picker.add_item(def.id if not def.id.is_empty() else file.get_basename())
	if not _sets.is_empty():
		_select_set(0)


func _select_set(index: int) -> void:
	_current = _sets[index]
	_fill_actions()


## Ações do conjunto (as próprias e as herdadas da base, em cinza), em ordem alfabética.
func _fill_actions() -> void:
	_actions.clear()
	if _current == null:
		return
	var root := _actions.create_item()
	var merged: Dictionary = _current.to_dict()
	var names: Array = merged.actions.keys()
	names.sort()
	for action: String in names:
		var item := _actions.create_item(root)
		var own: bool = _current.actions.has(action)
		item.set_text(0, action)
		item.set_text(1, ", ".join(merged.actions[action]))
		item.set_editable(1, true)
		item.set_cell_mode(2, TreeItem.CELL_MODE_CHECK)
		item.set_checked(2, action in merged.loop)
		item.set_editable(2, true)
		if not own:
			for column in 3:
				item.set_custom_color(column, INHERITED)
			item.set_tooltip_text(0, "Herdada da base; editar cria a troca só neste conjunto.")


func _on_action_edited() -> void:
	var item := _actions.get_edited()
	var action := item.get_text(0)
	if _actions.get_edited_column() == 1:
		var clips := PackedStringArray()
		for part in item.get_text(1).split(",", false):
			if not part.strip_edges().is_empty():
				clips.append(part.strip_edges())
		_current.actions[action] = clips
	else:
		var loop: PackedStringArray = _current.loop
		if item.is_checked(2) and action not in loop:
			loop.append(action)
		elif not item.is_checked(2) and action in loop:
			loop.remove_at(loop.find(action))
		_current.loop = loop
	_save_set("%s: %s" % [action, item.get_text(1)])


func _add_action() -> void:
	var action := _new_action.text.strip_edges().to_lower().replace(" ", "_")
	if action.is_empty() or _current == null:
		return
	if not _current.actions.has(action):
		_current.actions[action] = PackedStringArray()
	_new_action.text = ""
	_save_set("ação nova: %s (escolha os clipes: duplo clique num clipe embaixo)" % action)
	_select_action(action)


func _remove_action() -> void:
	var item := _actions.get_selected()
	if item == null or not _current.actions.has(item.get_text(0)):
		_status.text = "Escolha uma ação deste conjunto (as cinzas são da base)."
		return
	_current.actions.erase(item.get_text(0))
	_save_set("ação removida: %s" % item.get_text(0))


## Duplo clique num clipe: ele vai para a frente da ação escolhida.
func _use_clip() -> void:
	var action_item := _actions.get_selected()
	var clip_item := _clips.get_selected()
	if action_item == null or clip_item == null:
		_status.text = "Escolha uma ação em cima e dê duplo clique no clipe."
		return
	var action := action_item.get_text(0)
	var clip: String = clip_item.get_metadata(1)
	var merged: Dictionary = _current.to_dict()
	var clips := PackedStringArray(merged.actions.get(action, []))
	if clip in clips:
		clips.remove_at(clips.find(clip))
	clips.insert(0, clip)
	_current.actions[action] = clips
	_save_set("%s agora usa %s" % [action, clip])
	_select_action(action)


func _select_action(action: String) -> void:
	var root := _actions.get_root()
	if root == null:
		return
	for item in root.get_children():
		if item.get_text(0) == action:
			item.select(0)
			_actions.scroll_to_item(item)


func _save_set(message: String) -> void:
	var err := ResourceSaver.save(_current)
	AnimSets.reload()
	_status.text = ("Salvo. " if err == OK else "Não salvou (%s). " % error_string(err)) + message
	_fill_actions()


## Clipes que existem: os das fichas (Mixamo) e os das outras bibliotecas do conjunto.
func _fill_clips() -> void:
	_clips.clear()
	var root := _clips.create_item()
	var needle := _filter.text.strip_edges().to_lower()
	var defs := {}
	for file in ResourceLoader.list_directory(CLIPS_DIR):
		if file.ends_with(".tres"):
			var def := load(CLIPS_DIR.path_join(file)) as Resource
			if def and def.get_script() == ClipDef:
				defs[def.clip] = def
	var libraries: Dictionary = _current.to_dict().libraries if _current else {}
	for prefix: String in libraries:
		if not ResourceLoader.exists(libraries[prefix]):
			continue
		var library := load(libraries[prefix]) as AnimationLibrary
		var names: Array = library.get_animation_list()
		names.sort()
		for clip_name: StringName in names:
			var full := "%s/%s" % [prefix, clip_name]
			if not needle.is_empty() and needle not in full.to_lower():
				continue
			var item := _clips.create_item(root)
			var animation := library.get_animation(clip_name)
			item.set_text(0, "%s  (%.1f s)" % [full, animation.length])
			item.set_metadata(1, full)
			var def: Resource = defs.get(String(clip_name)) if prefix == "mixamo" else null
			if def:
				item.set_metadata(0, def)
				item.set_text(1, def.source)
				item.set_text(2, "" if def.root_motion == "none" else def.root_motion)
				item.set_text(3, "sim" if def.root_yaw else "")
				item.set_tooltip_text(0, "Clique: abre a ficha no Inspector. Duplo clique: usa na ação escolhida.")
			else:
				item.set_tooltip_text(0, "Duplo clique: usa na ação escolhida.")


func _import() -> void:
	_status.text = "Importando (pode levar alguns minutos)..."
	await get_tree().process_frame
	var importer: GDScript = load("res://tools/importar_mixamo.gd")
	var lines: PackedStringArray = importer.run_all()
	for line in lines:
		print(line)
	EditorInterface.get_resource_filesystem().scan()
	var news := Array(lines).filter(func(l: String) -> bool: return l.begins_with("+") or l.begins_with("✗"))
	_status.text = "Importação pronta (detalhes na saída). " + "\n".join(news)
	_fill_clips()


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label


func _button(text: String, tip: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.pressed.connect(action)
	return button
