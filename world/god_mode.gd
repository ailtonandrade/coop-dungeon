extends Node
## Modo construtor: ferramenta do DONO DO JOGO para montar o mapa andando por ele e carimbando
## peças prontas, como no editor de mapa, só que de dentro do jogo. Jogadores não têm acesso:
## este arquivo nem vai no jogo exportado (filtro de exportação; o mundo só carrega se ele
## existir e se estiver rodando pelo editor do Godot), sem class_name para ninguém citar, e não
## aparece em menu nenhum. Liga e desliga digitando COMMAND no chat (a mensagem não vai para a sala).
## Peça física cai de DROP_HEIGHT, rola e, quando para, fica gravada ali, direto na cena do
## bloco (WorldEdits).
##
## Teclado e mouse: Tab abre o catálogo (fotos e busca) · clique esquerdo coloca · T ou botão do meio
## copia a peça apontada · Q/E ou rodinha troca a peça (dentro da categoria) · V próxima categoria
## (Shift+V volta) · R gira 45° (Shift+R volta; Ctrl+rodinha gira de 15 em 15) · Z desfaz (Shift+Z
## refaz) · G pega a peça apontada · Delete apaga · F edita o conteúdo do contêiner (em cima de
## área/gatilho de missão: o nome; colocar uma já pede o nome) · H mostra todos os atalhos.
## Controle: Back abre o catálogo · X coloca à frente · RT copia · direcional ◀ ▶ troca a peça ·
## ▼ próxima categoria · ▲ pega · Y gira · B desfaz · LB apaga · RB edita o contêiner à frente.
## Categorias = subpastas de world/prefabs (PropBuilder.catalog).

## O que digitar no chat para entrar e sair.
## (O /construir é da construção da base dos jogadores; este editor de mapa é o /editar.)
const COMMAND := "/editar"

const MapWriter := preload("res://world/map_writer.gd")
const Catalog := preload("res://world/god_catalog.gd")
const History := preload("res://world/god_history.gd")

const DROP_HEIGHT := 1.5
const AHEAD := 2.5
const REMOVE_RADIUS := 1.6
## Encaixe de estrutura: grade sem vizinha e distância máxima até a vizinha.
const GRID := 0.5
## Ajuste de altura: passo normal e fino (Shift), e o dedo que peça chata sobe sozinha.
const LIFT_STEP := 0.05
const LIFT_FINE := 0.01
const FLAT_LIFT := 0.02
const FLAT_HEIGHT := 0.25
const SNAP_REACH := 1.6
const TURN_STEP := 45.0
const TURN_FINE := 15.0
## Peça física que não parar sozinha em tanto tempo é gravada onde estiver.
const SETTLE_MAX := 6.0

var active := false
var slot := -1

var _catalog: Array[Dictionary] = []
var _index := 0
var _yaw := 0.0
var _ghost: Node3D
var _ghost_material: StandardMaterial3D
var _target := Vector3.ZERO
var _target_ok := false
## Peças físicas caindo: [nó, chave do bloco, segundos].
var _settling: Array = []
## Desfazer e refazer de tudo o que foi feito nesta sessão.
var history: History
## Testes: arquivo de bloco no lugar do verdadeiro (chave do bloco -> caminho).
var test_scene_paths := {}
## Testes: ponto da tela no lugar do mouse de verdade.
var test_mouse := Vector2.INF
## Peça embaixo da mira: fica acesa, e é nela que pegar, apagar, copiar e editar valem.
var _pointed: Node3D
var _mark: StandardMaterial3D
## Peça pega para mudar de lugar (G / ▲): o nó no mundo e a altura dele acima do chão.
var _carrying: Node3D = null
## Altura extra da peça (PgUp/PgDn, Shift+rodinha; R3/L3 no controle). Home zera.
var _lift := 0.0
var _carry_lift := 0.0
var _hud: CanvasLayer
var _title: Label
var _piece: Label
var _hint: Label
var _context: Label
var _status: Label
var _status_left := 0.0
var _photo: TextureRect
var _help: PanelContainer
var _window: Catalog
var _pad_was := {}
## Caixa do documento (papel/livro da história): qual documento e o visual.
var _doc_panel: PanelContainer
var _doc_list: ItemList
var _doc_look: OptionButton
var _doc_target: Node
## Caixa do nome da área/gatilho de missão (abre ao colocar; F em cima renomeia).
var _name_panel: PanelContainer
var _name_title: Label
var _name_edit: LineEdit
var _name_radius: SpinBox
var _name_radius_row: HBoxContainer
var _name_target: Node
## Painel do conteúdo do contêiner (aberto sobre um contêiner do construtor).
var _loot_panel: PanelContainer
var _loot_items: ItemList
var _loot_inside: ItemList
var _loot_gold: Label
var _loot_target: Node
var _loot_lines: Array = []  # [[item, quantidade]...]
var _loot_gold_value := 0
## Minutos para o contêiner/item de missão voltar (0 = uma vez por mundo).
var _loot_refill: SpinBox


## O modo construtor da cena, ou null (no jogo exportado ele nem existe).
static func of(node: Node) -> Node:
	return node.get_tree().get_first_node_in_group("god_mode") if node.is_inside_tree() else null


func _ready() -> void:
	add_to_group("god_mode")
	_ghost_material = StandardMaterial3D.new()
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_material.albedo_color = Color(0.3, 0.95, 1.0, 0.45)
	_mark = StandardMaterial3D.new()
	_mark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark.albedo_color = Color(1.0, 0.72, 0.2, 0.3)
	history = History.new(self)
	_build_hud()


func _exit_tree() -> void:
	if history:
		history.clear()


## Só o dono do jogo: rodando pelo editor do Godot, mandando no mundo (sozinho, sofá ou host).
static func allowed() -> bool:
	return OS.has_feature("editor") and NetService.mode != NetService.Mode.CLIENT


## Aceita também "/editor" e a barra invertida ("\editar"), que saem fácil no teclado.
static func is_command(text: String) -> bool:
	var typed := text.strip_edges().to_lower().replace("\\", "/")
	return typed == COMMAND or typed == "/editor"


func toggle(p_slot: int) -> void:
	if active:
		stop()
	else:
		start(p_slot)


func start(p_slot: int) -> void:
	if not allowed() or _player_of(p_slot) == null:
		return
	slot = p_slot
	active = true
	Player.set_editor_shield("editar", true)
	_catalog = PropBuilder.catalog(true)
	_index = clampi(_index, 0, maxi(_catalog.size() - 1, 0))
	_player_of(slot).building = true
	InputService.builder_slot = slot
	# Peças de verdade de volta (a decoração juntada não dá para mexer).
	var streamer := get_tree().get_first_node_in_group("world_streamer")
	if streamer and streamer.has_method("set_batching"):
		streamer.set_batching(false)
	_rebuild_ghost()
	_hud.visible = true
	QuestArea.show_markers = true
	_refresh_hud()
	Chat.local_note(Txt.t("Modo construtor ligado (%s de novo para sair).") % COMMAND)


func stop() -> void:
	cancel_carry()
	QuestArea.show_markers = false
	if not active:
		return
	Player.set_editor_shield("editar", false)
	_window.close()
	_point_at(null)
	if _loot_panel.visible:
		close_loot_editor()
	if _name_panel.visible:
		_close_name_editor()
	if _doc_panel.visible:
		_close_document_picker()
	var player := _player_of(slot)
	if player:
		player.building = false
	InputService.builder_slot = -1
	active = false
	var streamer := get_tree().get_first_node_in_group("world_streamer")
	if streamer and streamer.has_method("set_batching"):
		streamer.set_batching(true)
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_hud.visible = false
	Chat.local_note("Modo construtor desligado.")


## Peça escolhida agora ({path, name, kind, def}).
func current() -> Dictionary:
	return _catalog[_index] if _index < _catalog.size() else {}


## Troca a peça dentro da categoria atual (dá a volta nela).
func select_next(step: int) -> void:
	if _catalog.is_empty():
		return
	var same := _in_category(current_category())
	var at := same.find(_index)
	_index = same[wrapi(at + step, 0, same.size())]
	Sound.play("ui_move")
	_rebuild_ghost()
	_refresh_hud()


## Vai para a primeira peça da próxima categoria (pasta).
func next_category(step: int) -> void:
	if _catalog.is_empty():
		return
	var names := PropBuilder.categories(_catalog)
	var category: String = names[wrapi(names.find(current_category()) + step, 0, names.size())]
	_index = _in_category(category)[0]
	Sound.play("ui_move")
	_rebuild_ghost()
	_refresh_hud()


