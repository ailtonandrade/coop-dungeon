extends CanvasLayer
## HUD: um cartão por vaga da sala (P1 a P4) com retrato, vida, atalhos e parafusos,
## a faixa da região, o minimapa no canto superior direito, a situação da conexão e o menu
## de pausa (Esc, Start ou Back) com os controles.
## No online o jogo não pausa de verdade: o menu só cobre a tela.
## O visual vem do tema do projeto e do UiSkin (ui/skin/).

const CONTROLS := [
	["Mirar", "analógico direito", "mouse (segurando o clique)"],
	["Câmera atrás: girar", "analógico direito", "mouse"],
	["Atacar", "X (segure = combo)", "clique esquerdo / J"],
	["Atirar", "RT", "clique direito / K"],
	["Pular / escalar", "A", "Espaço"],
	["Andar", "analógico pouco inclinado", "Ctrl (alterna)"],
	["Correr", "L3 (até soltar o analógico)", "Shift (segure)"],
	["Câmera atrás do herói", "R3", "—"],
	["Rolar", "B", "C"],
	["Poção", "Y", "E"],
	["Granada", "RB", "Q"],
	["Construir (abrigo)", "segure LB + RB", "/construir no chat"],
	["Mapa", "direcional ◀", "M"],
	["Pegar / falar", "LB", "F"],
	["Inventário", "Back", "I"],
	["Menu", "Start", "Esc"],
	["Chat", "direcional ↓ (rápidas)", "Enter"],
	["Falar (voz)", "direcional ↑ (se ligado)", "V"],
]

var _root: Control
var _cards: Array[PlayerCard] = []
var _card_row: HBoxContainer
var _wave_label: Label
var _net_label: Label
var _net_chip: PanelContainer
var _menu_hint: Label
var _pause: Control
var _pause_info: Label
var _resume_button: Button
var _copy_button: Button
var _password_row: Control
var _loot_button: Button
const TabPages := preload("res://ui/tab_pages.gd")
var _pause_pages: TabPages
var _shown_internet_state := -1

var _inventories := {}  # slot local -> InventoryPanel
var _services := {}  # slot local -> ServicePanel
var _selects := {}  # slot local -> CharacterSelect (escolhendo personagem antes de entrar)
var _banner: RegionBanner
var _chat: ChatBox
var _dpad_was := {}  # slot -> direcional para baixo apertado no quadro anterior
var _region: RegionDef


func _ready() -> void:
	add_to_group("hud")
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_bottom = -12
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(row)
	_card_row = row
	for index in GameConfig.MAX_PLAYERS:
		var card := PlayerCard.new()
		card.index = index
		row.add_child(card)
		_cards.append(card)

	_wave_label = UiSkin.title("", 34, UiSkin.AMBER)
	_wave_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_wave_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_label.offset_top = 24
	_root.add_child(_wave_label)

	# Nome da região ao entrar nela (some sozinho).
	_banner = RegionBanner.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_left = -RegionBanner.WIDTH / 2.0
	_banner.offset_right = RegionBanner.WIDTH / 2.0
	_banner.offset_top = 70
	_banner.offset_bottom = 180
	_root.add_child(_banner)

	var hint := PanelContainer.new()
	hint.add_theme_stylebox_override("panel", UiSkin.chip())
	hint.position = Vector2(20, 18)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_hint = UiSkin.label("START / ESC  ·  menu e controles", 15, UiSkin.TEXT, "SemiBold", 4)
	hint.add_child(_menu_hint)
	_root.add_child(hint)

	# Mira no meio da tela (só na câmera atrás do herói).
	_root.add_child(Crosshair.new())

	# questLog: missões em andamento, embaixo da dica do menu.
	var quest_log := QuestLog.new()
	quest_log.position = Vector2(20, 64)
	quest_log.custom_minimum_size = Vector2(300, 0)
	_root.add_child(quest_log)
	_root.add_child(QuestBanner.new())

	var minimap := Minimap.new()
	minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -24 - Minimap.SIZE
	minimap.offset_right = -24
	minimap.offset_top = 24
	minimap.offset_bottom = 24 + Minimap.SIZE
	_root.add_child(minimap)

	# Materiais de construção, ao lado (à esquerda) do minimapa.
	var materials := MaterialsBadge.new()
	materials.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	materials.offset_right = -24 - Minimap.SIZE - 10
	materials.offset_top = 24
	_root.add_child(materials)
	# Relógio do mundo, embaixo do minimapa: ícone de sol/lua e a hora.
	var clock := ClockBadge.new()
	clock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	clock.offset_left = -24 - Minimap.SIZE
	clock.offset_right = -24
	clock.offset_top = 24 + Minimap.SIZE + 4
	_root.add_child(clock)

	_net_chip = PanelContainer.new()
	_net_chip.add_theme_stylebox_override("panel", UiSkin.chip())
	_net_chip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_net_chip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_net_chip.offset_top = 24 + Minimap.SIZE + 36
	_net_chip.offset_right = -24
	_net_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_net_label = UiSkin.label("", 15, Color(0.75, 0.95, 1.0), "SemiBold", 4)
	_net_chip.add_child(_net_label)
	_root.add_child(_net_chip)

	_chat = ChatBox.new()
	_chat.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_chat.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_chat.offset_left = 20
	_chat.offset_bottom = -(PlayerCard.SIZE.y + 40)
	_root.add_child(_chat)

	_build_pause_menu()


