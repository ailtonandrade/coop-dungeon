extends Node
## Sessão de jogo: offline, host ou cliente.
## - Offline e host rodam a simulação de verdade (inimigos, dano, loot).
## - O cliente manda os comandos dos seus jogadores locais e mostra o que o host replica.
## Sofá e online somam: cada máquina tem de 1 a 4 jogadores, a sala inteira até 4.
##
## Entrada de um cliente: conecta -> "olá" (versão e nome) -> host responde com o mundo
## (ou recusa: cheio, versão diferente) -> cliente carrega a fase -> avisa "pronto" ->
## host manda tudo que já existe e passa a mandar o estado ~30 vezes por segundo.

signal status_changed(text: String)
signal peer_ready(peer_id: int)
## Convidado: chegou a hora do mundo mandada pelo host (DayNight acerta o relógio).
signal clock_received(hour: float)
## Convidado: o host mudou o clima (chuva 0..1).
signal weather_received(rain: float)

## Versão do jogo (application/config/version): convidado e host precisam estar na mesma.
var GAME_VERSION := str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
const DEFAULT_PORT := 7777
const LEVEL_SCENE := "res://world/world.tscn"
const MENU_SCENE := "res://ui/main_menu.tscn"

enum Mode { OFFLINE, HOST, CLIENT }

var mode := Mode.OFFLINE
## Ficha do mundo em jogo (no cliente, a que o host mandou).
var world: Dictionary = {}
var player_name := "Jogador"
var port := DEFAULT_PORT
## Última mensagem para o menu mostrar (ex.: por que a conexão caiu).
var last_message := ""

## Impressão digital do conteúdo desta instalação: o mapa (MapIntegrity) e as fichas de item
## (ItemDB). Calculada uma vez, na primeira vez que abre ou entra num mundo online.
var map_fingerprint := ""

## Senha que o convidado digitou para entrar (vai como resumo no "olá").
var _join_password := ""
var _ready_peers: Array[int] = []
var _peer_names := {}
var _remote_inputs := {}  # "peer:slot" -> PlayerInput
var _press_counts := {}   # cliente: slot local -> PackedByteArray
var _discovery: LanDiscovery
## Host com mundo aberto/privado: acesso pela internet (UPnP, código do mundo, CGNAT).
var internet: InternetAccess


func _ready() -> void:
	for variable in ["USERNAME", "USER"]:
		if OS.has_environment(variable):
			player_name = OS.get_environment(variable)
			break
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func is_host() -> bool:
	return multiplayer.is_server()


func is_online() -> bool:
	return mode != Mode.OFFLINE


func ready_peers() -> Array[int]:
	return _ready_peers


func player_count() -> int:
	return get_tree().get_nodes_in_group("players").size()


## Endereços IPv4 desta máquina na rede local (para passar a quem vai entrar por IP).
func local_addresses() -> PackedStringArray:
	var result := PackedStringArray()
	for address in IP.get_local_addresses():
		if address.count(".") == 3 and not address.begins_with("127.") and not address.begins_with("169.254."):
			result.append(address)
	return result


## Senha do mundo

## Resumo da senha (o texto não fica salvo nem viaja pela rede).
static func password_hash(text: String) -> String:
	return ("corrumpted:" + text).sha256_text()


func has_password() -> bool:
	return not String(world.get("password", "")).is_empty()


## Host: troca a senha do mundo em jogo (vazio = sem senha) e salva.
func set_world_password(text: String) -> void:
	if text.strip_edges().is_empty():
		world.erase("password")
	else:
		world["password"] = password_hash(text)
	if is_host() and not world.is_empty():
		SaveService.save_world(world)


## Host: generosidade do loot deste mundo (Loot.GENEROSITY) e salva.
func set_loot_generosity(level: String) -> void:
	world["loot"] = level
	if is_host() and not world.is_empty():
		SaveService.save_world(world)


## Abrir mundo

## O navegador (versão Web, usada para testar no Xbox pelo Edge) não tem a rede do jogo:
## lá só existe o co-op de sofá.
func online_supported() -> bool:
	return not OS.has_feature("web")