func current_category() -> String:
	return String(current().get("category", PropBuilder.GENERAL))


## Índices do catálogo que estão na categoria.
func _in_category(category: String) -> Array[int]:
	var result: Array[int] = []
	for i in _catalog.size():
		if _catalog[i].category == category:
			result.append(i)
	return result


## Sobe/desce a peça (antes de colocar). Mostra a altura na barra do construtor.
func change_lift(delta_m: float) -> void:
	_lift = snappedf(clampf(_lift + delta_m, -3.0, 30.0), 0.01)
	Sound.play("ui_move")
	_refresh_hud()


## Abre o catálogo com fotos e busca (de novo fecha).
func open_catalog() -> void:
	if _window.visible:
		_window.close()
		return
	if _catalog.is_empty():
		return
	cancel_carry()
	_point_at(null)
	InputService.set_blocked(slot, true)
	_window.open(_catalog, _index, InputService.device_of(slot) == InputService.KEYBOARD)
	Sound.play("ui_open")


func _on_catalog_picked(index: int) -> void:
	select_index(index)
	Sound.play("ui_confirm")


## Escolhe a peça pelo índice no catálogo.
func select_index(index: int) -> void:
	_index = clampi(index, 0, maxi(_catalog.size() - 1, 0))
	_rebuild_ghost()
	_refresh_hud()


## Conta-gotas: passa a colocar uma peça igual à apontada, com o mesmo giro.
func copy_piece(node: Node3D) -> bool:
	if node:
		for i in _catalog.size():
			if _catalog[i].path == node.scene_file_path:
				cancel_carry()
				_yaw = node.global_rotation.y
				select_index(i)
				Sound.play("ui_confirm")
				return true
	Sound.play("ui_error")
	return false


func rotate_piece(step_deg: float) -> void:
	# Estrutura (parede, piso...) gira de 90 em 90, para fechar cantos certinho.
	if _current_kind() == "estrutura":
		step_deg = 90.0 * signf(step_deg)
		_yaw = snappedf(_yaw, PI / 2.0)
	_yaw = wrapf(_yaw + deg_to_rad(step_deg), 0.0, TAU)


## Coloca a peça escolhida no ponto (global). Retorna o nó criado, ou null.
func place_at(point: Vector3) -> Node3D:
	if _carrying:
		var moved := _carrying
		return moved if drop_carried(point) else null
	var entry := current()
	var streamer := WorldStreamer.of(self)
	if entry.is_empty() or streamer == null:
		return null
	# Modelo de pack ainda solto: vira peça pronta (fixa) agora, na pasta do pack.
	if entry.get("raw", false):
		var made := PropBuilder.make_from_model(String(entry.path), String(entry.pack))
		if made.is_empty():
			Sound.play("ui_error")
			return null
		entry.path = made
		entry.raw = false
		entry.def = load(PropBuilder.DEF_DIR.path_join(made.get_file().get_basename() + ".tres"))
	var found: Array = streamer.chunk_at(point)
	var chunk: Node3D = found[0]
	if chunk == null:
		return null
	var scene := load(String(entry.path)) as PackedScene
	var node := scene.instantiate() as Node3D if scene else null
	if node == null:
		return null
	var id := WorldEdits.new_id()
	node.name = id
	if node is LootContainer:
		node.container_id = id
	var physics := node is RigidBody3D
	WorldEdits.parent_in(chunk).add_child(node)
	if physics:
		node.global_transform = Transform3D(Basis(Vector3.UP, _yaw), point + Vector3.UP * DROP_HEIGHT)
	else:
		node.global_transform = placement(point)
	Sound.play("ui_confirm", point)
	if physics:
		_settling.append([node, found[1], 0.0])
	else:
		_finalize(node, found[1])
	# Área ou gatilho de missão: já pede o nome (no teclado; no controle fica o id automático).
	if _nameable(node) and InputService.device_of(slot) == InputService.KEYBOARD:
		open_name_editor(node)
	# Documento da história: já pede qual documento e o visual.
	if node is LoreNote:
		open_document_picker(node)
	_window.remember(String(entry.path))
	return node


func _note_near(point: Vector3) -> Node:
	var best: Node = null
	var best_distance := 2.5
	for note: Node3D in get_tree().get_nodes_in_group("lore_notes"):
		if not String(note.name).begins_with(WorldEdits.ID_PREFIX):
			continue
		var distance := Combat.flat(note.global_position - point).length()
		if distance < best_distance:
			best = note
			best_distance = distance
	return best


## Abre a caixa do documento: lista dos documentos da história e o visual.
func open_document_picker(note: Node) -> void:
	if note == null:
		Sound.play("ui_error")
		return
	_doc_target = note
	_doc_list.clear()
	for id in Lore.book().document_ids():
		var doc := Lore.document(id)
		var index := _doc_list.add_item("%s  (%s)" % [doc.title if doc.title else id, id])
		_doc_list.set_item_metadata(index, id)
		if id == String(note.get("document_id")):
			_doc_list.select(index)
	for i in _doc_look.item_count:
		if _doc_look.get_item_text(i) == String(note.get("look")):
			_doc_look.select(i)
	_doc_panel.visible = true
	InputService.set_blocked(slot, true)
	_doc_list.grab_focus()


## Grava o documento e o visual escolhidos (na cena do bloco ou no save do mundo) e fecha.
func confirm_document(document_id := "", look := "") -> void:
	if document_id.is_empty() and not _doc_list.get_selected_items().is_empty():
		document_id = String(_doc_list.get_item_metadata(_doc_list.get_selected_items()[0]))
	if look.is_empty():
		look = _doc_look.get_item_text(_doc_look.selected)
	_close_document_picker()
	if not is_instance_valid(_doc_target):
		return
	var before := entry_of(_doc_target)
	_doc_target.set("document_id", document_id)
	_doc_target.set("look", look)
	_save_changes(_doc_target, before, {"props": {"document_id": document_id, "look": look}})
	Sound.play("ui_confirm")
	Chat.local_note("Documento: %s (%s)" % [document_id if document_id else "nenhum", look])


func _close_document_picker() -> void:
	_doc_panel.visible = false
	if slot >= 0:
		InputService.set_blocked(slot, false)