func _process(_delta: float) -> void:
	# "START / ESC": só Esc no teclado, só Start no controle; os dois com teclado e controle no sofá.
	if _menu_hint:
		_menu_hint.text = Txt.t("START / ESC  ·  menu e controles").replace("START / ESC", InputService.hint(InputService.Action.PAUSE).to_upper())
	if _pause.visible and NetService.internet and NetService.internet.state != _shown_internet_state:
		_shown_internet_state = NetService.internet.state
		_update_pause_info()
	var players := {}
	for player: Player in get_tree().get_nodes_in_group("players"):
		players[player.index] = player
	var free_local := InputService.active_slots().size() < GameConfig.MAX_PLAYERS
	for card in _cards:
		card.player = players.get(card.index)
		# Vagas livres ("aperte START") só aparecem com o menu de pausa aberto.
		card.invite = _pause.visible and free_local and NetService.player_count() < GameConfig.MAX_PLAYERS

	var spawner := get_tree().get_first_node_in_group("wave_spawner")
	if spawner and spawner.wave > 0:
		_wave_label.text = Txt.t("Onda %d  ·  inimigos: %d") % [spawner.wave, spawner.alive_count()]
	else:
		_wave_label.text = ""
	_fit_cards()
	_net_label.text = _connection_text()
	_net_chip.visible = not _net_label.text.is_empty()
	_update_region()
	_process_inventory_layout()


func _physics_process(delta: float) -> void:
	_check_quick_chat()
	_check_build_hold(delta)
	_check_world_map()
	for slot in InputService.active_slots():
		if _chat.is_open():
			continue
		if InputService.raw_just_pressed(slot, InputService.Action.INVENTORY) and not _services.has(slot) and not _editing_on_pad(slot):
			_toggle_inventory(slot)
		elif InputService.just_pressed(slot, InputService.Action.PICKUP):
			_try_open_service(slot)
	for slot: int in _inventories.keys():
		if not InputService.is_active(slot):
			_close_inventory(slot)
	for slot: int in _services.keys():
		if not InputService.is_active(slot):
			_close_service(slot)
	for slot: int in _selects.keys():
		if not InputService.is_active(slot):
			_close_select(slot)
	for slot in InputService.active_slots():
		# Com o menu aberto os comandos de jogo estão bloqueados, então o Start que fecha é lido direto.
		var pressed := InputService.raw_just_pressed(slot, InputService.Action.PAUSE) if _pause.visible \
				else InputService.just_pressed(slot, InputService.Action.PAUSE)
		if pressed:
			_toggle_pause()
			return


## Modo de construção da base (BaseBuildMode), um por vaga desta máquina.
var _builds := {}  # slot -> BaseBuildMode
## Controle: segurar LB + RB por BUILD_HOLD segundos liga/desliga a construção.
const BUILD_HOLD := 1.5
var _build_hold := {}  # slot -> segundos segurando
var _hold_label: Label


func toggle_base_build(slot: int) -> void:
	if _builds.has(slot) and is_instance_valid(_builds[slot]):
		(_builds[slot] as BaseBuildMode).close()
		_builds.erase(slot)
		Chat.local_note(Txt.t("Modo de construção desligado."))
		return
	var player := _local_player(slot)
	if player == null or player.building or player.is_downed():
		return
	var mode := BaseBuildMode.new()
	add_child(mode)
	mode.open_for(player)
	mode.tree_exited.connect(func() -> void: _builds.erase(slot))
	_builds[slot] = mode