func play_world(info: Dictionary) -> Error:
	world = info
	last_message = ""
	if info.get("visibility", "open") == "offline" or not online_supported():
		mode = Mode.OFFLINE
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		_go_to(LEVEL_SCENE)
		return OK

	_ensure_fingerprint()
	# Tentativa anterior que não chegou ao mundo pode ter deixado a porta aberta.
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	if is_instance_valid(internet):
		internet.queue_free()
	if is_instance_valid(_discovery):
		_discovery.queue_free()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, GameConfig.MAX_PLAYERS - 1)
	if err != OK:
		last_message = Txt.t("Não deu pra abrir o mundo na porta %d (já está em uso?)") % port
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	internet = InternetAccess.new()
	add_child(internet)
	internet.start(port)
	if info.get("visibility") == "open":
		_discovery = LanDiscovery.new()
		add_child(_discovery)
		_discovery.start_advertising(_advert)
	_go_to(LEVEL_SCENE)
	return OK


func join(address: String, p_port := DEFAULT_PORT, password := "") -> Error:
	_ensure_fingerprint()
	_join_password = password
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, p_port)
	if err != OK:
		last_message = Txt.t("Endereço inválido: %s") % address
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	status_changed.emit(Txt.t("Conectando em %s:%d...") % [address, p_port])
	return OK


## Volta para o menu, fechando a sessão. `message` aparece no menu.
func leave_session(message := "") -> void:
	if is_host() and not world.is_empty():
		SaveService.save_world(world)
	if _discovery:
		_discovery.queue_free()
		_discovery = null
	if internet:
		internet.stop()
		internet.queue_free()
		internet = null
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.OFFLINE
	world = {}
	last_message = message
	_ready_peers.clear()
	_peer_names.clear()
	_remote_inputs.clear()
	_press_counts.clear()
	session_edits.clear()
	Chat.clear()
	InputService.reset()
	_go_to(MENU_SCENE)


## Chamado pela fase quando termina de carregar.
func notify_level_ready() -> void:
	if mode == Mode.CLIENT:
		_rpc_client_ready.rpc_id(1)


## Jogadores

## Um jogador local escolheu o personagem: pede uma vaga para ele (ao host, se for cliente).
## Vai junto a ficha do personagem desta máquina (nome, visual, inventário, progressão).
func request_player(slot: int, character_id: String) -> void:
	var character := SaveService.load_character(character_id)
	if character.is_empty():
		return
	var save := {
		"character": character.id, "name": character.name, "model": character.model,
		"chip_color": character.chip_color, "look": character.get("look", {}), "inventory": character.get("inventory", {}),
		"progress": character.get("progress", {}),
	}
	if is_host():
		_add_player(1, slot, save)
	elif mode == Mode.CLIENT:
		_rpc_request_player.rpc_id(1, slot, save)


func request_leave(slot: int) -> void:
	if is_host():
		_remove_player(1, slot)
	elif mode == Mode.CLIENT:
		_rpc_request_leave.rpc_id(1, slot)


## Comandos de um jogador remoto, como o host enxerga.
func remote_input(peer: int, slot: int) -> PlayerInput:
	var key := "%d:%d" % [peer, slot]
	if not _remote_inputs.has(key):
		_remote_inputs[key] = PlayerInput.new()
	return _remote_inputs[key]


## Nome na tela: o do personagem; sem ele, o da conta (com o número da vaga no sofá).
func display_name(peer: int, slot: int, character_name := "") -> String:
	if not character_name.strip_edges().is_empty():
		return character_name.strip_edges().left(Characters.NAME_MAX)
	var base: String = player_name if peer == multiplayer.get_unique_id() else _peer_names.get(peer, "Convidado")
	return base if slot == 0 else "%s (%d)" % [base, slot + 1]


