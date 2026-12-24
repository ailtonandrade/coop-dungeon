extends Node
## Liga cada controle (ou o teclado) a um slot de jogador e lê os comandos por slot.
## O jogo nunca lê Input direto: pergunta aqui pelo slot, assim o couch co-op não mistura controles.

signal player_joined(slot: int, device: int)
signal player_left(slot: int)
## Jogando sozinho nesta máquina, trocou do teclado para um controle (ou o contrário).
signal device_changed(slot: int, device: int)
## O jeito de mostrar os botões mudou (teclado e mouse, Xbox ou PlayStation): as dicas na tela
## se refazem (ui/prompt_label.gd escuta isto).
signal prompts_changed
## Direcional num menu sem nada marcado (o mouse tirou a marca): o menu aberto marca o primeiro item.
signal menu_focus_wanted

const PadReader := preload("res://core/pad_reader.gd")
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
## Menus no controle: A confirma como o Enter e B volta como o Esc. Quem manda essas ações é
## _update_menu_pads (um passo por vez, repetindo se segurar), não o Godot: o dele andava solto com o
## analógico e contava em dobro o controle repetido por outro programa.
const MENU_JOY_BUTTONS := {"ui_accept": JOY_BUTTON_A, "ui_cancel": JOY_BUTTON_B}
const MENU_DIRECTIONS := {Vector2i.UP: "ui_up", Vector2i.DOWN: "ui_down", Vector2i.LEFT: "ui_left", Vector2i.RIGHT: "ui_right"}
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
var _pads := PadReader.new()
## Passo de menu de cada vaga neste quadro (menu_step) e a memória dele.
var _steps: Array[Vector2i] = []
var _step_memory: Array[PadReader.MenuStep] = []
## Navegação da interface por controle: memória da direção e botões segurados.
var _menu_memory := {}
var _menu_held := {}
## Vaga -> passo do analógico (andar ou trote) e o último empurrão forte, para o tranco de soltar.
var _trotting: Array[bool] = []
var _last_push: Array[Vector2] = []
var _last_push_at: Array[float] = []
var _look_reset_was := {}
## Teclas e botões do mouse apertados desde a última leitura (ver PadReader._taps).
var _key_taps := {}
var _mouse_taps := {}


func _ready() -> void:
	for i in GameConfig.MAX_PLAYERS:
		_devices.append(NO_DEVICE)
		_blocked.append(false)
		_aim_anchor.append(Vector3.ZERO)
		_down.append(0)
		_prev.append(0)
		_steps.append(Vector2i.ZERO)
		_step_memory.append(PadReader.MenuStep.new())
		_trotting.append(false)
		_last_push.append(Vector2.ZERO)
		_last_push_at.append(-INF)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_pads.refresh()
	# Tira os controles das ações de interface do Godot: quem manda é _update_menu_pads.
	for action: String in MENU_JOY_BUTTONS.keys() + MENU_DIRECTIONS.values():
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadButton or event is InputEventJoypadMotion:
				InputMap.action_erase_event(action, event)


## Controles na interface comum (menu principal, pausa): direção com repetição, A e B.
func _update_menu_pads(delta: float) -> void:
	for device in _pads.usable():
		if not _menu_memory.has(device):
			_menu_memory[device] = PadReader.MenuStep.new()
		var value := _pads.dpad(device)
		if value == Vector2.ZERO:
			value = PadReader.left(device)
		var step: Vector2i = (_menu_memory[device] as PadReader.MenuStep).read(value, delta)
		if step != Vector2i.ZERO:
			var focus := get_viewport().gui_get_focus_owner()
			if (screen_menu_open or not joining_enabled) and (focus == null or not focus.is_visible_in_tree()):
				menu_focus_wanted.emit()
			else:
				_send_menu(MENU_DIRECTIONS[step], true)
				_send_menu(MENU_DIRECTIONS[step], false)
		for action: String in MENU_JOY_BUTTONS:
			var down := _pads.is_down(device, MENU_JOY_BUTTONS[action])
			var key := [device, action]
			if down != _menu_held.get(key, false):
				_menu_held[key] = down
				_send_menu(action, down)