func _build_document_panel() -> void:
	_doc_panel = PanelContainer.new()
	_doc_panel.add_theme_stylebox_override("panel", UiSkin.panel())
	_doc_panel.visible = false
	_doc_panel.set_anchors_preset(Control.PRESET_CENTER)
	_doc_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_doc_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_hud.add_child(_doc_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_doc_panel.add_child(column)
	column.add_child(UiSkin.label("DOCUMENTO DA HISTÓRIA", 20, UiSkin.NEON, "Bold", 3))
	column.add_child(UiSkin.label("Qual documento aparece ao ler (escreva os textos com /documentos).", 14, UiSkin.DIM, "Regular", 2))
	_doc_list = ItemList.new()
	_doc_list.custom_minimum_size = Vector2(460, 260)
	_doc_list.item_activated.connect(func(_index: int) -> void: confirm_document())
	column.add_child(_doc_list)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	row.add_child(UiSkin.label("Visual", 14, UiSkin.TEXT, "Regular", 2))
	_doc_look = OptionButton.new()
	for look_name: String in ["livro", "caderno", "placa", "terminal", "foto", "trofeu"]:
		_doc_look.add_item(look_name)
	row.add_child(_doc_look)
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	var ok := Button.new()
	ok.text = "Pronto (Enter / clique duplo)"
	ok.pressed.connect(func() -> void: confirm_document())
	buttons.add_child(ok)
	var cancel := Button.new()
	cancel.text = "Fechar (Esc)"
	cancel.pressed.connect(_close_document_picker)
	buttons.add_child(cancel)


## Área ou gatilho de missão (tem nome para as missões).
static func _nameable(node: Node) -> bool:
	return node is QuestArea or node is QuestTrigger


func _nameable_near(point: Vector3) -> Node:
	var best: Node = null
	var best_distance := 2.5
	for group: String in ["quest_areas", "quest_triggers"]:
		for node: Node3D in get_tree().get_nodes_in_group(group):
			if not String(node.name).begins_with(WorldEdits.ID_PREFIX):
				continue
			var distance := Combat.flat(node.global_position - point).length()
			if distance < best_distance:
				best = node
				best_distance = distance
	return best


## Abre a caixa do nome da área/gatilho (o id que as missões usam).
func open_name_editor(node: Node) -> void:
	if node == null:
		Sound.play("ui_error")
		return
	_name_target = node
	_name_title.text = "NOME DA ÁREA DE MISSÃO" if node is QuestArea else "NOME DO GATILHO DE MISSÃO"
	_name_edit.text = String(node.get("area_id" if node is QuestArea else "trigger_id"))
	# Área: também o tamanho do círculo (onde conta "chegou").
	_name_radius_row.visible = node is QuestArea
	if node is QuestArea:
		_name_radius.value = float(node.get("radius"))
	_name_panel.visible = true
	InputService.set_blocked(slot, true)
	_name_edit.grab_focus()
	_name_edit.select_all()


## Grava o nome (vazio = fica o id automático) e fecha.
func confirm_name(text: String = "") -> void:
	var typed := (text if not text.is_empty() else String(_name_edit.text)).strip_edges()
	var value := PropBuilder.id_from(typed) if not typed.is_empty() else ""
	_close_name_editor()
	if not is_instance_valid(_name_target):
		return
	var key := "area_id" if _name_target is QuestArea else "trigger_id"
	var before := entry_of(_name_target)
	var props := {key: value}
	_name_target.set(key, value)
	if _name_target is QuestArea:
		_name_target.set("radius", _name_radius.value)
		props["radius"] = _name_radius.value
	_save_changes(_name_target, before, {"props": props})
	# As listas do /missoes leem de novo.
	Quests._places.clear()
	Sound.play("ui_confirm")
	Chat.local_note("%s: %s" % ["Área" if key == "area_id" else "Gatilho", _name_target.call("id")])


func _close_name_editor() -> void:
	_name_panel.visible = false
	_name_edit.release_focus()
	if slot >= 0:
		InputService.set_blocked(slot, false)


func _build_name_panel() -> void:
	_name_panel = PanelContainer.new()
	_name_panel.add_theme_stylebox_override("panel", UiSkin.panel())
	_name_panel.visible = false
	_name_panel.set_anchors_preset(Control.PRESET_CENTER)
	_name_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_name_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_hud.add_child(_name_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_name_panel.add_child(column)
	_name_title = UiSkin.label("", 20, UiSkin.NEON, "Bold", 3)
	column.add_child(_name_title)
	column.add_child(UiSkin.label("É o id que as missões usam (ex.: patio_conteineres). Vazio = automático.", 14, UiSkin.DIM, "Regular", 2))
	_name_edit = LineEdit.new()
	_name_edit.custom_minimum_size = Vector2(420, 0)
	_name_edit.placeholder_text = "patio_conteineres"
	_name_edit.text_submitted.connect(func(text: String) -> void: confirm_name(text))
	column.add_child(_name_edit)
	_name_radius_row = HBoxContainer.new()
	_name_radius_row.add_theme_constant_override("separation", 8)
	column.add_child(_name_radius_row)
	_name_radius_row.add_child(UiSkin.label("Raio (m) — o círculo onde conta \"chegou\"", 14, UiSkin.TEXT, "Regular", 2))
	_name_radius = SpinBox.new()
	_name_radius.min_value = 1.0
	_name_radius.max_value = 30.0
	_name_radius.step = 0.5
	_name_radius.value = 3.0
	_name_radius.value_changed.connect(func(value: float) -> void:
		if is_instance_valid(_name_target) and _name_target is QuestArea:
			_name_target.set("radius", value))
	_name_radius_row.add_child(_name_radius)
	var row := HBoxContainer.new()
	column.add_child(row)
	var ok := Button.new()
	ok.text = "Pronto (Enter)"
	ok.pressed.connect(func() -> void: confirm_name())
	row.add_child(ok)
	var cancel := Button.new()
	cancel.text = "Deixar automático (Esc)"
	cancel.pressed.connect(_close_name_editor)
	row.add_child(cancel)


## Desfaz o último passo (colocar, mover, apagar, mudar conteúdo).
func undo() -> void:
	# Peça física ainda caindo: some antes de ser gravada.
	if not _settling.is_empty():
		var body: Node = _settling.pop_back()[0]
		if is_instance_valid(body):
			_say(Txt.t("Desfeito: %s") % name_of(body))
			body.queue_free()
			Sound.play("ui_back")
			return
	var done := history.undo()
	Sound.play("ui_back" if done else "ui_error")
	_say(Txt.t("Desfeito: %s") % done if done else Txt.t("Nada para desfazer aqui perto"))


func redo() -> void:
	var done := history.redo()
	Sound.play("ui_confirm" if done else "ui_error")
	_say(Txt.t("Refeito: %s") % done if done else Txt.t("Nada para refazer"))


## Apaga a peça mais perto do ponto: as do construtor e também as do mapa (postes, letreiros,
## barris... qualquer peça pronta posta pelo editor de mapa). Casas, chão e NPCs não.
func remove_near(point: Vector3) -> bool:
	return remove_node(piece_near(point))


func remove_node(best: Node3D) -> bool:
	if best == null:
		Sound.play("ui_error")
		return false
	if _is_builder_piece(best):
		return remove_piece(String(best.name))
	return _remove_map_piece(best)


## Peça (do construtor ou do mapa) mais perto do ponto, no chão. Null se nenhuma perto.
func piece_near(point: Vector3) -> Node3D:
	var streamer := WorldStreamer.of(self)
	if streamer == null:
		return null
	var best: Node3D = null
	var best_distance := REMOVE_RADIUS
	for chunk: Node in streamer.get_children():
		for node: Node in chunk.find_children("*", "Node3D", true, false):
			if node == _carrying or not is_piece(node, chunk):
				continue
			var distance := Combat.flat((node as Node3D).global_position - point).length()
			if distance < best_distance:
				best = node
				best_distance = distance
	return best


## O que o construtor pode apagar e mover: peças dele e peças prontas (cenas) do mapa.
static func is_piece(node: Node, chunk: Node) -> bool:
	if not node is Node3D or (node as Node3D).get_parent() == null:
		return false
	if _is_builder_piece(node):
		return true
	var path := node.scene_file_path
	return node.owner == chunk and path.ends_with(".tscn") and not path.begins_with("res://world/lore/") \
			and not path.begins_with("res://world/interiors/") and not path.begins_with("res://world/chunks/")


static func _is_builder_piece(node: Node) -> bool:
	return String(node.name).begins_with(WorldEdits.ID_PREFIX)


func _chunk_of(node: Node) -> Node3D:
	var streamer := WorldStreamer.of(self)
	var current_node := node
	while current_node and current_node.get_parent() != streamer:
		current_node = current_node.get_parent()
	return current_node as Node3D


## Peça do mapa: sai da cena do bloco (o arquivo) e do mundo. Fica guardada para o desfazer.
func _remove_map_piece(node: Node3D) -> bool:
	var chunk := _chunk_of(node)
	if chunk == null or not WorldEdits.saves_in_map_files():
		Sound.play("ui_error")
		return false
	var key: String = WorldStreamer.of(self).key_of(chunk)
	var path := chunk.get_path_to(node)
	var title := name_of(node)
	var held := take_map_piece(key, path)
	if held.is_empty():
		Sound.play("ui_error")
		return false
	held.merge({"type": "map_remove", "key": key, "path": path, "name": title})
	history.push(held)
	Sound.play("ui_back")
	_say(Txt.t("Apagado do mapa: %s") % title)
	return true


# --- O que o desfazer usa ---------------------------------------------------------------------

func _scene_path(key: String) -> String:
	return String(test_scene_paths.get(key, WorldStreamer.of(self).scene_path_of(key)))


func _loaded_chunk(key: String) -> Node3D:
	for chunk: Node in WorldStreamer.of(self).get_children():
		if not chunk.is_queued_for_deletion() and WorldStreamer.of(self).key_of(chunk) == key:
			return chunk as Node3D
	return null


## Tira a peça do mapa do arquivo e do mundo, inteira: {"file", "live"}, ou {} se não deu.
func take_map_piece(key: String, path: NodePath) -> Dictionary:
	var chunk := _loaded_chunk(key)
	var node := chunk.get_node_or_null(path) if chunk else null
	if node == null:
		return {}
	if node == _pointed:
		_point_at(null)
	var file := MapWriter.take_path(_scene_path(key), path)
	if file.is_empty():
		return {}
	var live := MapWriter.detach(node, chunk)
	WorldStreamer.bake_navigation(chunk, true)
	return {"file": file, "live": live}


func return_map_piece(key: String, file: Dictionary, live: Dictionary) -> bool:
	var chunk := _loaded_chunk(key)
	if chunk == null or not MapWriter.put_back(_scene_path(key), file):
		return false
	MapWriter.attach(chunk, live)
	WorldStreamer.bake_navigation(chunk, true)
	return true


func move_map_piece(key: String, path: NodePath, local: Transform3D) -> bool:
	var chunk := _loaded_chunk(key)
	var node := chunk.get_node_or_null(path) as Node3D if chunk else null
	if node == null or not MapWriter.move_path(_scene_path(key), path, local):
		return false
	node.transform = local
	WorldStreamer.bake_navigation(chunk, true)
	return true


## Deixa a peça do construtor como no registro `wanted` ({} = sem ela). `now`: como está agora.
func set_piece(id: String, wanted: Dictionary, now: Dictionary) -> bool:
	var streamer := WorldStreamer.of(self)
	if streamer == null or (not wanted.is_empty() and not streamer.is_loaded(String(wanted.key))):
		return false
	if not now.is_empty():
		_take_out(id, String(now.key))
	if not wanted.is_empty():
		var entry := wanted.duplicate(true)
		streamer.apply_edit(entry)
		var in_file := WorldEdits.saves_in_map_files() and MapWriter.save_to_scene(_scene_path(String(entry.key)), entry)
		NetService.add_world_edit(entry, in_file)
	return true


## Tira a peça do construtor do mundo, do arquivo do bloco e do save. False se ela não existia.
func _take_out(id: String, key: String) -> bool:
	if WorldEdits.saves_in_map_files():
		MapWriter.remove_from_scene(_scene_path(key), id)
	NetService.remove_world_edit(id)
	var chunk := _loaded_chunk(key)
	var node := WorldEdits.parent_in(chunk).get_node_or_null(NodePath(id)) if chunk else null
	if node == null:
		return false
	if node == _pointed:
		_point_at(null)
	# Sai da árvore já: o desfazer pode pôr outra com o mesmo nome neste quadro.
	node.get_parent().remove_child(node)
	node.queue_free()
	WorldStreamer.bake_navigation(chunk, true)
	return true


## Registro da peça do construtor como ela está agora: o desta sessão ou, para as de outros dias
## (que só existem no arquivo do bloco), montado a partir dela.
func entry_of(node: Node) -> Dictionary:
	var known := NetService.world_edit(String(node.name))
	if not known.is_empty():
		return known.duplicate(true)
	var chunk := _chunk_of(node)
	if chunk == null:
		return {}
	var entry := {
		"id": String(node.name),
		"key": WorldStreamer.of(self).key_of(chunk),
		"prefab": node.scene_file_path,
		"xform": WorldEdits.pack_xform(chunk.global_transform.affine_inverse() * (node as Node3D).global_transform),
	}
	var container := node as LootContainer
	if container:
		var lines := []
		for line: ContainerItem in container.contents:
			if line:
				lines.append([line.item_id, line.count])
		entry["loot"] = lines
		entry["gold"] = container.gold
		entry["refill"] = container.refill_minutes
	var props := _changed_props(node)
	if not props.is_empty():
		entry["props"] = props
	return entry


## O que foi mudado na peça em relação à peça pronta (nome da área, documento...).
static func _changed_props(node: Node) -> Dictionary:
	var result := {}
	var scene := load(node.scene_file_path) as PackedScene if ResourceLoader.exists(node.scene_file_path) else null
	var fresh := scene.instantiate() if scene else null
	if fresh == null:
		return result
	for property: Dictionary in node.get_property_list():
		var usage := int(property.usage)
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0 or usage & PROPERTY_USAGE_EDITOR == 0 \
				or not int(property.type) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_VECTOR3, TYPE_COLOR] \
				or String(property.name) in ["container_id", "gold", "refill_minutes"]:
			continue
		if node.get(property.name) != fresh.get(property.name):
			result[String(property.name)] = node.get(property.name)
	fresh.free()
	return result


## Grava mudanças de conteúdo/nome da peça (no arquivo do bloco ou no save) e deixa desfazer.
func _save_changes(node: Node, before: Dictionary, changes: Dictionary) -> void:
	if before.is_empty():
		return
	var id := String(node.name)
	var known := NetService.world_edit(id)
	var entry := known if not known.is_empty() else before.duplicate(true)
	for key: String in changes:
		if key == "props":
			var props: Dictionary = entry.get("props", {})
			props.merge(changes.props, true)
			entry["props"] = props
		else:
			entry[key] = changes[key]
	if (NetService.world.get("placed", []) as Array).has(entry):
		NetService.world_edit_changed(entry)
	elif WorldEdits.saves_in_map_files():
		if changes.has("props"):
			MapWriter.save_props_to_scene(_scene_path(String(entry.key)), entry)
		else:
			MapWriter.save_loot_to_scene(_scene_path(String(entry.key)), entry)
	if before != entry:
		history.push({"type": "piece", "id": id, "name": name_of(node), "before": before, "after": entry.duplicate(true)})


## Nome da peça para mostrar na tela.
func name_of(node: Node) -> String:
	for entry in _catalog:
		if entry.path == node.scene_file_path:
			return Catalog.title(String(entry.name))
	return String(node.name).capitalize()


## Pega a peça perto do ponto para mudar de lugar (ou larga, se já está carregando uma).
func grab_near(point: Vector3) -> bool:
	return grab_node(null if is_instance_valid(_carrying) else piece_near(point))


func grab_node(node: Node3D) -> bool:
	if _carrying:
		cancel_carry()
		return false
	_point_at(null)
	if node == null:
		Sound.play("ui_error")
		return false
	_carrying = node
	# Altura acima do chão (letreiro na parede continua na mesma altura no lugar novo).
	var space := node.get_world_3d().direct_space_state
	var from := node.global_position + Vector3.UP * 0.2
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 20.0, GameConfig.LAYER_SOLID)
	var hit := space.intersect_ray(query)
	_carry_lift = node.global_position.y - (hit.position as Vector3).y if not hit.is_empty() else 0.0
	_carry_lift = maxf(_carry_lift, 0.0)
	_yaw = node.global_rotation.y
	node.visible = false
	_rebuild_ghost()
	_refresh_hud()
	Sound.play("ui_move")
	return true


