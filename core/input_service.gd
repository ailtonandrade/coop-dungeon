extends Node
## Liga cada controle (ou o teclado) a um slot de jogador e lê os comandos por slot.
## O jogo nunca lê Input direto: pergunta aqui pelo slot, assim o couch co-op não mistura controles.

signal player_joined(slot: int, device: int)
signal player_left(slot: int)
## Jogando sozinho nesta máquina, trocou do teclado para um controle (ou o contrário).
signal device_changed(slot: int, device: int)

const KEYBOARD := -1
const NO_DEVICE := -2

enum Action { MELEE, DODGE, RANGED, POTION, ARTIFACT, PAUSE, JUMP, INVENTORY, PICKUP, SPRINT, RUN, WALK }

const JOY_BUTTONS := {
	Action.MELEE: JOY_BUTTON_X,
	Action.JUMP: JOY_BUTTON_A,
	Action.DODGE: JOY_BUTTON_B,
	Action.POTION: JOY_BUTTON_Y,
	Action.ARTIFACT: JOY_BUTTON_RIGHT_SHOULDER,
	Action.PAUSE: JOY_BUTTON_START,
	Action.INVENTORY: JOY_BUTTON_BACK,
	Action.PICKUP: JOY_BUTTON_LEFT_SHOULDER,
	# LB: segurar corre; apertar perto de item/NPC também pega/fala (PICKUP).
	Action.SPRINT: JOY_BUTTON_LEFT_SHOULDER,
	# L3: corre (até soltar o analógico); inclinar pouco o analógico anda.
	Action.RUN: JOY_BUTTON_LEFT_STICK,
}
## Teclado + mouse: botão esquerdo ataca, direito mira e atira.
const MOUSE_BUTTONS := {
	Action.MELEE: MOUSE_BUTTON_LEFT,
	Action.RANGED: MOUSE_BUTTON_RIGHT,
}
## Menus no controle (qualquer controle conectado): A confirma como o Enter e B volta como o
## Esc. O Godot só liga teclas nessas ações; os botões entram aqui na partida.
const MENU_JOY_BUTTONS := {"ui_accept": JOY_BUTTON_A, "ui_cancel": JOY_BUTTON_B}
## Trocar de aba nos menus: LB/RB no controle, Q/E no teclado (-1 volta, +1 avança).
const MENU_TAB_JOY := {JOY_BUTTON_LEFT_SHOULDER: -1, JOY_BUTTON_RIGHT_SHOULDER: 1}
const MENU_TAB_KEYS := {KEY_Q: -1, KEY_E: 1}
const JOY_TRIGGERS := {
	Action.RANGED: JOY_AXIS_TRIGGER_RIGHT,
}
const KEYS := {
	Action.MELEE: KEY_J,
	Action.JUMP: KEY_SPACE,
	Action.DODGE: KEY_C,
	Action.SPRINT: KEY_SHIFT,
	Action.RUN: KEY_SHIFT,
	# Ctrl alterna andar / trote; Shift segurado corre.
	Action.WALK: KEY_CTRL,
	Action.RANGED: KEY_K,
	Action.POTION: KEY_E,
	Action.ARTIFACT: KEY_Q,
	Action.PAUSE: KEY_ESCAPE,
	Action.INVENTORY: KEY_I,
	Action.PICKUP: KEY_F,
}

## Só aceita entrar no jogo dentro de uma fase (no menu, o controle navega a interface).
var joining_enabled := false
## Sofá: com a pausa aberta, um controle novo entra segurando Y (teclado: Espaço) por
## COUCH_JOIN_HOLD segundos. Sem ninguém no jogo, Start/A/Enter entram na hora.
var couch_join_open := false
const COUCH_JOIN_HOLD := 2.0
var _join_hold := {}  # aparelho -> segundos segurando
var _y_held := {}  # controle -> Y apertado (pelos eventos; vale também para controles virtuais)
## Menu que cobre a tela inteira (pausa): bloqueia os comandos de jogo de todos os slots
## desta máquina, inclusive cliques do mouse nos botões do menu.
var screen_menu_open := false
## Último controle (ou teclado) usado, para entrar sozinho ao começar a fase.
var last_device := KEYBOARD