func is_base_building(slot: int) -> bool:
	return _builds.has(slot) and is_instance_valid(_builds[slot])


func _check_build_hold(delta: float) -> void:
	var showing := ""
	for slot in InputService.active_slots():
		var pad := InputService.device_of(slot) >= 0
		var held := pad and InputService.raw_pressed(slot, InputService.Action.SPRINT) \
				and InputService.raw_pressed(slot, InputService.Action.ARTIFACT) and not _pause.visible and not _chat.is_open()
		if not held:
			_build_hold[slot] = 0.0
			continue
		if float(_build_hold.get(slot, 0.0)) < 0.0:
			continue  # já trocou; espera soltar
		_build_hold[slot] = float(_build_hold.get(slot, 0.0)) + delta
		var ratio := float(_build_hold[slot]) / BUILD_HOLD
		showing = InputService.pad_text(Txt.t("Construção: segure LB + RB  %d%%") if not is_base_building(slot) \
				else Txt.t("Sair da construção: segure LB + RB  %d%%"), InputService.prompt_style(slot)) % roundi(minf(ratio, 1.0) * 100.0)
		if ratio >= 1.0:
			_build_hold[slot] = -1.0
			toggle_base_build(slot)
	if _hold_label == null:
		_hold_label = UiSkin.label("", 16, UiSkin.NEON, "Bold", 3)
		_hold_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		_hold_label.position.y -= 190
		_hold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_root.add_child(_hold_label)
	_hold_label.text = showing
	_hold_label.visible = not showing.is_empty()


## Mapa completo (M no teclado, direcional ◀ no controle).
var _world_map: WorldMapPanel
var _map_keys_was := {}


## No editor de mapa (/editar), o Back e o ◀ do controle são do catálogo de peças.
func _editing_on_pad(slot: int) -> bool:
	var player := _local_player(slot)
	return player != null and player.building and InputService.device_of(slot) != InputService.KEYBOARD


func _check_world_map() -> void:
	for slot in InputService.active_slots():
		var device := InputService.device_of(slot)
		var down := (Input.is_physical_key_pressed(KEY_M) and not InputService.typing()) if device == InputService.KEYBOARD \
				else Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT)
		var once: bool = down and not _map_keys_was.get(slot, false)
		_map_keys_was[slot] = down
		if not once or _pause.visible or _chat.is_open() or is_base_building(slot):
			continue
		if _editing_on_pad(slot):
			continue
		if _world_map and is_instance_valid(_world_map):
			_world_map.close()
			_world_map = null
		elif not InputService.is_blocked(slot):
			_world_map = WorldMapPanel.new()
			_root.add_child(_world_map)
			_world_map.open_for(slot)


## Direcional para baixo (controle) abre as mensagens rápidas, fora de menus e da pausa.
func _check_quick_chat() -> void:
	for slot in InputService.active_slots():
		var down := InputService.dpad_down(slot)
		var player := _local_player(slot)
		# No editor de mapa (/editar), o ▼ troca a categoria das peças.
		if down and not _dpad_was.get(slot, false) and not _pause.visible and not _chat.is_open() \
				and not InputService.is_blocked(slot) and player != null and not player.building:
			_chat.open_quick(slot)
		_dpad_was[slot] = down


func _input(event: InputEvent) -> void:
	# Na pausa, Espaço de um teclado que ainda não entrou é "segurar para entrar", não clique no
	# botão em foco.
	if _pause.visible and event is InputEventKey and event.physical_keycode == KEY_SPACE \
			and not InputService.active_slots().any(func(slot: int) -> bool: return InputService.device_of(slot) == InputService.KEYBOARD):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	# B no controle fecha a pausa (o Esc já fecha pelo comando de menu).
	if _pause.visible and event is InputEventAction and event.is_action_pressed("ui_cancel"):
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	# Enter: o jogador do teclado abre o chat para digitar.
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ENTER \
			and not _pause.visible and not _chat.is_open():
		for slot in InputService.active_slots():
			if InputService.device_of(slot) == InputService.KEYBOARD and not InputService.is_blocked(slot) and _local_player(slot):
				_chat.open_typing(slot)
				get_viewport().set_input_as_handled()
				return
	# Esc abre o menu mesmo sem ninguém no jogo ainda.
	var escape: bool = event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_ESCAPE and not InputService.active_slots().size()
	if escape:
		_toggle_pause()