func cancel_carry() -> void:
	if is_instance_valid(_carrying):
		_carrying.visible = true
	_carrying = null
	_rebuild_ghost()
	_refresh_hud()


## Larga a peça carregada no ponto: muda de lugar no mundo e no arquivo.
func drop_carried(point: Vector3) -> bool:
	var node := _carrying
	if not is_instance_valid(node):
		_carrying = null
		return false
	var streamer := WorldStreamer.of(self)
	var found: Array = streamer.chunk_at(point)
	var target_chunk: Node3D = found[0]
	var old_chunk := _chunk_of(node)
	if target_chunk == null or old_chunk == null:
		Sound.play("ui_error")
		return false
	var wanted := Transform3D(Basis(Vector3.UP, _yaw) * Basis.from_scale(node.global_basis.get_scale()), point + Vector3.UP * (_carry_lift + _lift))
	if kind_of_node(node) == "estrutura":
		var snapped := placement(point)
		wanted = Transform3D(snapped.basis * Basis.from_scale(node.global_basis.get_scale()), snapped.origin)
	if _is_builder_piece(node):
		var old_key: String = streamer.key_of(old_chunk)
		var before := entry_of(node)
		if WorldEdits.saves_in_map_files():
			MapWriter.remove_from_scene(_scene_path(old_key), String(node.name))
		NetService.remove_world_edit(String(node.name))
		if target_chunk != old_chunk:
			node.reparent(WorldEdits.parent_in(target_chunk))
		node.global_transform = wanted
		_finalize(node, found[1], before)
	else:
		# Peça do mapa: fica no mesmo bloco (o arquivo de cada bloco é separado).
		if target_chunk != old_chunk or not WorldEdits.saves_in_map_files():
			Sound.play("ui_error")
			_say(Txt.t("Peça do mapa só muda de lugar dentro do mesmo bloco"))
			return false
		var was := node.transform
		var local := (node.get_parent() as Node3D).global_transform.affine_inverse() * wanted
		var step := {"type": "map_move", "key": streamer.key_of(old_chunk), "path": old_chunk.get_path_to(node), "name": name_of(node), "before": was, "after": local}
		if not move_map_piece(step.key, step.path, local):
			Sound.play("ui_error")
			return false
		history.push(step)
		_say(Txt.t("Mudou de lugar: %s") % name_of(node))
	node.visible = true
	_carrying = null
	_rebuild_ghost()
	_refresh_hud()
	Sound.play("ui_confirm", point)
	return true


