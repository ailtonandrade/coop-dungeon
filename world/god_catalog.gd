extends PanelContainer
## Catálogo do modo construtor (/editar): todas as peças com foto, busca por nome e categorias na
## lateral. Teclado e mouse: digite para buscar, clique escolhe. Controle: direcional anda, A escolhe,
## LB/RB trocam de categoria, B fecha. As fotos são tiradas na hora (uma por vez) e ficam guardadas em
## CACHE_DIR até o arquivo da peça mudar.
##
## Ferramenta do dono do jogo, como o god_mode.gd: fica fora do jogo exportado, sem class_name.

## Escolheu a peça (índice no catálogo).
signal picked(index: int)
signal closed
signal photo_ready(path: String)

const CACHE_DIR := "user://miniaturas_pecas"
const PHOTO := 112
const ALL := "Todas"
const RECENT := "Usadas agora"
const MAX_RECENT := 16

const CATEGORY_NAMES := {"Construcoes": "Construções", "Historia": "História", "Missoes": "Missões",
		"Downtown": "Pack Downtown", "Zombie": "Pack Zombie"}
const KIND_NAMES := {"fixo": "Fixa: desce até o chão", "conteiner": "Contêiner: dá para pôr itens dentro",
		"fisico": "Física: cai, rola e o herói empurra", "atravessavel": "Enfeite: dá para atravessar",
		"estrutura": "Estrutura: encaixa na vizinha", "": "Peça pronta"}

## Fotos já tiradas (caminho da peça -> foto), enquanto o jogo está aberto.
static var _photos := {}

## Monta só o visual de uma peça do catálogo: func(entry) -> Node3D (vem do god_mode).
var build_visual := Callable()

var _entries: Array[Dictionary] = []
var _recent: Array[String] = []
var _category := ALL
var _search: LineEdit
var _categories: ItemList
var _grid: ItemList
var _name: Label
var _about: Label
var _big: TextureRect
var _count: Label
var _queue: Array[int] = []
var _busy := false
var _blank: Texture2D
var _studio: SubViewport
var _holder: Node3D
var _camera: Camera3D


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", UiSkin.panel())
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	var empty := Image.create(PHOTO, PHOTO, false, Image.FORMAT_RGBA8)
	empty.fill(Color(1, 1, 1, 0.05))
	_blank = ImageTexture.create_from_image(empty)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	column.add_child(top)
	top.add_child(UiSkin.label("PEÇAS", 30, UiSkin.NEON, "Bold", 3))
	_search = LineEdit.new()
	_search.placeholder_text = Txt.t("Buscar: poste, muro, neon…")
	_search.clear_button_enabled = true
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_text: String) -> void: _fill())
	_search.text_submitted.connect(func(_text: String) -> void: _pick_selected())
	_search.gui_input.connect(_on_search_key)
	top.add_child(_search)
	_count = UiSkin.label("", 19, UiSkin.DIM, "Regular", 2)
	_count.custom_minimum_size.x = 120
	top.add_child(_count)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	column.add_child(body)
	_categories = ItemList.new()
	_categories.custom_minimum_size = Vector2(230, 640)
	_categories.focus_mode = Control.FOCUS_NONE
	_categories.item_selected.connect(func(index: int) -> void: _show_category(String(_categories.get_item_metadata(index))))
	body.add_child(_categories)
	_grid = ItemList.new()
	_grid.custom_minimum_size = Vector2(960, 640)
	_grid.icon_mode = ItemList.ICON_MODE_TOP
	_grid.max_columns = 0
	_grid.same_column_width = true
	_grid.fixed_column_width = 148
	_grid.fixed_icon_size = Vector2i(PHOTO, PHOTO)
	_grid.max_text_lines = 2
	_grid.item_selected.connect(_describe)
	_grid.item_activated.connect(func(_index: int) -> void: _pick_selected())
	_grid.item_clicked.connect(func(index: int, _at: Vector2, button: int) -> void:
		if button == MOUSE_BUTTON_LEFT:
			_grid.select(index)
			_pick_selected())
	for list: ItemList in [_categories, _grid]:
		list.add_theme_font_size_override("font_size", 18 if list == _categories else 16)
	_search.add_theme_font_size_override("font_size", 20)
	body.add_child(_grid)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 280
	body.add_child(side)
	_big = TextureRect.new()
	_big.custom_minimum_size = Vector2(280, 280)
	_big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	side.add_child(_big)
	_name = UiSkin.label("", 25, UiSkin.TEXT, "Bold", 3)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_name)
	_about = UiSkin.label("", 19, UiSkin.DIM, "Regular", 2)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(_about)
	column.add_child(UiSkin.prompt("Direcional anda · A escolhe · LB/RB categoria · B fecha",
			"Digite para buscar · setas andam · clique ou Enter escolhe · PgUp/PgDn categoria · Tab ou Esc fecha", 19, UiSkin.DIM, "Regular", 2))