## Converte um ponto da tela num ponto do chão na altura dada (a câmera registra).
## Usado para mirar com o mouse.
var aim_projector := Callable()
## Câmera desta tela: para onde ela olha no chão (graus), para andar "pra frente" ser o que a
## tela mostra como frente. Isométrica: fixo; atrás do herói: gira com a câmera.
var view_yaw_deg := GameConfig.CAMERA_YAW_DEG
## Câmera atrás do herói (estilo GTA, só com 1 jogador nesta tela): a mira é a frente da câmera
## enquanto ataca ou atira; o analógico direito / o mouse giram a câmera.
var behind_view := false
var view_forward := Vector3.FORWARD
## Câmera atrás do herói: direção (no chão) do herói até o ponto do meio da tela (a mira), e se a
## mira está em cima de uma criatura.
var view_aim := Vector3.FORWARD
var aim_on_enemy := false
## Câmera atrás do herói: quanto a mira sobe (+) ou desce (-), em radianos (0 = reto).
var view_pitch := 0.0

var _devices: Array[int] = []
## Onde está o herói de cada slot (a mira do mouse sai dele).
var _aim_anchor: Array[Vector3] = []
var _mouse_moved_at := -INF
## Posição do mouse na tela, do último movimento (coordenadas da viewport do jogo).
var _mouse_position := Vector2.ZERO
## Slot com menu aberto (inventário): o jogo não vê os comandos dele, só a interface (raw_*).
var _blocked: Array[bool] = []
## Bitmask das ações pressionadas por slot, neste frame e no anterior.
var _down: Array[int] = []
var _prev: Array[int] = []


func _ready() -> void:
	for i in GameConfig.MAX_PLAYERS:
		_devices.append(NO_DEVICE)
		_blocked.append(false)
		_aim_anchor.append(Vector3.ZERO)
		_down.append(0)
		_prev.append(0)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_bind_menu_buttons()


func _bind_menu_buttons() -> void:
	for action: String in MENU_JOY_BUTTONS:
		var button := InputEventJoypadButton.new()
		button.button_index = MENU_JOY_BUTTONS[action]
		button.device = -1  # qualquer controle
		if not InputMap.action_has_event(action, button):
			InputMap.action_add_event(action, button)


## Este evento troca de aba num menu? -1 (anterior), +1 (próxima) ou 0.
func menu_tab_step(event: InputEvent) -> int:
	if event is InputEventJoypadButton and event.pressed:
		return int(MENU_TAB_JOY.get(event.button_index, 0))
	if event is InputEventKey and event.pressed and not event.echo and not typing():
		return int(MENU_TAB_KEYS.get(event.physical_keycode, 0))
	return 0


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_moved_at = Time.get_ticks_msec() / 1000.0
		_mouse_position = event.position
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y:
		if event.pressed:
			_y_held[event.device] = true
		else:
			_y_held.erase(event.device)
	if event is InputEventJoypadButton and event.pressed:
		last_device = event.device
	elif event is InputEventKey and event.pressed:
		last_device = KEYBOARD
	var device := _device_used(event)
	if device != NO_DEVICE:
		_maybe_swap_solo(device)


## Aparelho que mexeu de propósito neste evento (botão, tecla, clique ou analógico bem
## inclinado); NO_DEVICE para o resto (mouse andando, analógico com folga).
func _device_used(event: InputEvent) -> int:
	if event is InputEventJoypadButton and event.pressed:
		return event.device
	if event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		return event.device
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
		return KEYBOARD
	return NO_DEVICE


## Sozinho nesta máquina: quem jogar com outro aparelho (controle no lugar do teclado ou o
## contrário) continua sendo o mesmo herói. Com a pausa aberta, não troca: aí um aparelho novo
## segurando Y/Espaço entra como outro jogador do sofá.
func _maybe_swap_solo(device: int) -> void:
	if not joining_enabled or couch_join_open or _devices.has(device):
		return
	var slots := active_slots()
	if slots.size() != 1:
		return
	var slot := slots[0]
	_devices[slot] = device
	device_changed.emit(slot, device)


func _unhandled_input(event: InputEvent) -> void:
	# Com alguém já jogando, entrar é segurando Y na pausa (couch_join_open).
	if not joining_enabled or not active_slots().is_empty():
		return
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_START or event.button_index == JOY_BUTTON_A:
			_try_join(event.device)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ENTER:
			_try_join(KEYBOARD)