func remove_piece(id: String) -> bool:
	var streamer := WorldStreamer.of(self)
	if streamer == null:
		return false
	for chunk: Node3D in streamer.get_children():
		var node := WorldEdits.parent_in(chunk).get_node_or_null(NodePath(id))
		if node == null or node.is_queued_for_deletion():
			continue
		var title := name_of(node)
		var falling := _settling.filter(func(item: Array) -> bool: return is_instance_valid(item[0]) and item[0] == node)
		var before := entry_of(node) if falling.is_empty() else {}
		_settling = _settling.filter(func(item: Array) -> bool: return not falling.has(item))
		_take_out(id, streamer.key_of(chunk))
		if not before.is_empty():
			history.push({"type": "piece", "id": id, "name": title, "before": before, "after": {}})
		Sound.play("ui_back")
		_say(Txt.t("Apagado: %s") % title)
		return true
	return false


## Grava a peça onde ela está agora. `before`: o registro dela antes (mudou de lugar), {} se é nova.
func _finalize(node: Node3D, key: String, before := {}) -> void:
	var streamer := WorldStreamer.of(self)
	var chunk: Node3D = streamer.chunk_at(node.global_position)[0] if streamer else null
	if chunk == null:
		return
	# Rolou para o bloco vizinho antes de parar: vale o bloco onde está.
	key = streamer.key_of(chunk)
	if _chunk_of(node) != chunk:
		node.reparent(WorldEdits.parent_in(chunk))
	var entry := before.duplicate(true)
	entry.merge({
		"id": String(node.name),
		"key": key,
		"prefab": node.scene_file_path,
		"xform": WorldEdits.pack_xform(chunk.global_transform.affine_inverse() * node.global_transform),
	}, true)
	var in_file := WorldEdits.saves_in_map_files() and MapWriter.save_to_scene(_scene_path(key), entry)
	NetService.add_world_edit(entry, in_file)
	history.push({"type": "piece", "id": entry.id, "name": name_of(node), "before": before, "after": entry.duplicate(true)})
	WorldStreamer.bake_navigation(chunk, true)
	var where := Txt.t("no mapa") if in_file else Txt.t("no save do mundo")
	_say((Txt.t("Mudou de lugar: %s") if not before.is_empty() else Txt.t("Salvo %s: %%s") % where) % name_of(node))


## Encaixe

## Onde a peça escolhida (ou a carregada) fica se largar agora no ponto:
## - estrutura (parede, piso, telhado...): fica onde está, sem cair, e encaixa na estrutura
##   vizinha (lado com lado ou em cima, com o giro dela de 90 em 90); longe de outra, prende
##   numa grade de meio metro;
## - peça fixa, contêiner ou enfeite solto no ar: desce até o chão (ou o que tiver embaixo);
## - peça física: cai sozinha (nasce no alto, ver place_at).
func placement(point: Vector3) -> Transform3D:
	var basis := Basis(Vector3.UP, _yaw)
	var kind := kind_of_node(_carrying) if is_instance_valid(_carrying) else _current_kind()
	if kind == "estrutura":
		var box := _carried_box() if is_instance_valid(_carrying) else _entry_box(current())
		return _snap_structure(point, box)
	if kind != "fisico":
		point = _floor_below(point)
	return Transform3D(basis, point + Vector3.UP * _lift)


func _current_kind() -> String:
	if is_instance_valid(_carrying):
		return kind_of_node(_carrying)
	return String(current().get("kind", "fixo"))


## Tipo da peça já no mundo (pela ficha dela), "" se não tiver ficha.
static func kind_of_node(node: Node) -> String:
	if node == null or not node.has_meta("prop_def"):
		return ""
	var path := String(node.get_meta("prop_def"))
	if not _kind_cache.has(path):
		var def := load(path) as PropDef if ResourceLoader.exists(path) else null
		_kind_cache[path] = def.kind if def else ""
	return _kind_cache[path]


static var _kind_cache := {}
static var _box_cache := {}


## Caixa da peça (no espaço dela) pela colisão (as peças prontas têm a base no chão e o centro no meio).
static func box_of(node: Node) -> AABB:
	var collision := node.get_node_or_null("Collision") as CollisionShape3D
	if collision and collision.shape is BoxShape3D:
		var size := (collision.shape as BoxShape3D).size
		return AABB(collision.position - size / 2.0, size)
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var local := _relative(node, mesh) * mesh.get_aabb()
		box = local if first else box.merge(local)
		first = false
	return box if not first else AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)


func _entry_box(entry: Dictionary) -> AABB:
	var path := String(entry.get("path", ""))
	if _box_cache.has(path):
		return _box_cache[path]
	var box := AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)
	if entry.get("raw", false):
		var preview := PropBuilder.preview_from_model(path)
		if preview:
			var raw := box_of(preview)
			# Ao carimbar, a peça fica com a base no chão e o centro no meio.
			box = AABB(Vector3(-raw.size.x / 2.0, 0, -raw.size.z / 2.0), raw.size)
			preview.free()
	elif ResourceLoader.exists(path):
		var node := (load(path) as PackedScene).instantiate()
		box = box_of(node)
		node.free()
	_box_cache[path] = box
	return box


func _carried_box() -> AABB:
	return box_of(_carrying)