## Host: um baú/contêiner (LootContainer) foi aberto. Guarda no mundo (salva na hora) e avisa
## os convidados, que atualizam o visual.
func set_container_opened(container_id: String) -> void:
	var now := Time.get_unix_time_from_system()
	_apply_container(container_id, now)
	if not world.is_empty():
		SaveService.save_world(world)
	if mode == Mode.HOST:
		_rpc_container_opened.rpc(container_id, now)


func _apply_container(container_id: String, opened_at: float) -> void:
	var states: Dictionary = world.get("containers", {})
	states[container_id] = opened_at
	world["containers"] = states
	for container: Node in get_tree().get_nodes_in_group("containers"):
		if container.container_id == container_id:
			container.on_opened()


@rpc("authority", "call_remote", "reliable")
func _rpc_container_opened(container_id: String, opened_at: float) -> void:
	_apply_container(container_id, opened_at)


## Bases dos jogadores (BaseManager): o host grava no mundo (salva na hora) e manda a base
## inteira aos convidados a cada mudança. {} apaga.
signal base_changed(key: String)


func set_base(key: String, data: Dictionary) -> void:
	_apply_base(key, data)
	if world.has("id"):
		SaveService.save_world(world)
	if mode == Mode.HOST:
		for peer in ready_peers():
			_rpc_base.rpc_id(peer, key, data)


func _apply_base(key: String, data: Dictionary) -> void:
	var all: Dictionary = world.get("bases", {})
	if data.is_empty():
		all.erase(key)
	else:
		all[key] = data
	world["bases"] = all
	base_changed.emit(key)


@rpc("authority", "call_remote", "reliable")
func _rpc_base(key: String, data: Dictionary) -> void:
	_apply_base(key, data)


## Comando da tela de inventário de um jogador deste cliente, para o host executar.
func send_inventory_command(player: Node, command: String, args: Array) -> void:
	if player.has_meta("net_id"):
		_rpc_inventory_command.rpc_id(1, player.get_meta("net_id"), command, args)


func _add_player(peer: int, slot: int, save: Dictionary) -> void:
	var manager := get_tree().get_first_node_in_group("player_manager")
	if manager:
		manager.add_player(peer, slot, display_name(peer, slot, str(save.get("name", ""))), save)


func _remove_player(peer: int, slot: int) -> void:
	var manager := get_tree().get_first_node_in_group("player_manager")
	if manager:
		manager.remove_player(peer, slot)


## Modo construtor (world/god_mode.gd, só no projeto) e peças dele (WorldEdits)

## Peças do construtor gravadas nos arquivos do mapa nesta sessão (host rodando pelo editor),
## ou recebidas do host (convidado). As do save do mundo ficam em world["placed"].
var session_edits: Array = []


## Peças do construtor que o bloco `key` tem que ganhar ao carregar nesta máquina.
func edits_for(key: String) -> Array:
	var list: Array = world.get("placed", []).duplicate()
	if mode == Mode.CLIENT:
		list.append_array(session_edits)
	return list.filter(func(entry: Dictionary) -> bool: return entry.get("key", "") == key)


## Host: guarda uma peça nova do construtor e manda para os convidados.
## `in_file`: já foi gravada na cena do bloco (rodando pelo editor).
func add_world_edit(entry: Dictionary, in_file: bool) -> void:
	if in_file:
		session_edits.append(entry)
	else:
		var placed: Array = world.get("placed", [])
		placed.append(entry)
		world["placed"] = placed
		if not world.is_empty():
			SaveService.save_world(world)
	if is_online():
		_rpc_edit_add.rpc(entry)


## Host: registro de uma peça do construtor (do save do mundo ou desta sessão), ou {}.
func world_edit(id: String) -> Dictionary:
	for entry: Dictionary in world.get("placed", []) + session_edits:
		if entry.get("id", "") == id:
			return entry
	return {}


## Host: o registro mudou (conteúdo do contêiner): salva o mundo se ele mora no save.
func world_edit_changed(entry: Dictionary) -> void:
	if (world.get("placed", []) as Array).has(entry):
		SaveService.save_world(world)