## Interface grande (configurações) ou tela estreita: os 4 cartões encolhem para caber.
func _fit_cards() -> void:
	var view := get_viewport().get_visible_rect().size
	var needed := _card_row.get_combined_minimum_size().x
	var fit := minf(1.0, (view.x - 24.0) / maxf(needed, 1.0))
	_card_row.pivot_offset = Vector2(_card_row.size.x / 2.0, _card_row.size.y)
	_card_row.scale = Vector2(fit, fit)


## Mostra o nome da região quando o primeiro jogador desta tela entra numa nova.
func _update_region() -> void:
	var streamer := WorldStreamer.of(self)
	if streamer == null:
		return
	var player: Player = null
	for candidate: Player in get_tree().get_nodes_in_group("players"):
		if candidate.is_local() and (player == null or candidate.index < player.index):
			player = candidate
	if player == null:
		return
	var region := streamer.region_at(player.global_position)
	if region == null or region == _region:
		return
	_region = region
	_banner.show_region(region)
	# Fato automático de região: "visitou_<id da região>" (ex.: visitou_colinas), para missões e
	# falas que dependem de o grupo já ter ido lá.
	if not region.id.is_empty():
		Lore.learn(["visitou_%s" % region.id])

## Controle que acabou de entrar: escolhe o personagem antes de nascer.
func open_character_select(slot: int) -> void:
	if _selects.has(slot):
		return
	# Entrou segurando Y na pausa: a pausa fecha e a escolha aparece.
	if _pause.visible:
		_toggle_pause()
	var panel := CharacterSelect.new()
	_root.add_child(panel)
	panel.open_for(slot, _characters_in_use)
	panel.finished.connect(func(character_id: String) -> void:
		_close_select(slot)
		NetService.request_player(slot, character_id))
	panel.cancelled.connect(func() -> void:
		_close_select(slot)
		InputService.leave(slot))
	_selects[slot] = panel


## Personagens desta máquina que já estão em jogo (cada um só entra uma vez).
func _characters_in_use() -> Array:
	var manager := get_tree().get_first_node_in_group("player_manager")
	return manager.local_characters() if manager else []


func _close_select(slot: int) -> void:
	if _selects.has(slot):
		_selects[slot].queue_free()
		_selects.erase(slot)


## Abre o inventário do jogador local `slot` acima do cartão dele, ou fecha se já está aberto.
func _toggle_inventory(slot: int) -> void:
	if _inventories.has(slot):
		_close_inventory(slot)
		return
	var player: Player = null
	for candidate: Player in get_tree().get_nodes_in_group("players"):
		if candidate.is_local() and candidate.slot == slot:
			player = candidate
	if player == null:
		return
	_open_panel(slot, InventoryPanel.new(), player)


## Abre no lugar do inventário um painel do jogador (inventário, chip pirata, habilidades,
## conhecimento ou missões);
## RB/Q passa para o próximo.
func _open_panel(slot: int, panel: Control, player: Player) -> void:
	_root.add_child(panel)
	panel.open_for(player)
	panel.close_requested.connect(_close_inventory.bind(slot))
	panel.switch_requested.connect(_switch_panel.bind(slot))
	if panel is InventoryPanel:
		panel.use_requested.connect(_use_item.bind(slot))
	_inventories[slot] = panel


## Y / E num item de ler ou usar: o host conta para missões (e gasta, se for o caso); se é de
## ler, fecha o inventário e abre a leitura (o grupo passa a saber os fatos do documento).
func _use_item(path: Array, slot: int) -> void:
	var panel: Control = _inventories.get(slot)
	if panel == null or not is_instance_valid(panel.player):
		return
	var player: Player = panel.player
	var item: Variant = player.inventory.get_item(path)
	if not ItemDB.is_usable(item):
		return
	player.request_inventory("use", [path])
	var doc := Lore.document(ItemDB.document_of(item))
	if doc == null:
		Sound.play("ui_confirm")
		return
	panel.keep_blocked = true
	_close_inventory(slot)
	var reader := LoreReader.new()
	_root.add_child(reader)
	reader.open_for(slot, doc, false, player.display_name)
	reader.close_requested.connect(_close_service.bind(slot))
	_services[slot] = reader
	Lore.learn(doc.facts(), "documento|" + doc.title)