## Quanto falta para entrar segurando Y/Espaço (0 a 1, o maior entre os aparelhos), para a HUD.
func join_hold_ratio() -> float:
	var best := 0.0
	for device: int in _join_hold:
		best = maxf(best, _join_hold[device] / COUCH_JOIN_HOLD)
	return best


func _update_couch_join(delta: float) -> void:
	if not joining_enabled or not couch_join_open:
		_join_hold.clear()
		return
	var candidates: Array = Input.get_connected_joypads()
	for device: int in _y_held:
		if not candidates.has(device):
			candidates.append(device)
	candidates.append(KEYBOARD)
	for device: int in candidates:
		if _devices.has(device):
			_join_hold.erase(device)
			continue
		var held := Input.is_physical_key_pressed(KEY_SPACE) if device == KEYBOARD \
				else Input.is_joy_button_pressed(device, JOY_BUTTON_Y) or _y_held.has(device)
		if not held:
			_join_hold.erase(device)
			continue
		_join_hold[device] = float(_join_hold.get(device, 0.0)) + delta
		if _join_hold[device] >= COUCH_JOIN_HOLD:
			_join_hold.erase(device)
			_try_join(device)


func _physics_process(_delta: float) -> void:
	_update_couch_join(_delta)
	for slot in _devices.size():
		_prev[slot] = _down[slot]
		_down[slot] = _poll(_devices[slot])


func is_active(slot: int) -> bool:
	return _devices[slot] != NO_DEVICE


func active_slots() -> Array[int]:
	var slots: Array[int] = []
	for slot in _devices.size():
		if is_active(slot):
			slots.append(slot)
	return slots


func is_pressed(slot: int, action: Action) -> bool:
	return not is_blocked(slot) and raw_pressed(slot, action)


func just_pressed(slot: int, action: Action) -> bool:
	return not is_blocked(slot) and raw_just_pressed(slot, action)


## Bit extra da máscara: o jogador está num controle (não no teclado). Vai pela rede junto com
## os botões, para o host saber (ex.: LB+RB é o atalho da construção só no controle).
const GAMEPAD_BIT := 30


## Bitmask das ações seguradas neste quadro (com GAMEPAD_BIT se for controle).
func get_down_mask(slot: int) -> int:
	var pad := (1 << GAMEPAD_BIT) if _devices[slot] >= 0 else 0
	return pad if is_blocked(slot) else _down[slot] | pad


## Bitmask das ações que começaram a ser apertadas neste quadro.
func get_pressed_mask(slot: int) -> int:
	return 0 if is_blocked(slot) else _down[slot] & ~_prev[slot]


## Bloqueia (ou libera) os comandos de jogo de um slot enquanto ele usa um menu.
func set_blocked(slot: int, blocked: bool) -> void:
	_blocked[slot] = blocked


## Comandos de jogo bloqueados: menu do próprio slot (inventário) ou menu da tela toda (pausa).
func is_blocked(slot: int) -> bool:
	return _blocked[slot] or screen_menu_open


## Leitura para menus: ignora o bloqueio.
func raw_pressed(slot: int, action: Action) -> bool:
	return _down[slot] & (1 << action) != 0


func raw_just_pressed(slot: int, action: Action) -> bool:
	return raw_pressed(slot, action) and _prev[slot] & (1 << action) == 0


## "Voltar/fechar" nos menus: B no controle; no teclado, Shift (como sempre foi) ou C.
func back_just_pressed(slot: int) -> bool:
	if raw_just_pressed(slot, Action.DODGE):
		return true
	return _devices[slot] == KEYBOARD and raw_just_pressed(slot, Action.SPRINT)


func join_last_device() -> void:
	if not joining_enabled:
		return
	if last_device == KEYBOARD or Input.get_connected_joypads().has(last_device):
		_try_join(last_device)


## Volta ao estado do menu: ninguém no jogo e sem aceitar entradas novas.
func reset() -> void:
	joining_enabled = false
	screen_menu_open = false
	for slot in _devices.size():
		leave(slot)


## Direção do analógico esquerdo (ou WASD) em coordenadas de tela, comprimento 0..1.
func get_move(slot: int) -> Vector2:
	return Vector2.ZERO if is_blocked(slot) else raw_move(slot)