## Host: tira uma peça do construtor (desfazer) e avisa os convidados.
func remove_world_edit(id: String) -> void:
	session_edits = session_edits.filter(func(entry: Dictionary) -> bool: return entry.id != id)
	if world.has("placed"):
		world["placed"] = (world.placed as Array).filter(func(entry: Dictionary) -> bool: return entry.id != id)
		SaveService.save_world(world)
	if is_online():
		_rpc_edit_remove.rpc(id)


@rpc("authority", "call_remote", "reliable")
func _rpc_edit_add(entry: Dictionary) -> void:
	session_edits.append(entry)
	var streamer := get_tree().get_first_node_in_group("world_streamer")
	if streamer:
		streamer.apply_edit(entry)


@rpc("authority", "call_remote", "reliable")
func _rpc_edit_remove(id: String) -> void:
	session_edits = session_edits.filter(func(entry: Dictionary) -> bool: return entry.id != id)
	if world.has("placed"):
		world["placed"] = (world.placed as Array).filter(func(entry: Dictionary) -> bool: return entry.id != id)
	var streamer := get_tree().get_first_node_in_group("world_streamer")
	if streamer:
		streamer.remove_edit(id)


@rpc("authority", "call_remote", "reliable")
func _rpc_edits_session(list: Array) -> void:
	session_edits = list
	var streamer := get_tree().get_first_node_in_group("world_streamer")
	if streamer:
		for entry: Dictionary in list:
			streamer.apply_edit(entry)


## Host: peças físicas que se mexeram desde o último envio (caminho -> posição).
var _prop_batch := {}


## Host: manda a posição desta peça física para os convidados no próximo envio.
func queue_prop_state(prop: Node3D) -> void:
	_prop_batch[str(prop.get_path())] = prop.global_transform


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_props(batch: Dictionary) -> void:
	for path: String in batch:
		var prop := get_node_or_null(path)
		if prop and prop.has_method("apply_remote"):
			prop.apply_remote(batch[path])


func _physics_process(_delta: float) -> void:
	if mode == Mode.HOST and not _prop_batch.is_empty():
		_rpc_props.rpc(_prop_batch)
		_prop_batch = {}
	if mode != Mode.CLIENT or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	for slot in InputService.active_slots():
		var counts: PackedByteArray = _press_counts.get(slot, PackedByteArray())
		if counts.size() != InputService.Action.size():
			counts.resize(InputService.Action.size())
		for action: int in InputService.Action.values():
			if InputService.just_pressed(slot, action):
				counts[action] = (counts[action] + 1) % 256
		_press_counts[slot] = counts
		_rpc_input.rpc_id(1, slot, InputService.get_world_move(slot), InputService.get_aim(slot),
				InputService.get_down_mask(slot), counts, InputService.get_aim_pitch(slot))


## Conversa cliente <-> host

func _on_connected() -> void:
	status_changed.emit("Conectado. Entrando no mundo...")
	_rpc_hello.rpc_id(1, GAME_VERSION, player_name, map_fingerprint, password_hash(_join_password) if _join_password else "")


func _on_connection_failed() -> void:
	leave_session("Não foi possível conectar.")


func _on_server_disconnected() -> void:
	leave_session("O host fechou o mundo ou a conexão caiu.")


func _on_peer_disconnected(peer: int) -> void:
	_ready_peers.erase(peer)
	_peer_names.erase(peer)
	var manager := get_tree().get_first_node_in_group("player_manager")
	if manager:
		manager.remove_peer(peer)
	for key: String in _remote_inputs.keys():
		if key.begins_with("%d:" % peer):
			_remote_inputs.erase(key)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(version: String, peer_name: String, fingerprint: String, password: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if version != GAME_VERSION:
		_reject(peer, Txt.t("Versão diferente do jogo (host: %s, você: %s).") % [GAME_VERSION, version])
	elif fingerprint != map_fingerprint:
		_reject(peer, "O seu mapa ou os seus itens são diferentes dos do host (arquivos do jogo alterados ou atualização diferente).")
	elif has_password() and password != world.password:
		_reject(peer, "Senha errada." if password else "Este mundo tem senha: digite a senha antes de entrar.")
	elif player_count() >= GameConfig.MAX_PLAYERS:
		_reject(peer, Txt.t("O mundo está cheio (%d jogadores).") % GameConfig.MAX_PLAYERS)
	else:
		_peer_names[peer] = peer_name.left(24)
		# A senha (resumo) fica só no host.
		var shared := world.duplicate()
		shared.erase("password")
		_rpc_welcome.rpc_id(peer, shared)


func _reject(peer: int, reason: String) -> void:
	_rpc_rejected.rpc_id(peer, reason)
	# Dá tempo da recusa chegar antes de derrubar a conexão.
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
			multiplayer.multiplayer_peer.disconnect_peer(peer))