func _switch_panel(slot: int) -> void:
	var current: Control = _inventories.get(slot)
	if current == null or not is_instance_valid(current.player):
		return
	var player: Player = current.player
	current.keep_blocked = true
	current.queue_free()
	_inventories.erase(slot)
	# Roda: Inventário -> Chip pirata -> Habilidades -> Conhecimento -> Missões -> Inventário.
	var next: Control = InventoryPanel.new()
	if current is InventoryPanel:
		next = ChipPanel.new()
	elif current is ChipPanel:
		next = SkillsPanel.new()
	elif current is SkillsPanel:
		next = KnowledgePanel.new()
	elif current is KnowledgePanel:
		next = QuestsPanel.new()
	_open_panel(slot, next, player)


func _close_inventory(slot: int) -> void:
	if _inventories.has(slot):
		_inventories[slot].queue_free()
		_inventories.erase(slot)


## Perto de um documento da história, o botão de pegar abre a leitura (e o grupo passa a saber
## o que ele conta); perto de um NPC, abre a tela do serviço dele para esse jogador.
func _try_open_service(slot: int) -> void:
	var player := _local_player(slot)
	if player == null or _inventories.has(slot) or _services.has(slot) or player.building:
		return
	# Porta / tampa de esgoto: livre abre; código ou invasão abre o terminal.
	var door := Door.nearest(get_tree(), player.global_position)
	if door:
		if door.needs_terminal():
			var door_lock := LockPanel.new()
			_root.add_child(door_lock)
			door_lock.open_for(slot, door)
			door_lock.close_requested.connect(_close_service.bind(slot))
			_services[slot] = door_lock
		else:
			door.use(player)
		return
	# Gatilho de missão (alavanca, terminal, caixa, ponto escondido).
	var trigger := QuestTrigger.nearest(get_tree(), player.global_position)
	if trigger:
		trigger.use(player)
		return
	# Terminal de portão trancado (código ou invasão).
	var gate := LoreGate.nearest_terminal(get_tree(), player.global_position)
	if gate:
		var lock := LockPanel.new()
		_root.add_child(lock)
		lock.open_for(slot, gate)
		lock.close_requested.connect(_close_service.bind(slot))
		_services[slot] = lock
		return
	var note := LoreNote.nearest(get_tree(), player.global_position)
	if note and note.document():
		var reader := LoreReader.new()
		_root.add_child(reader)
		reader.open_for(slot, note.document(), note.look == "terminal")
		reader.close_requested.connect(_close_service.bind(slot))
		_services[slot] = reader
		Lore.learn(note.document().facts(), "documento|" + note.document().title)
		Quests.read(note.document_id, player)
		return
	var npc := WorldNpc.nearest(get_tree(), player.global_position)
	if npc == null:
		return
	# Baú do abrigo: abre direto o cofre (sem conversa).
	if npc.has_meta("base_chest"):
		var chest := ServicePanel.new()
		_root.add_child(chest)
		chest.open_for(player, npc)
		chest.close_requested.connect(_close_service.bind(slot))
		_services[slot] = chest
		return
	# Conversa primeiro (estilo Tibia); o serviço abre por um botão dela.
	var talk := DialoguePanel.new()
	_root.add_child(talk)
	talk.open_for(player, npc)
	talk.close_requested.connect(_close_service.bind(slot))
	talk.service_requested.connect(_open_npc_service.bind(slot, talk))
	_services[slot] = talk


## Abre a loja/cofre/oficina do NPC por cima da conversa; fechar volta para a conversa.
func _open_npc_service(slot: int, talk: DialoguePanel) -> void:
	var player := _local_player(slot)
	if player == null or not is_instance_valid(talk):
		return
	var panel := ServicePanel.new()
	_root.add_child(panel)
	panel.open_for(player, talk.npc)
	talk.visible = false
	_services[slot] = panel
	panel.close_requested.connect(func() -> void:
		panel.queue_free()
		if is_instance_valid(talk):
			talk.visible = true
			_services[slot] = talk
			InputService.set_blocked(slot, true)
			talk._refresh_topics()
		else:
			_services.erase(slot))