## Abre com a peça `current` marcada. `typing`: já deixa o cursor na busca (teclado).
func open(entries: Array[Dictionary], current: int, typing: bool) -> void:
	_entries = entries
	_search.text = ""
	_category = String(entries[current].category) if current < entries.size() else ALL
	_fill_categories()
	visible = true
	_fill(current)
	if typing:
		_search.grab_focus()
	else:
		_grid.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	_queue.clear()
	_search.release_focus()
	_grid.release_focus()
	closed.emit()


## A peça foi colocada: entra no alto de "Usadas agora".
func remember(path: String) -> void:
	_recent.erase(path)
	_recent.push_front(path)
	if _recent.size() > MAX_RECENT:
		_recent.pop_back()


## Próxima categoria (+1) ou a anterior (-1).
func step_category(step: int) -> void:
	var at := 0
	for i in _categories.item_count:
		if String(_categories.get_item_metadata(i)) == _category:
			at = i
	at = wrapi(at + step, 0, _categories.item_count)
	_categories.select(at)
	_categories.ensure_current_is_visible()
	_show_category(String(_categories.get_item_metadata(at)))
	Sound.play("ui_move")


## Peças que aparecem agora, na ordem (índices no catálogo).
func shown() -> Array[int]:
	var result: Array[int] = []
	for i in _grid.item_count:
		result.append(int(_grid.get_item_metadata(i)))
	return result


func search(text: String) -> void:
	_search.text = text
	_fill()


func _show_category(category: String) -> void:
	_category = category
	_search.text = ""
	_fill()


func _fill_categories() -> void:
	_categories.clear()
	var totals := {}
	for entry in _entries:
		totals[entry.category] = int(totals.get(entry.category, 0)) + 1
	var names: Array[String] = [ALL]
	if not _recent.is_empty():
		names.append(RECENT)
	for category: String in totals:
		names.append(category)
	for category in names:
		var total: int = totals.get(category, _entries.size() if category == ALL else _recent.size())
		var index := _categories.add_item("%s  (%d)" % [category_title(category), total])
		_categories.set_item_metadata(index, category)
		if category == _category:
			_categories.select(index)


func _fill(select := -1) -> void:
	_grid.clear()
	_queue.clear()
	var words := plain(_search.text).split(" ", false)
	var found: Array[int] = []
	if words.is_empty() and _category == RECENT:
		for path in _recent:
			for i in _entries.size():
				if _entries[i].path == path:
					found.append(i)
	else:
		for i in _entries.size():
			var entry := _entries[i]
			# A busca olha o catálogo inteiro, não só a categoria aberta.
			if words.is_empty():
				if _category == ALL or entry.category == _category:
					found.append(i)
			else:
				var text := plain("%s %s %s" % [entry.name, entry.category, String(entry.path).get_file().get_basename()])
				if Array(words).all(func(word: String) -> bool: return text.contains(word)):
					found.append(i)
	for i in found:
		var photo := photo(String(_entries[i].path))
		var index := _grid.add_item(title(String(_entries[i].name)), photo if photo else _blank)
		_grid.set_item_metadata(index, i)
		if photo == null:
			_queue.append(i)
		if i == select or (index == 0 and select == -1):
			_grid.select(index)
	_count.text = Txt.t("%d peças") % found.size()
	var chosen := _grid.get_selected_items()
	if chosen.is_empty() and _grid.item_count > 0:
		_grid.select(0)
		chosen = _grid.get_selected_items()
	_describe(chosen[0] if not chosen.is_empty() else -1)
	_grid.ensure_current_is_visible.call_deferred()
	if not _busy and not _queue.is_empty():
		_shoot.call_deferred()