## Direção de andar já no chão do mundo (x, z), comprimento 0..1, conforme a câmera desta tela.
## É o que vai para o herói e pela rede (o host não precisa saber como está a câmera daqui).
func get_world_move(slot: int) -> Vector2:
	var move := get_move(slot)
	var world := Vector3(move.x, 0.0, move.y).rotated(Vector3.UP, deg_to_rad(view_yaw_deg))
	return Vector2(world.x, world.z)


## Vaga no modo construtor (/editar): lá o V troca a categoria das peças, não abre o microfone.
var builder_slot := -1


## Apertar para falar (voz): V no teclado ou direcional para cima em qualquer controle do sofá.
func push_to_talk_pressed() -> bool:
	for slot in active_slots():
		if slot == builder_slot:
			continue
		var device := _devices[slot]
		if device == KEYBOARD and Input.is_physical_key_pressed(KEY_V):
			return true
		if device >= 0 and Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_UP):
			return true
	return active_slots().is_empty() and Input.is_physical_key_pressed(KEY_V)


## Direcional para baixo do controle da vaga (abre as mensagens rápidas do chat).
func dpad_down(slot: int) -> bool:
	var device := _devices[slot]
	return device >= 0 and Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_DOWN)


func device_of(slot: int) -> int:
	return _devices[slot]


## Nome do botão de uma ação no aparelho de cada jogador (para as dicas na tela).
const KEY_NAMES := {
	Action.MELEE: "J", Action.RANGED: "K", Action.DODGE: "C", Action.POTION: "E", Action.ARTIFACT: "Q",
	Action.PAUSE: "Esc", Action.JUMP: "Espaço", Action.SPRINT: "Shift", Action.RUN: "Shift", Action.WALK: "Ctrl", Action.INVENTORY: "I", Action.PICKUP: "F",
}
const PAD_NAMES := {
	Action.MELEE: "X", Action.RANGED: "RT", Action.DODGE: "B", Action.POTION: "Y", Action.ARTIFACT: "RB",
	Action.PAUSE: "Start", Action.JUMP: "A", Action.SPRINT: "LB", Action.RUN: "L3", Action.INVENTORY: "Back", Action.PICKUP: "LB",
}


## Botão da ação para o jogador desta vaga: tecla no teclado, botão no controle.
func button_name(action: Action, slot: int) -> String:
	var keyboard := slot >= 0 and slot < _devices.size() and _devices[slot] == KEYBOARD
	return String(KEY_NAMES.get(action, "?") if keyboard else PAD_NAMES.get(action, "?"))


## Dica de botão para o que é da tela toda (avisos no mundo, menu): todos no teclado, só a tecla;
## todos no controle, só o botão; teclado e controle juntos no sofá, os dois ("LB / F").
func hint(action: Action) -> String:
	var keyboard := false
	var pad := false
	for slot in active_slots():
		if _devices[slot] == KEYBOARD:
			keyboard = true
		else:
			pad = true
	if not keyboard and not pad:
		return "%s / %s" % [PAD_NAMES.get(action, "?"), KEY_NAMES.get(action, "?")]
	if keyboard and pad:
		return "%s / %s" % [PAD_NAMES.get(action, "?"), KEY_NAMES.get(action, "?")]
	return String(KEY_NAMES.get(action, "?") if keyboard else PAD_NAMES.get(action, "?"))


## Troca "LB / F" (o texto escrito com os dois) pelo certo para quem está jogando agora.
func pickup_text(text: String) -> String:
	return text.replace("LB / F", hint(Action.PICKUP))


## Mira (twin-stick) já no chão do mundo: Vector2(x, z) de comprimento 1, ou zero se não mira.
## Controle: analógico direito. Teclado: o mouse, só com um botão dele apertado (atacando ou
## atirando); fora disso o herói olha para onde anda.
func get_aim(slot: int) -> Vector2:
	if is_blocked(slot):
		return Vector2.ZERO
	if behind_view:
		# Atrás do herói: ataca/atira para a frente da câmera; fora disso, olha para onde anda.
		if is_pressed(slot, Action.MELEE) or is_pressed(slot, Action.RANGED):
			return Vector2(view_aim.x, view_aim.z).normalized()
		return Vector2.ZERO
	var device := _devices[slot]
	if device == KEYBOARD:
		# Só olha para o mouse enquanto ataca/atira com ele; soltou, olha para onde anda (WASD).
		var mouse_down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if not mouse_down or not aim_projector.is_valid() or not is_inside_tree():
			return Vector2.ZERO
		var anchor := _aim_anchor[slot]
		var point: Vector3 = aim_projector.call(_mouse_position, anchor.y + 1.0)
		var flat := Vector2(point.x - anchor.x, point.z - anchor.z)
		return flat.normalized() if flat.length() > 0.3 else Vector2.ZERO
	if device >= 0:
		var stick := Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
		if stick.length() < GameConfig.AIM_DEADZONE:
			return Vector2.ZERO
		var world := Vector3(stick.x, 0.0, stick.y).rotated(Vector3.UP, deg_to_rad(GameConfig.CAMERA_YAW_DEG))
		return Vector2(world.x, world.z).normalized()
	return Vector2.ZERO