func _close_service(slot: int) -> void:
	if _services.has(slot):
		var panel: Node = _services[slot]
		# Fechando a loja aberta por cima da conversa, a conversa (escondida) sai junto.
		for other in _root.get_children():
			if other is DialoguePanel and not other.visible and other.player == panel.get("player"):
				other.queue_free()
		panel.queue_free()
		_services.erase(slot)


func _local_player(slot: int) -> Player:
	for candidate: Player in get_tree().get_nodes_in_group("players"):
		if candidate.is_local() and candidate.slot == slot:
			return candidate
	return null


func _process_inventory_layout() -> void:
	# Cada painel (inventário ou serviço) fica acima do cartão do dono: a tela é dividida
	# em 4 colunas, P1 a P4.
	var view := get_viewport().get_visible_rect().size
	var column := view.x / GameConfig.MAX_PLAYERS
	for panel: Control in _inventories.values() + _services.values():
		# A leitura de documentos fica no meio da tela, não acima do cartão.
		if panel is LoreReader or panel is LockPanel:
			panel.position = ((view - panel.size) / 2.0).max(Vector2(8, 8))
			continue
		if not is_instance_valid(panel.player):
			continue
		var x := clampf(panel.player.index * column + (column - panel.size.x) / 2.0, 8.0, view.x - panel.size.x - 8.0)
		panel.position = Vector2(x, view.y - PlayerCard.SIZE.y - 24.0 - panel.size.y)
	# Escolha de personagem: na coluna da vaga, no meio da altura da tela.
	# Sozinho, em tamanho normal; com mais gente escolhendo, cada um cabe na sua coluna.
	var crowded := _selects.size() > 1
	for slot: int in _selects:
		var select: Control = _selects[slot]
		var fit := minf(1.0, (column - 12.0) / maxf(select.size.x, 1.0)) if crowded else 1.0
		select.scale = Vector2(fit, fit)
		var width := select.size.x * fit
		var sx := clampf(slot * column + (column - width) / 2.0, 8.0, view.x - width - 8.0)
		select.position = Vector2(sx, (view.y - select.size.y * fit) / 2.0 - 40.0)


func _connection_text() -> String:
	var world_name: String = NetService.world.get("name", "")
	match NetService.mode:
		NetService.Mode.HOST:
			var addresses := NetService.local_addresses()
			var ip := addresses[0] if not addresses.is_empty() else "?"
			var internet := NetService.internet
			var reach := Txt.t("rede local: IP %s") % ip
			if internet and not internet.code.is_empty():
				reach = Txt.t("código %s") % internet.code
			elif internet and internet.state == InternetAccess.State.CHECKING:
				reach = "abrindo para a internet..."
			return Txt.t("%s · online (host) · %s · %d/%d") % [world_name, reach, NetService.player_count(), GameConfig.MAX_PLAYERS]
		NetService.Mode.CLIENT:
			return Txt.t("%s · online · %d/%d") % [world_name, NetService.player_count(), GameConfig.MAX_PLAYERS]
	return Txt.t("%s · offline") % world_name if world_name else ""