func _send_menu(action: String, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	event.strength = float(pressed)
	Input.parse_input_event(event)


## Passo de menu desta vaga neste quadro: uma direção, sem diagonal; segurando, repete.
func menu_step(slot: int) -> Vector2i:
	return _steps[slot]


## Este evento troca de aba num menu? -1 (anterior), +1 (próxima) ou 0.
func menu_tab_step(event: InputEvent) -> int:
	if event is InputEventJoypadButton and event.pressed:
		return int(MENU_TAB_JOY.get(event.button_index, 0))
	if event is InputEventKey and event.pressed and not event.echo and not typing():
		return int(MENU_TAB_KEYS.get(event.physical_keycode, 0))
	return 0


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_pads.note_press(event.device, event.button_index, Time.get_ticks_msec() / 1000.0)
	if (event is InputEventJoypadButton or event is InputEventJoypadMotion) and _pads.is_copy(event.device):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed:
		_pads.note_tap(event.device, event.button_index)
	elif event is InputEventKey and event.pressed and not event.echo:
		_key_taps[event.physical_keycode] = true
	elif event is InputEventMouseButton and event.pressed:
		_mouse_taps[event.button_index] = true
	if event is InputEventMouseMotion:
		_mouse_moved_at = Time.get_ticks_msec() / 1000.0
		_mouse_position = event.position
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y:
		if event.pressed:
			_y_held[event.device] = true
		else:
			_y_held.erase(event.device)
	var device := _device_used(event)
	if device != NO_DEVICE:
		_note_device(device)
		_maybe_swap_solo(device)


## O último aparelho tocado decide as dicas da tela toda: primeiro toque no controle mostra
## os botões dele; clique ou tecla volta para teclado e mouse.
func _note_device(device: int) -> void:
	var before := prompt_style()
	last_device = device
	if device != KEYBOARD:
		_last_pad = device
	if prompt_style() != before:
		prompts_changed.emit()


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
	prompts_changed.emit()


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
	var candidates: Array = Input.get_connected_joypads().filter(func(pad: int) -> bool: return not _pads.is_copy(pad))
	for device: int in _y_held:
		if not candidates.has(device) and not _pads.is_copy(device):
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
	_pads.check_copies(Time.get_ticks_msec() / 1000.0)
	_update_couch_join(_delta)
	for slot in _devices.size():
		_prev[slot] = _down[slot]
		_down[slot] = _poll(_devices[slot])
		_steps[slot] = _step_memory[slot].read(raw_move(slot), _delta) if is_active(slot) else Vector2i.ZERO
	_update_menu_pads(_delta)
	_pads.clear_taps()
	_key_taps.clear()
	_mouse_taps.clear()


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
	# Abriu com o analógico inclinado (vinha andando): o cursor só anda depois de soltar.
	if blocked and not _blocked[slot]:
		_step_memory[slot].hold = true
		_steps[slot] = Vector2i.ZERO  # o toque que abriu não conta como passo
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
	if is_blocked(slot):
		return Vector2.ZERO
	var device := _devices[slot]
	return _pad_move(slot, PadReader.left(device)) if device >= 0 else raw_move(slot)


## Analógico esquerdo no jogo: dois passos firmes, andar e trote (corrida é L3). No meio dos dois as
## pernas não batiam com o chão e ele parecia se arrastar. O direcional não anda: é do mapa e do chat.
func _pad_move(slot: int, stick: Vector2) -> Vector2:
	var amount := stick.length()
	var now := Time.get_ticks_msec() / 1000.0
	# Com o jogo engasgado a volta da mola chega um ou dois quadros depois.
	var bounce := maxf(GameConfig.STICK_BOUNCE_TIME, get_process_delta_time() * 2.5)
	var moving := _last_push[slot] != Vector2.ZERO
	if amount < (GameConfig.STICK_STOP if moving else GameConfig.STICK_DEADZONE):
		_trotting[slot] = false
		if now - _last_push_at[slot] > bounce:
			_last_push[slot] = Vector2.ZERO
		return Vector2.ZERO
	# Soltou de uma vez e a mola passou do meio: não é uma virada de verdade.
	if moving and amount < 0.5 and stick.normalized().dot(_last_push[slot]) < 0.0 \
			and now - _last_push_at[slot] < bounce:
		return Vector2.ZERO
	_trotting[slot] = amount > (GameConfig.STICK_WALK_AT if _trotting[slot] else GameConfig.STICK_TROT_AT)
	_last_push[slot] = stick / amount
	if amount >= 0.5 or _last_push_at[slot] == -INF or now - _last_push_at[slot] > bounce:
		_last_push_at[slot] = now
	return _last_push[slot] * (1.0 if _trotting[slot] else GameConfig.PLAYER_WALK_SPEED / GameConfig.PLAYER_SPEED)


## Analógico direito girando a câmera: fino perto do centro, rápido no fim.
func look_stick(slot: int) -> Vector2:
	var device := _devices[slot]
	if device < 0 or is_blocked(slot):
		return Vector2.ZERO
	return PadReader.shape(PadReader.right(device), GameConfig.LOOK_DEADZONE, GameConfig.STICK_FULL, GameConfig.LOOK_CURVE)


## Analógico direito para rolar textos nos menus (ignora o bloqueio).
func raw_look(slot: int) -> Vector2:
	var device := _devices[slot]
	return PadReader.shape(PadReader.right(device), GameConfig.STICK_DEADZONE, GameConfig.STICK_FULL) if device >= 0 else Vector2.ZERO


## R3: a câmera volta para trás do herói.
func look_reset_pressed(slot: int) -> bool:
	var device := _devices[slot]
	var down := device >= 0 and not is_blocked(slot) and Input.is_joy_button_pressed(device, JOY_BUTTON_RIGHT_STICK)
	var once: bool = down and not _look_reset_was.get(slot, false)
	_look_reset_was[slot] = down
	return once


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


## Jeitos de mostrar os botões nas dicas.
const STYLE_KEYBOARD := "keyboard"
const STYLE_XBOX := "xbox"
const STYLE_PLAYSTATION := "playstation"
## Controle da Sony: pelo fabricante (USB 054C) ou pelo nome que o sistema dá.
const SONY_VENDOR := 1356
const SONY_NAMES := ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]
## As dicas são escritas com os botões do Xbox; no PlayStation viram estes.
const PLAYSTATION_NAMES := {"A": "✕", "B": "○", "X": "□", "Y": "△", "LB": "L1", "RB": "R1", "LT": "L2", "RT": "R2",
	"Start": "Options", "START": "OPTIONS", "Back": "Share", "BACK": "SHARE"}