func _floor_below(point: Vector3) -> Vector3:
	var space := get_viewport().world_3d.direct_space_state if get_viewport() else null
	if space == null:
		return point
	var from := point + Vector3.UP * 0.3
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 40.0, GameConfig.LAYER_SOLID)
	if is_instance_valid(_carrying) and _carrying is CollisionObject3D:
		query.exclude = [(_carrying as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(query)
	return hit.position if not hit.is_empty() else point


## Estruturas já no mundo perto do ponto (as do mapa e as do construtor).
func _structures_near(point: Vector3, reach: float) -> Array[Node3D]:
	var found: Array[Node3D] = []
	var streamer := WorldStreamer.of(self)
	if streamer == null:
		return found
	for chunk: Node in streamer.get_children():
		for node: Node in chunk.find_children("*", "StaticBody3D", true, false):
			if node == _carrying or not node.has_meta("prop_def") or kind_of_node(node) != "estrutura":
				continue
			if (node as Node3D).global_position.distance_to(point) < reach:
				found.append(node)
	return found


## Encaixe de estrutura: lado com lado (paredes em fila, cantos) ou em cima (outro andar), na
## vizinha mais perto do ponto; sem vizinha perto, grade de meio metro.
func _snap_structure(point: Vector3, box: AABB) -> Transform3D:
	var half := box.size / 2.0
	var center_local := box.get_center()
	var want := point + Vector3.UP * half.y
	# Sem vizinha: grade, na altura do chão + o ajuste de altura (PgUp/PgDn). Peça bem chata (rua,
	# calçada, piso) sobe um dedo sozinha para não piscar com o chão.
	var flat := FLAT_LIFT if box.size.y < 0.15 else 0.0
	var best := Transform3D(Basis(Vector3.UP, snappedf(_yaw, PI / 2.0)),
			Vector3(snappedf(point.x, GRID), point.y + _lift + flat, snappedf(point.z, GRID)))
	var best_distance := SNAP_REACH + maxf(box.size.x, box.size.z) * 0.5
	for neighbor in _structures_near(point, 14.0):
		var n_xform := neighbor.global_transform.orthonormalized()
		var n_box := box_of(neighbor)
		var n_scale := neighbor.global_basis.get_scale()
		n_box = AABB(n_box.position * n_scale, n_box.size * n_scale)
		var n_center := n_box.get_center()
		var n_half := n_box.size / 2.0
		var n_yaw := n_xform.basis.get_euler().y
		# Giro da peça nova relativo à vizinha, sempre de 90 em 90.
		var turns := roundi(wrapf(_yaw - n_yaw, -PI, PI) / (PI / 2.0))
		var relative := Basis(Vector3.UP, turns * PI / 2.0)
		var new_half := (relative * half).abs()
		var new_center_offset := relative * center_local
		var spots: Array[Vector3] = [
			Vector3(n_center.x + n_half.x + new_half.x, n_center.y - n_half.y + new_half.y, n_center.z),
			Vector3(n_center.x - n_half.x - new_half.x, n_center.y - n_half.y + new_half.y, n_center.z),
			Vector3(n_center.x, n_center.y - n_half.y + new_half.y, n_center.z + n_half.z + new_half.z),
			Vector3(n_center.x, n_center.y - n_half.y + new_half.y, n_center.z - n_half.z - new_half.z),
			Vector3(n_center.x, n_center.y + n_half.y + new_half.y, n_center.z),
		]
		# Canto: parede girada 90° encosta na ponta da vizinha.
		if turns % 2 != 0:
			for side: float in [-1.0, 1.0]:
				for depth: float in [-1.0, 1.0]:
					spots.append(Vector3(n_center.x + side * (n_half.x - new_half.x), n_center.y - n_half.y + new_half.y,
							n_center.z + depth * (n_half.z + new_half.z)))
		for spot in spots:
			var world_center: Vector3 = n_xform * spot
			# Lugar já ocupado por outra estrutura igual: pula.
			if world_center.distance_to(n_xform * n_center) < 0.05:
				continue
			var distance := world_center.distance_to(want)
			if distance < best_distance:
				best_distance = distance
				var basis := n_xform.basis * relative
				best = Transform3D(basis, n_xform * (spot - new_center_offset))
	return best


func _physics_process(delta: float) -> void:
	for item: Array in _settling.duplicate():
		var body := item[0] as RigidBody3D
		if not is_instance_valid(body):
			_settling.erase(item)
			continue
		item[2] += delta
		if (item[2] > 0.5 and body.sleeping) or item[2] > SETTLE_MAX:
			_settling.erase(item)
			_finalize(body, item[1])
	if not active:
		return
	var player := _player_of(slot)
	if player == null:
		stop()
		return
	_status_left -= delta
	if _status_left <= 0.0 and _status.text:
		_status.text = ""
	if _window.visible:
		if _ghost:
			_ghost.visible = false
		_read_pad()
		return
	_update_target(player)
	_read_pad()
	if _ghost:
		_ghost.visible = _target_ok
		_ghost.global_transform = placement(_target) if not is_instance_valid(_carrying) or kind_of_node(_carrying) == "estrutura" \
				else Transform3D(Basis(Vector3.UP, _yaw), _target)


## Ponto onde a peça vai: o cursor do mouse no chão (teclado) ou à frente do herói (controle).
func _update_target(player: Node3D) -> void:
	var space := player.get_world_3d().direct_space_state
	var camera := get_viewport().get_camera_3d()
	var from: Vector3
	var to: Vector3
	if InputService.device_of(slot) == InputService.KEYBOARD and camera:
		var screen := get_viewport().get_mouse_position()
		if test_mouse != Vector2.INF:
			screen = test_mouse
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			screen = get_viewport().get_visible_rect().size / 2.0
		from = camera.project_ray_origin(screen)
		to = from + camera.project_ray_normal(screen) * 80.0
	else:
		var ahead: Vector3 = player.global_position + (-player.global_basis.z) * AHEAD
		from = ahead + Vector3.UP * 4.0
		to = ahead + Vector3.DOWN * 6.0
	var query := PhysicsRayQueryParameters3D.create(from, to, GameConfig.LAYER_SOLID)
	# A peça carregada está escondida no lugar antigo: a mira passa por ela.
	if is_instance_valid(_carrying):
		query.exclude = _bodies_of(_carrying)
	var hit := space.intersect_ray(query)
	_target_ok = not hit.is_empty()
	if _target_ok:
		_target = hit.position
	_point_at(null if is_instance_valid(_carrying) or not _target_ok else _piece_of(hit.collider as Node))


static func _bodies_of(node: Node) -> Array[RID]:
	var result: Array[RID] = []
	if node is CollisionObject3D:
		result.append((node as CollisionObject3D).get_rid())
	for body: CollisionObject3D in node.find_children("*", "CollisionObject3D", true, false):
		result.append(body.get_rid())
	return result


## Peça inteira a que este corpo pertence (o poste, e não o braço dele), ou null (chão, casa...).
func _piece_of(body: Node) -> Node3D:
	var chunk := _chunk_of(body) if body else null
	var found: Node3D = null
	var node := body
	while chunk and node and node != chunk:
		if is_piece(node, chunk):
			found = node as Node3D
		node = node.get_parent()
	return found


## Acende a peça apontada e mostra o nome dela.
func _point_at(node: Node3D) -> void:
	if node == _pointed and (node == null or is_instance_valid(node)):
		return
	if is_instance_valid(_pointed):
		_paint(_pointed, null)
	_pointed = node
	# Rua, calçada e piso mostram só o nome: chão inteiro aceso atrapalha mirar.
	if node and box_of(node).size.y > FLAT_HEIGHT:
		_paint(node, _mark)
	_refresh_context()


static func _paint(node: Node3D, material: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_overlay = material
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = material


## Peça em que pegar, apagar e copiar valem: a apontada ou, para as sem colisão (papel, letreiro,
## mato), a mais perto do ponto.
func _piece_here() -> Node3D:
	if is_instance_valid(_pointed):
		return _pointed
	return piece_near(_target) if _target_ok else null


func _unhandled_input(event: InputEvent) -> void:
	if not active or InputService.device_of(slot) != InputService.KEYBOARD or InputService.screen_menu_open or _loot_panel.visible \
			or _name_panel.visible or _doc_panel.visible or _window.visible:
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if _target_ok:
					place_at(_target)
			MOUSE_BUTTON_MIDDLE:
				copy_piece(_piece_here())
			MOUSE_BUTTON_WHEEL_UP:
				if event.ctrl_pressed:
					rotate_piece(TURN_FINE)
				elif event.shift_pressed:
					change_lift(LIFT_STEP)
				else:
					select_next(-1)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.ctrl_pressed:
					rotate_piece(-TURN_FINE)
				elif event.shift_pressed:
					change_lift(-LIFT_STEP)
				else:
					select_next(1)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_Q:
				select_next(-1)
			KEY_E:
				select_next(1)
			KEY_R:
				rotate_piece(-TURN_STEP if event.shift_pressed else TURN_STEP)
			KEY_TAB:
				open_catalog()
			KEY_T:
				copy_piece(_piece_here())
			KEY_H:
				_help.visible = not _help.visible
			KEY_Y:
				redo()
			KEY_V:
				next_category(-1 if event.shift_pressed else 1)
			KEY_Z:
				if _carrying:
					cancel_carry()
				elif event.shift_pressed:
					redo()
				else:
					undo()
			KEY_DELETE, KEY_BACKSPACE:
				if _carrying:
					cancel_carry()
				else:
					remove_node(_piece_here())
			KEY_PAGEUP:
				change_lift(LIFT_FINE if event.shift_pressed else LIFT_STEP)
			KEY_PAGEDOWN:
				change_lift(-(LIFT_FINE if event.shift_pressed else LIFT_STEP))
			KEY_HOME:
				change_lift(-_lift)
			KEY_G:
				grab_node(null if _carrying else _piece_here())
			KEY_F:
				# Em cima de área/gatilho de missão: muda o nome; senão, o conteúdo do contêiner.
				var nameable: Node = _nameable_near(_target) if _target_ok else null
				var note: Node = _note_near(_target) if _target_ok else null
				if nameable:
					open_name_editor(nameable)
				elif note:
					open_document_picker(note)
				else:
					open_loot_editor(_container_near(_target) if _target_ok else null)
			_:
				return
		get_viewport().set_input_as_handled()


func _read_pad() -> void:
	var device := InputService.device_of(slot)
	if device < 0 or InputService.screen_menu_open:
		return
	if InputService.raw_just_pressed(slot, InputService.Action.INVENTORY) and not _name_panel.visible \
			and not _doc_panel.visible and not _loot_panel.visible:
		open_catalog()
		return
	if _window.visible:
		if InputService.raw_just_pressed(slot, InputService.Action.DODGE):
			_window.close()
		elif InputService.raw_just_pressed(slot, InputService.Action.ARTIFACT):
			_window.step_category(1)
		elif InputService.raw_just_pressed(slot, InputService.Action.PICKUP):
			_window.step_category(-1)
		return
	if _name_panel.visible:
		return
	if _doc_panel.visible:
		if InputService.raw_just_pressed(slot, InputService.Action.DODGE):
			_close_document_picker()
		elif InputService.raw_just_pressed(slot, InputService.Action.MELEE):
			confirm_document()
		return
	if _loot_panel.visible:
		if InputService.raw_just_pressed(slot, InputService.Action.DODGE):
			close_loot_editor()
		return
	if InputService.raw_just_pressed(slot, InputService.Action.MELEE) and _target_ok:
		place_at(_target)
	if InputService.raw_just_pressed(slot, InputService.Action.POTION):
		rotate_piece(TURN_STEP)
	if InputService.raw_just_pressed(slot, InputService.Action.RANGED):
		copy_piece(_piece_here())
	if InputService.raw_just_pressed(slot, InputService.Action.DODGE):
		if _loot_panel.visible:
			close_loot_editor()
		elif _carrying:
			cancel_carry()
		else:
			undo()
	if InputService.raw_just_pressed(slot, InputService.Action.PICKUP) and not _carrying:
		remove_node(_piece_here())
	if InputService.raw_just_pressed(slot, InputService.Action.ARTIFACT) and not _loot_panel.visible:
		open_loot_editor(_container_near(_target) if _target_ok else null)
	for stick: JoyButton in [JOY_BUTTON_RIGHT_STICK, JOY_BUTTON_LEFT_STICK]:
		var pressed := Input.is_joy_button_pressed(device, stick)
		if pressed and not _pad_was.get(stick, false):
			change_lift(LIFT_STEP if stick == JOY_BUTTON_RIGHT_STICK else -LIFT_STEP)
		_pad_was[stick] = pressed
	for button: JoyButton in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP]:
		var down := Input.is_joy_button_pressed(device, button)
		if down and not _pad_was.get(button, false):
			if button == JOY_BUTTON_DPAD_UP:
				grab_node(null if _carrying else _piece_here())
			elif button == JOY_BUTTON_DPAD_DOWN:
				next_category(1)
			else:
				select_next(-1 if button == JOY_BUTTON_DPAD_LEFT else 1)
		_pad_was[button] = down


## Contêiner do construtor perto do ponto (os do editor de mapa se editam no editor).
func _container_near(point: Vector3) -> Node:
	var best: Node = null
	var best_distance := 2.5
	for container: Node in get_tree().get_nodes_in_group("containers"):
		if String(container.name).begins_with(WorldEdits.ID_PREFIX):
			var distance := Combat.flat((container as Node3D).global_position - point).length()
			if distance < best_distance:
				best = container
				best_distance = distance
	return best


## Abre o painel do conteúdo de um contêiner colocado pelo construtor.
func open_loot_editor(container: Node) -> void:
	if container == null:
		Sound.play("ui_error")
		return
	_loot_target = container
	_loot_lines = []
	for line: ContainerItem in container.contents:
		if line:
			_loot_lines.append([line.item_id, line.count])
	_loot_gold_value = int(container.gold)
	_loot_refill.value = float(container.refill_minutes)
	_loot_items.clear()
	for id: String in ItemDB.ids():
		if id != "gold":
			var index := _loot_items.add_item(ItemDB.display_name({"id": id}))
			_loot_items.set_item_metadata(index, id)
	_refresh_loot()
	_loot_panel.visible = true
	InputService.set_blocked(slot, true)
	_loot_items.grab_focus()
	if _loot_items.item_count > 0:
		_loot_items.select(0)


## Põe mais um do item no contêiner.
func loot_add(item_id: String) -> void:
	for pair: Array in _loot_lines:
		if pair[0] == item_id:
			pair[1] = mini(int(pair[1]) + 1, 99)
			_refresh_loot()
			return
	_loot_lines.append([item_id, 1])
	_refresh_loot()


## Tira um da linha `index` do conteúdo.
func loot_remove(index: int) -> void:
	if index < 0 or index >= _loot_lines.size():
		return
	_loot_lines[index][1] = int(_loot_lines[index][1]) - 1
	if _loot_lines[index][1] <= 0:
		_loot_lines.remove_at(index)
	_refresh_loot()


func loot_gold(delta_gold: int) -> void:
	_loot_gold_value = clampi(_loot_gold_value + delta_gold, 0, 100000)
	_refresh_loot()


## Fecha o painel e grava o conteúdo (na cena do bloco ou no save do mundo).
func close_loot_editor() -> void:
	_loot_panel.visible = false
	if slot >= 0:
		InputService.set_blocked(slot, false)
	if not is_instance_valid(_loot_target):
		return
	var before := entry_of(_loot_target)
	var wanted := {"loot": _loot_lines.duplicate(true), "gold": _loot_gold_value, "refill": _loot_refill.value}
	WorldEdits.apply_loot(_loot_target, wanted)
	_save_changes(_loot_target, before, wanted)
	Sound.play("ui_confirm")


func _refresh_loot() -> void:
	_loot_inside.clear()
	for pair: Array in _loot_lines:
		_loot_inside.add_item(Txt.t("%dx %s") % [pair[1], ItemDB.display_name({"id": pair[0]})])
	_loot_gold.text = Txt.t("Parafusos: %d") % _loot_gold_value


func _build_loot_panel() -> void:
	_loot_panel = PanelContainer.new()
	_loot_panel.add_theme_stylebox_override("panel", UiSkin.panel())
	_loot_panel.visible = false
	_loot_panel.set_anchors_preset(Control.PRESET_CENTER)
	_loot_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_loot_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_hud.add_child(_loot_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_loot_panel.add_child(column)
	column.add_child(UiSkin.label("CONTEÚDO DO CONTÊINER", 20, UiSkin.NEON, "Bold", 3))
	var lists := HBoxContainer.new()
	lists.add_theme_constant_override("separation", 14)
	column.add_child(lists)
	var left := VBoxContainer.new()
	lists.add_child(left)
	left.add_child(UiSkin.label("Itens (clique duplo / A põe)", 15, UiSkin.DIM, "SemiBold", 3))
	_loot_items = ItemList.new()
	_loot_items.custom_minimum_size = Vector2(300, 320)
	_loot_items.item_activated.connect(func(index: int) -> void: loot_add(_loot_items.get_item_metadata(index)))
	left.add_child(_loot_items)
	var right := VBoxContainer.new()
	lists.add_child(right)
	right.add_child(UiSkin.label("Dentro (clique duplo tira um)", 15, UiSkin.DIM, "SemiBold", 3))
	_loot_inside = ItemList.new()
	_loot_inside.custom_minimum_size = Vector2(300, 270)
	_loot_inside.item_activated.connect(loot_remove)
	right.add_child(_loot_inside)
	_loot_gold = UiSkin.label("", 16, UiSkin.AMBER, "Bold", 3)
	right.add_child(_loot_gold)
	var gold_row := HBoxContainer.new()
	right.add_child(gold_row)
	for amount: int in [-50, 50, 500]:
		var button := Button.new()
		button.text = "%+d" % amount
		button.pressed.connect(loot_gold.bind(amount))
		gold_row.add_child(button)
	var refill_row := HBoxContainer.new()
	refill_row.add_theme_constant_override("separation", 8)
	right.add_child(refill_row)
	refill_row.add_child(UiSkin.label("Volta depois de (min, 0 = nunca)", 14, UiSkin.TEXT, "Regular", 2))
	_loot_refill = SpinBox.new()
	_loot_refill.min_value = 0
	_loot_refill.max_value = 10080
	_loot_refill.step = 1
	refill_row.add_child(_loot_refill)
	var done := Button.new()
	done.text = "Pronto (B / Esc)"
	done.pressed.connect(close_loot_editor)
	column.add_child(done)


func _input(event: InputEvent) -> void:
	if _window and _window.visible and event is InputEventKey and event.pressed:
		if _window.handle_key(event as InputEventKey):
			get_viewport().set_input_as_handled()
		return
	if _loot_panel and _loot_panel.visible and event is InputEventKey and event.pressed \
			and event.physical_keycode == KEY_ESCAPE:
		close_loot_editor()
		get_viewport().set_input_as_handled()
	if _name_panel and _name_panel.visible and event is InputEventKey and event.pressed \
			and event.physical_keycode == KEY_ESCAPE:
		_close_name_editor()
		get_viewport().set_input_as_handled()
	if _doc_panel and _doc_panel.visible and event is InputEventKey and event.pressed:
		if event.physical_keycode == KEY_ESCAPE:
			_close_document_picker()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
			confirm_document()
			get_viewport().set_input_as_handled()


func _player_of(p_slot: int) -> Player:
	for player: Player in get_tree().get_nodes_in_group("players"):
		if player.is_local() and player.slot == p_slot:
			return player
	return null


## Fantasma da peça: só o visual, translúcido, sem colisão nem scripts.
func _rebuild_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
	_ghost = Node3D.new()
	_ghost.name = "FantasmaDaPeca"
	add_child(_ghost)
	if is_instance_valid(_carrying):
		for mesh: MeshInstance3D in _carrying.find_children("*", "MeshInstance3D", true, false):
			var piece := MeshInstance3D.new()
			piece.mesh = mesh.mesh
			piece.material_override = _ghost_material
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			piece.transform = Transform3D(Basis.from_scale(_carrying.global_basis.get_scale()), Vector3.UP * _carry_lift) * _relative(_carrying, mesh)
			_ghost.add_child(piece)
		# Peça sem malha (só texto/luz, ex.: letreiro sem placa): uma caixinha marca o lugar.
		if _ghost.get_child_count() == 0:
			var marker := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.6, 0.3, 0.1)
			marker.mesh = box
			marker.material_override = _ghost_material
			marker.position = Vector3.UP * _carry_lift
			_ghost.add_child(marker)
		return
	var entry := current()
	if entry.is_empty():
		return
	var visual := _build_visual(entry, _ghost_material)
	if visual == null:
		return
	for piece: Node in visual.get_children():
		piece.reparent(_ghost, false)
	visual.free()
	# Peça montada por código (gatilho e área de missão, letreiro...): uma caixinha marca o lugar.
	if _ghost.get_child_count() == 0:
		var marker := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.6, 0.3, 0.6)
		marker.mesh = box
		marker.material_override = _ghost_material
		marker.position.y = 0.15
		_ghost.add_child(marker)


## Só as malhas de uma peça do catálogo, sem colisão nem scripts. `material` null: as cores dela.
static func _build_visual(entry: Dictionary, material: Material) -> Node3D:
	var source: Node
	if entry.get("raw", false):
		source = PropBuilder.preview_from_model(String(entry.path))
	else:
		var scene := load(String(entry.path)) as PackedScene
		source = scene.instantiate() if scene else null
	if source == null:
		return null
	# Peças que se montam por código (porta...): monta o visual para o fantasma.
	if source.has_method("ghost_build"):
		source.ghost_build()
	var model: Variant = source.get("model")
	if source is LootContainer and model is PackedScene:
		var inside := (model as PackedScene).instantiate() as Node3D
		inside.scale = Vector3.ONE * float(source.get("model_scale"))
		source.add_child(inside)
	var visual := Node3D.new()
	for mesh: MeshInstance3D in source.find_children("*", "MeshInstance3D", true, false):
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		copy.material_override = material if material else mesh.material_override
		if material == null and mesh.mesh:
			for i in mesh.get_surface_override_material_count():
				copy.set_surface_override_material(i, mesh.get_surface_override_material(i))
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.transform = _relative(source, mesh)
		visual.add_child(copy)
	source.free()
	return visual


static func _relative(root: Node, node: Node3D) -> Transform3D:
	var xform := Transform3D.IDENTITY
	var current_node: Node = node
	while current_node and current_node != root:
		if current_node is Node3D:
			xform = (current_node as Node3D).transform * xform
		current_node = current_node.get_parent()
	return xform


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 5
	_hud.visible = false
	add_child(_hud)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiSkin.panel())
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -150
	_hud.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	_photo = TextureRect.new()
	_photo.custom_minimum_size = Vector2(100, 100)
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_photo)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	row.add_child(column)
	_title = UiSkin.label("MODO CONSTRUTOR", 18, UiSkin.NEON, "Bold", 3)
	column.add_child(_title)
	_piece = UiSkin.label("", 28, UiSkin.TEXT, "Bold", 4)
	column.add_child(_piece)
	_hint = UiSkin.label("", 18, UiSkin.DIM, "Regular", 3)
	column.add_child(_hint)
	# O que está embaixo da mira, e o que acabou de ser salvo: no alto do painel, sem empurrar nada.
	_context = _floating_label(UiSkin.AMBER, -34.0)
	_status = _floating_label(UiSkin.SAFE, -60.0)
	_build_help()
	_window = Catalog.new()
	_window.build_visual = func(entry: Dictionary) -> Node3D: return _build_visual(entry, null)
	_window.picked.connect(_on_catalog_picked)
	_window.photo_ready.connect(func(path: String) -> void:
		if path == current().get("path", ""):
			_refresh_hud())
	_window.closed.connect(func() -> void:
		if slot >= 0:
			InputService.set_blocked(slot, false))
	_hud.add_child(_window)
	_build_loot_panel()
	_build_name_panel()
	_build_document_panel()