## Host: manda a hora do mundo para quem já está jogando (relógio de dia e noite).
func send_clock(hour: float) -> void:
	if mode != Mode.HOST:
		return
	for peer in ready_peers():
		_rpc_clock.rpc_id(peer, hour)


## Host: avisa quem está jogando que a chuva começou ou parou.
func send_weather(rain: float) -> void:
	if mode != Mode.HOST:
		return
	for peer in ready_peers():
		_rpc_weather.rpc_id(peer, rain)


@rpc("authority", "call_remote", "reliable")
func _rpc_weather(rain: float) -> void:
	world["rain"] = rain
	weather_received.emit(rain)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_clock(hour: float) -> void:
	world["clock"] = hour
	clock_received.emit(hour)


@rpc("authority", "call_remote", "reliable")
func _rpc_welcome(info: Dictionary) -> void:
	world = info
	_go_to(LEVEL_SCENE)


@rpc("authority", "call_remote", "reliable")
func _rpc_rejected(reason: String) -> void:
	leave_session(reason)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_client_ready() -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not _ready_peers.has(peer):
		_ready_peers.append(peer)
		peer_ready.emit(peer)
		# Peças do modo construtor gravadas nos arquivos do mapa nesta sessão: o convidado ainda
		# não tem (as do save do mundo já foram junto com o mundo).
		if not session_edits.is_empty():
			_rpc_edits_session.rpc_id(peer, session_edits)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_player(slot: int, save: Dictionary) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if _ready_peers.has(peer) and slot >= 0 and slot < GameConfig.MAX_PLAYERS:
		_add_player(peer, slot, save)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_inventory_command(net_id: int, command: String, args: Array) -> void:
	var replicator := get_tree().get_first_node_in_group("net_replicator")
	var player: Node = replicator.get_entity(net_id) if replicator else null
	# Só o dono mexe no inventário do próprio herói.
	if player is Player and player.owner_peer == multiplayer.get_remote_sender_id():
		player.apply_inventory_command(command, args)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_leave(slot: int) -> void:
	_remove_player(multiplayer.get_remote_sender_id(), slot)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_input(slot: int, move: Vector2, aim: Vector2, down: int, counts: PackedByteArray, pitch: float) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if _ready_peers.has(peer):
		remote_input(peer, slot).apply_remote(move, aim, down, counts, pitch)


func _ensure_fingerprint() -> void:
	if map_fingerprint.is_empty():
		map_fingerprint = (MapIntegrity.fingerprint(load(GameConfig.WORLD_MAP)) + ItemDB.fingerprint()).sha256_text()


func _advert() -> Dictionary:
	return {
		"world_id": world.get("id", ""),
		"name": world.get("name", "?"),
		"host": player_name,
		"players": player_count(),
		"max": GameConfig.MAX_PLAYERS,
		"port": port,
		"version": GAME_VERSION,
		"locked": has_password(),
	}


func _go_to(scene: String) -> void:
	# O mundo entra pela tela de carregamento (dicas e barra); o menu troca direto.
	if scene == LEVEL_SCENE and not Engine.has_meta("skip_loading_screen"):
		# Pelo caminho (não pelo class_name): o editor pode ainda não ter registrado a classe.
		load("res://ui/loading_screen.gd").go(get_tree(), scene)
		return
	get_tree().change_scene_to_file.call_deferred(scene)