var _last_pad := NO_DEVICE
var _pad_words: RegEx


## Família do controle: STYLE_PLAYSTATION ou STYLE_XBOX (o resto usa os nomes do Xbox).
func pad_family(device: int) -> String:
	if Settings.pad_buttons != "auto":
		return Settings.pad_buttons
	if device < 0 or not Input.get_connected_joypads().has(device):
		return STYLE_XBOX
	var info := Input.get_joy_info(device)
	if int(info.get("vendor_id", 0)) == SONY_VENDOR:
		return STYLE_PLAYSTATION
	var joy_name := Input.get_joy_name(device).to_lower()
	for word: String in SONY_NAMES:
		if joy_name.contains(word):
			return STYLE_PLAYSTATION
	return STYLE_XBOX


## Como mostrar botões: para um jogador (slot), pelo aparelho dele; para a tela toda (slot -1),
## pelo último aparelho tocado.
## Jogando sozinho, o jogador também segue o último aparelho tocado (mesmo com a pausa aberta).
func prompt_style(slot := -1) -> String:
	var own := slot >= 0 and slot < _devices.size() and _devices[slot] != NO_DEVICE and active_slots().size() > 1
	var device := _devices[slot] if own else last_device
	return STYLE_KEYBOARD if device == KEYBOARD else pad_family(device)


## Família do último controle usado (para a coluna do controle na tela de controles).
func last_pad_family() -> String:
	var pads := _pads.usable()
	return pad_family(_last_pad if _last_pad != NO_DEVICE else (pads[0] if not pads.is_empty() else NO_DEVICE))