func _build_pause_menu() -> void:
	_pause = Control.new()
	_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.visible = false
	_root.add_child(_pause)
	var shade := ColorRect.new()
	shade.color = Color(0.01, 0.01, 0.02, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(shade)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_pause.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(900, 0)
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var title := UiSkin.title("PAUSA", 44, UiSkin.AMBER)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	# Abas: Jogo, Configurações, Voz, Controles (LB/RB, Q/E ou clique trocam).
	_pause_pages = TabPages.new()
	column.add_child(_pause_pages)
	var pages := {}

	var game := VBoxContainer.new()
	game.add_theme_constant_override("separation", 12)
	_pause_info = UiSkin.label("", 17, Color(0.8, 0.92, 1.0), "Regular", 4)
	_pause_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	game.add_child(_pause_info)
	_resume_button = _make_button(game, "Continuar", _toggle_pause)
	_copy_button = _make_button(game, "", func() -> void:
		if NetService.internet:
			DisplayServer.clipboard_set(NetService.internet.code)
			_copy_button.text = Txt.t("Copiado! Mande para o amigo: %s") % NetService.internet.code)
	_copy_button.visible = false
	_password_row = _build_password_row(game)
	_loot_button = _make_button(game, "", func() -> void:
		var order: Array = Loot.GENEROSITY_ORDER
		var now := String(NetService.world.get("loot", "normal"))
		NetService.set_loot_generosity(order[(order.find(now) + 1) % order.size()])
		_update_pause_info())
	_make_button(game, "Sair para o menu", func() -> void: NetService.leave_session())
	pages["Jogo"] = game

	pages["Configurações"] = SettingsPanel.new()
	var voice := VoicePanel.new()
	voice.show_people = true
	pages["Voz"] = voice

	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 4)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 4)
	controls.add_child(grid)
	for header: String in ["", "Controle", "Teclado e mouse"]:
		grid.add_child(UiSkin.label(header, 14, UiSkin.DIM, "Bold", 3))
	for entry: Array in CONTROLS:
		grid.add_child(UiSkin.label(entry[0], 16, UiSkin.TEXT, "SemiBold", 3))
		# Coluna do controle com os botões do último controle usado (Xbox ou PlayStation).
		var pad := UiSkin.prompt(entry[1], "", 16, UiSkin.AMBER, "Bold", 3)
		pad.set("pad_only", true)
		pad.call("refresh")
		grid.add_child(pad)
		grid.add_child(UiSkin.label(entry[2], 16, Color(0.75, 0.9, 1.0), "Regular", 3))
	pages["Controles"] = controls

	for page_name: String in pages:
		_pause_pages.add_page(page_name, pages[page_name])
	InputService.menu_focus_wanted.connect(func() -> void:
		if _pause.visible:
			_pause_pages.focus_page())
	var hint := UiSkin.prompt("Direcional anda · A escolhe · ◀ ▶ muda a opção · B volta", "Setas andam · Enter escolhe · ◀ ▶ muda a opção · Esc volta", 14, UiSkin.DIM, "Regular", 3)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(hint)


## Host: senha do mundo (vazia = sem senha). Vale para quem entrar pela rede local ou internet.
func _build_password_row(parent: Control) -> Control:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var edit := LineEdit.new()
	edit.placeholder_text = "Senha do mundo (vazio = sem senha)"
	edit.secret = true
	edit.custom_minimum_size = Vector2(0, 46)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(edit)
	var save := _make_button(row, "Salvar senha", func() -> void:
		NetService.set_world_password(edit.text)
		edit.text = ""
		_update_pause_info())
	save.custom_minimum_size = Vector2(170, 46)
	return row


func _toggle_pause() -> void:
	_pause.visible = not _pause.visible
	InputService.screen_menu_open = _pause.visible
	# Na pausa, um controle novo pode entrar no sofá segurando Y (Espaço no teclado).
	InputService.couch_join_open = _pause.visible
	if not _pause.visible:
		return
	# Por cima de tudo (escolha de personagem, inventários); o chat fecha.
	_root.move_child(_pause, -1)
	if _pause.visible and _chat.is_open():
		_chat.close()
	_pause_pages.show_page("Jogo", false)
	_update_pause_info()
	_resume_button.grab_focus()


func _update_pause_info() -> void:
	var lines := PackedStringArray([_connection_text()])
	var internet := NetService.internet
	if NetService.mode == NetService.Mode.HOST:
		lines.append("Amigos na mesma rede veem este mundo em \"Buscar mundos\".")
		if internet:
			lines.append(internet.describe())
	_password_row.visible = NetService.mode == NetService.Mode.HOST
	# Quem manda no mundo (host, ou o sofá offline) escolhe a generosidade do loot.
	_loot_button.visible = NetService.mode != NetService.Mode.CLIENT
	_loot_button.text = Txt.t("Loot: %s (criaturas e baús)") % Txt.t(Loot.GENEROSITY.get(String(NetService.world.get("loot", "normal")), Loot.GENEROSITY.normal).name)
	if NetService.mode == NetService.Mode.HOST:
		lines.append(Txt.t("Mundo com senha.") if NetService.has_password() else Txt.t("Mundo sem senha: quem tiver o código ou o IP entra."))
	_pause_info.text = "\n".join(lines)
	_copy_button.visible = internet != null and not internet.code.is_empty()
	if _copy_button.visible:
		_copy_button.text = Txt.t("Copiar código do mundo (%s)") % internet.code


func _make_button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 50)
	button.add_theme_font_size_override("font_size", 21)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