## "poste de luz" -> "Poste de luz".
static func title(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## Nome da categoria na tela: a pasta não tem acento nem maiúscula.
static func category_title(category: String) -> String:
	return Txt.t(String(CATEGORY_NAMES.get(category, category)))


## Texto sem acento e em minúsculas ("Contêiner" acha com "conteiner").
static func plain(text: String) -> String:
	var result := text.to_lower().replace("_", " ")
	for pair: Array in [["áàâãä", "a"], ["éèêë", "e"], ["íìîï", "i"], ["óòôõö", "o"], ["úùûü", "u"], ["ç", "c"], ["ñ", "n"]]:
		for letter: String in String(pair[0]):
			result = result.replace(letter, pair[1])
	return result


func _describe(index: int) -> void:
	if index < 0 or index >= _grid.item_count:
		_name.text = Txt.t("Nada com esse nome")
		_about.text = ""
		_big.texture = null
		return
	var entry := _entries[int(_grid.get_item_metadata(index))]
	_name.text = title(String(entry.name))
	_about.text = "%s\n%s" % [category_title(String(entry.category)), Txt.t(String(KIND_NAMES.get(entry.kind, KIND_NAMES[""])))]
	_big.texture = _photos.get(entry.path)


func _pick_selected() -> void:
	var chosen := _grid.get_selected_items()
	if chosen.is_empty():
		Sound.play("ui_error")
		return
	var index := int(_grid.get_item_metadata(chosen[0]))
	close()
	picked.emit(index)


## Com o cursor na busca, as setas e PgUp/PgDn já andam na grade.
func _on_search_key(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed) or _grid.item_count == 0:
		return
	var at := _grid.get_selected_items()[0] if not _grid.get_selected_items().is_empty() else 0
	var columns := maxi(int(_grid.size.x / (_grid.fixed_column_width + 8)), 1)
	var step := 0
	match (event as InputEventKey).keycode:
		KEY_DOWN:
			step = columns
		KEY_UP:
			step = -columns
		KEY_RIGHT:
			step = 1 if _search.caret_column == _search.text.length() else 0
		KEY_LEFT:
			step = -1 if _search.text.is_empty() else 0
	if step == 0:
		return
	at = clampi(at + step, 0, _grid.item_count - 1)
	_grid.select(at)
	_grid.ensure_current_is_visible()
	_describe(at)
	_search.accept_event()


## Atalhos da janela, antes da busca engolir a tecla. O god_mode chama no _input dele.
func handle_key(event: InputEventKey) -> bool:
	match event.physical_keycode:
		KEY_ESCAPE, KEY_TAB:
			close()
		KEY_PAGEUP:
			step_category(-1)
		KEY_PAGEDOWN:
			step_category(1)
		_:
			return false
	return true


# --- Fotos ------------------------------------------------------------------------------------

## Foto já tirada da peça, ou null.
static func photo(path: String) -> Texture2D:
	if _photos.has(path):
		return _photos[path]
	var file := _cache_file(path)
	if FileAccess.file_exists(file):
		var image := Image.load_from_file(file)
		if image:
			_photos[path] = ImageTexture.create_from_image(image)
			return _photos[path]
	return null


## Uma foto por versão da peça: mudou o arquivo, tira outra.
static func _cache_file(path: String) -> String:
	return CACHE_DIR.path_join("%s_%d.png" % [path.md5_text(), FileAccess.get_modified_time(path)])


func _build_studio() -> void:
	_studio = SubViewport.new()
	_studio.size = Vector2i(PHOTO * 2, PHOTO * 2)
	_studio.transparent_bg = true
	_studio.own_world_3d = true
	_studio.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_studio)
	for angles: Vector3 in [Vector3(-42, 35, 0), Vector3(-15, -140, 0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angles
		light.light_energy = 1.5 if angles.y > 0 else 0.5
		_studio.add_child(light)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.7, 0.72, 0.78)
	_studio.add_child(world)
	_holder = Node3D.new()
	_studio.add_child(_holder)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.far = 400.0
	_studio.add_child(_camera)


## Fotografa a fila, uma peça por vez, enquanto a janela está aberta.
func _shoot() -> void:
	if _busy or not is_inside_tree() or not build_visual.is_valid() or DisplayServer.get_name() == "headless":
		return
	_busy = true
	if _studio == null:
		_build_studio()
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	_studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	while visible and not _queue.is_empty():
		var index: int = _queue.pop_front()
		var path := String(_entries[index].path)
		if _photos.has(path):
			continue
		for child in _holder.get_children():
			child.free()
		var piece: Node3D = build_visual.call(_entries[index])
		if piece == null:
			continue
		_holder.add_child(piece)
		piece.rotation_degrees = Vector3(0, -32, 0)
		_holder.rotation_degrees = Vector3(20, 0, 0)
		var box := IconStudio._bounds(_holder)
		_camera.size = maxf(box.size.x, box.size.y) * 1.08 + 0.02
		_camera.position = box.get_center() + Vector3(0, 0, box.size.z + 2.0)
		_camera.make_current()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		var image := _studio.get_texture().get_image()
		if image == null or image.is_empty():
			continue
		image.resize(PHOTO, PHOTO, Image.INTERPOLATE_LANCZOS)
		_photos[path] = ImageTexture.create_from_image(image)
		image.save_png(_cache_file(path))
		photo_ready.emit(path)
		for i in _grid.item_count:
			if int(_grid.get_item_metadata(i)) == index:
				_grid.set_item_icon(i, _photos[path])
				if _grid.is_selected(i):
					_big.texture = _photos[path]
	_studio.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_busy = false
	# Fechou e abriu de novo no meio de uma foto: segue a fila nova.
	if visible and not _queue.is_empty():
		_shoot.call_deferred()