## Texto de dica certo para o aparelho: `pad` escrito com botões do Xbox, `keys` com teclas.
func prompt(pad: String, keys: String, slot := -1) -> String:
	var style := prompt_style(slot)
	if style == STYLE_KEYBOARD:
		return keys
	return pad_text(pad, style)


## Troca os botões do Xbox de um texto pelos da família (PlayStation: ✕ ○ □ △, L1/R1...).
func pad_text(text: String, family: String) -> String:
	if family != STYLE_PLAYSTATION:
		return text
	if _pad_words == null:
		_pad_words = RegEx.create_from_string("(?<![\\w])(%s)(?![\\w])" % "|".join(PLAYSTATION_NAMES.keys()))
	var out := ""
	var at := 0
	for found in _pad_words.search_all(text):
		out += text.substr(at, found.get_start() - at) + String(PLAYSTATION_NAMES[found.get_string()])
		at = found.get_end()
	return out + text.substr(at)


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
	return prompt(String(PAD_NAMES.get(action, "?")), String(KEY_NAMES.get(action, "?")), slot)


## Dica de botão para o que é da tela toda (avisos no mundo, menu): pelo último aparelho
## tocado; com teclado e controle juntos no sofá, os dois ("LB / F").
func hint(action: Action) -> String:
	var pad := pad_text(String(PAD_NAMES.get(action, "?")), last_pad_family())
	var keyboard := false
	var pads := false
	for slot in active_slots():
		if _devices[slot] == KEYBOARD:
			keyboard = true
		else:
			pads = true
	if keyboard and pads:
		return "%s / %s" % [pad, KEY_NAMES.get(action, "?")]
	return prompt(String(PAD_NAMES.get(action, "?")), String(KEY_NAMES.get(action, "?")))


## Troca "LB / F" (texto escrito com o botão do controle e a tecla) pelo certo para quem joga agora.
const PAIRS := {"LB / F": Action.PICKUP, "Back / I": Action.INVENTORY, "Y / E": Action.POTION, "RB / Q": Action.ARTIFACT}


func pickup_text(text: String) -> String:
	for pair: String in PAIRS:
		text = text.replace(pair, hint(PAIRS[pair]))
	return text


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
		var dpad := _pads.dpad(device)
		if dpad != Vector2.ZERO:
			return dpad.normalized()
		return PadReader.shape(PadReader.left(device), GameConfig.STICK_DEADZONE, GameConfig.STICK_FULL)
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
		return (KEYS.has(action) and (Input.is_physical_key_pressed(KEYS[action]) or _key_taps.has(KEYS[action]))) \
				or (MOUSE_BUTTONS.has(action) and (Input.is_mouse_button_pressed(MOUSE_BUTTONS[action]) or _mouse_taps.has(MOUSE_BUTTONS[action])))
	if JOY_BUTTONS.has(action):
		return _pads.is_down(device, JOY_BUTTONS[action])
	if JOY_TRIGGERS.has(action):
		return Input.get_joy_axis(device, JOY_TRIGGERS[action]) > 0.5
	return false


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	_pads.forget(device)
	_pads.refresh()
	if connected:
		# O programa que copia o controle abriu com o jogo rodando: quem estava na cópia passa ao original.
		for slot in active_slots():
			if _pads.is_copy(_devices[slot]):
				for pad in _pads.usable():
					if not _devices.has(pad):
						_switch(slot, pad)
						break
		return
	_menu_memory.erase(device)
	if last_device == device:
		last_device = KEYBOARD
		prompts_changed.emit()
	var slot := _devices.find(device)
	if slot == -1:
		return
	# Sozinho, o controle que caiu (bateria) não tira o herói do mundo: segue no outro controle ou no
	# teclado, e volta no primeiro toque quando ligar de novo.
	if active_slots().size() == 1:
		var others := Input.get_connected_joypads().filter(func(pad: int) -> bool: return not _pads.is_copy(pad))
		_switch(slot, others[0] if not others.is_empty() else KEYBOARD)
	else:
		leave(slot)


func _switch(slot: int, device: int) -> void:
	_devices[slot] = device
	last_device = device
	device_changed.emit(slot, device)
	prompts_changed.emit()