## Linha solta em cima da barra do construtor.
func _floating_label(color: Color, above: float) -> Label:
	var label := UiSkin.label("", 21, color, "SemiBold", 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_bottom = -150.0 - 124.0 + above + 26.0
	label.offset_top = label.offset_bottom - 26.0
	_hud.add_child(label)
	return label


## Aviso curto em cima da barra (salvou, desfez...).
func _say(text: String) -> void:
	_status.text = text
	_status_left = 3.0


func _refresh_context() -> void:
	if not is_instance_valid(_pointed):
		_context.text = ""
		return
	var actions := InputService.prompt("▲ pega · RT copia · LB apaga", "G pega · T copia · Delete apaga", slot)
	if _is_builder_piece(_pointed) and _pointed is LootContainer:
		actions += InputService.prompt(" · RB conteúdo", " · F conteúdo", slot)
	_context.text = "%s   %s" % [name_of(_pointed), actions]


const SHORTCUTS := [
	["Tab", "catálogo com fotos e busca"], ["Clique", "coloca a peça"], ["T ou botão do meio", "copia a peça apontada"],
	["G", "pega a peça apontada para mudar de lugar"], ["Delete", "apaga a peça apontada"], ["Z", "desfaz"], ["Y ou Shift+Z", "refaz"],
	["R / Shift+R", "gira 45°"], ["Ctrl+rodinha", "gira de 15 em 15°"], ["PgUp / PgDn", "sobe e desce (Shift: fino)"], ["Home", "volta ao chão"],
	["Q / E ou rodinha", "troca a peça"], ["V / Shift+V", "troca a categoria"], ["F", "conteúdo do baú, nome da área, documento"],
	["H", "mostra e esconde esta lista"], ["Enter, " + COMMAND, "sai do construtor"],
]


func _build_help() -> void:
	_help = PanelContainer.new()
	_help.add_theme_stylebox_override("panel", UiSkin.panel())
	_help.visible = false
	_help.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_help.grow_vertical = Control.GROW_DIRECTION_BOTH
	_help.offset_left = 24
	_hud.add_child(_help)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 3)
	_help.add_child(grid)
	for line: Array in SHORTCUTS:
		grid.add_child(UiSkin.label(Txt.t(line[0]), 18, UiSkin.AMBER, "SemiBold", 2))
		grid.add_child(UiSkin.label(Txt.t(line[1]), 18, UiSkin.TEXT, "Regular", 2))