## Inclinação da mira: só na câmera atrás do herói dá para mirar para cima e para baixo. Na
## isométrica não dá, então vale PlayerInput.AIM_FLAT: o tiro acerta o que estiver na mesma
## reta no chão, seja rasteiro, alto ou voando.
func get_aim_pitch(_slot: int) -> float:
	return view_pitch if behind_view else PlayerInput.AIM_FLAT


func set_aim_anchor(slot: int, world_position: Vector3) -> void:
	_aim_anchor[slot] = world_position


## Direção para menus: analógico, direcional ou WASD/setas, ignorando o bloqueio.
func raw_move(slot: int) -> Vector2:
	var device := _devices[slot]
	if device == KEYBOARD and typing():
		return Vector2.ZERO
	if device == KEYBOARD:
		var v := Vector2(
			float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))
					- float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))
					- float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
		return v.limit_length(1.0)
	if device >= 0:
		var dpad := Vector2(
			float(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_LEFT)),
			float(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(device, JOY_BUTTON_DPAD_UP)))
		if dpad != Vector2.ZERO:
			return dpad.normalized()
		var v := Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		var mag := v.length()
		if mag < GameConfig.STICK_DEADZONE:
			return Vector2.ZERO
		return v / mag * inverse_lerp(GameConfig.STICK_DEADZONE, 1.0, minf(mag, 1.0))
	return Vector2.ZERO


## Protótipo: controle desconectado tira o jogador. Na versão de console isso precisa
## pausar e pedir reconexão (requisito de certificação do Xbox).
func leave(slot: int) -> void:
	if not is_active(slot):
		return
	_devices[slot] = NO_DEVICE
	_blocked[slot] = false
	_down[slot] = 0
	_prev[slot] = 0
	player_left.emit(slot)


func _try_join(device: int) -> void:
	if _devices.has(device):
		return
	var slot := _devices.find(NO_DEVICE)
	if slot == -1:
		return
	_devices[slot] = device
	# Começa com o estado atual para o botão que fez entrar não virar ação no primeiro frame.
	_down[slot] = _poll(device)
	_prev[slot] = _down[slot]
	if is_inside_tree():
		get_viewport().set_input_as_handled()
	player_joined.emit(slot, device)


## Alguém está digitando num campo de texto (nome da área, chat, senha...): as teclas são do
## texto, não do jogo (senão o "i" de "patio" abria o inventário).
func typing() -> bool:
	if not is_inside_tree():
		return false
	var focus := get_viewport().gui_get_focus_owner()
	return (focus is LineEdit or focus is TextEdit) and focus.is_visible_in_tree()


func _poll(device: int) -> int:
	if device == NO_DEVICE:
		return 0
	# Digitando: só o Esc vale (fecha a tela); o resto das teclas é do texto.
	if device == KEYBOARD and typing():
		return (1 << Action.PAUSE) if Input.is_physical_key_pressed(KEY_ESCAPE) else 0
	var mask := 0
	for action: int in Action.values():
		if _read(device, action):
			mask |= 1 << action
	return mask


func _read(device: int, action: int) -> bool:
	if device == KEYBOARD:
		return (KEYS.has(action) and Input.is_physical_key_pressed(KEYS[action])) \
				or (MOUSE_BUTTONS.has(action) and Input.is_mouse_button_pressed(MOUSE_BUTTONS[action]))
	if JOY_BUTTONS.has(action):
		return Input.is_joy_button_pressed(device, JOY_BUTTONS[action])
	if JOY_TRIGGERS.has(action):
		return Input.get_joy_axis(device, JOY_TRIGGERS[action]) > 0.5
	return false


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		return
	var slot := _devices.find(device)
	if slot != -1:
		leave(slot)