func _refresh_hud() -> void:
	var entry := current()
	if entry.is_empty():
		_piece.text = "Nenhuma peça em world/prefabs"
		return
	var kind_text: String = {"fixo": "fixo (cai até o chão)", "conteiner": "contêiner", "fisico": "físico (cai e rola)", "atravessavel": "enfeite", "estrutura": "estrutura (encaixa)"}.get(entry.kind, "peça pronta")
	if entry.get("raw", false):
		kind_text = "do pack (vira peça fixa ao carimbar)"
	var same := _in_category(current_category())
	var at := same.find(_index)
	var names := PropBuilder.categories(_catalog)
	_piece.text = Catalog.title(String(entry.name))
	_photo.texture = Catalog.photo(String(entry.path))
	_photo.visible = _photo.texture != null
	_title.text = Txt.t("MODO CONSTRUTOR · %s (%d/%d) · peça %d/%d · %s") % [Catalog.category_title(current_category()).to_upper(),
			names.find(current_category()) + 1, names.size(), at + 1, same.size(), kind_text]
	if is_instance_valid(_carrying):
		_title.text = Txt.t("MODO CONSTRUTOR · MUDANDO DE LUGAR")
		_piece.text = name_of(_carrying)
		_hint.text = InputService.prompt("X larga aqui · Y gira · ▲ ou B desiste", "Clique larga aqui · R gira · G ou Delete desiste", slot)
		return
	_hint.text = InputService.prompt(Txt.t("Back catálogo · X coloca · ◀ ▶ troca · ▼ categoria · Y gira · R3/L3 altura · B desfaz · %s no chat sai") % COMMAND,
			Txt.t("Tab catálogo · Clique coloca · R gira · PgUp/PgDn altura · Z desfaz · H todos os atalhos"), slot)
	if absf(_lift) > 0.001:
		_title.text += Txt.t(" · altura %+.2f m") % _lift
