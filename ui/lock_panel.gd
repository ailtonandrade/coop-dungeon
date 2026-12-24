class_name LockPanel
extends PanelContainer
## Terminal de tranca (estilo terminal velho de fósforo verde). Abre pelo LB / F perto de um
## portão com tranca de código ou de invasão (LoreGate.lock).
##
## Código: digita a chave (teclado) ou escolhe na grade (controle ou mouse; APAGAR e OK ficam nela).
## Chave que o grupo já leu em algum papel aparece anotada: Y (ou clique) preenche. Zero, O, D e Q
## valem o mesmo, porque se confundem no papel. Errou 3 vezes: trava uns segundos.
## Invasão: despejo de memória com palavras do mesmo tamanho; escolher uma mostra quantas letras
## estão no lugar certo ("semelhança"). 4 tentativas; acabou, o terminal tranca por um tempo.
## B / Esc sai.

signal close_requested
signal unlocked

const GREEN := Color(0.45, 1.0, 0.6)
const DIM := Color(0.45, 1.0, 0.6, 0.55)
const KEY_ROWS := ["0123456789", "ABCDEFGHIJ", "KLMNOPQRST", "UVWXYZ-"]
const KEY_SIZE := Vector2(58, 50)
const KEY_GAP := 4
## Letras que no papel parecem outra.
const LOOKALIKES := {"O": "0", "D": "0", "Q": "0", "I": "1"}
const MAX_WRONG := 3
const LOCKOUT := 8.0
const HACK_ATTEMPTS := 4
const HACK_LOCKOUT := 30.0
const HACK_ROWS := 12
const JUNK := "!@#$%&*()[]{}<>/\\|;:'\",.?=+_^~"
## Palavras do terminal (6 letras, sem acento, no clima do mundo).
const WORDS := ["ACESSO", "CODIGO", "MATRIZ", "SINAIS", "RACOES", "OPERAR", "PORTAO", "COFRES", "DIGITO",
	"VAZIOS", "SONHOS", "MEDICO", "DOENTE", "ESGOTO", "PRISAO", "TORRES", "CARGAS", "FILTRO", "BOMBAS",
	"ENXAME", "CORPOS", "FUMACA", "ESCUDO", "TRAVAS", "SOMBRA", "GRADES"]

## Bloqueio por portão (vale para todo o sofá até o tempo passar), em segundos do relógio.
static var _locked_until := {}

var slot := 0
var gate: Node
var mode := "codigo"

var _guard := 0.25
var _title: Label
var _status: Label
var _typed: LineEdit
var _key_buttons: Array[Button] = []
var _ok_button: Button
var _noted := ""
var _cursor := 0
var _wrong := 0
var _words: Array[String] = []
var _secret := ""
var _attempts := HACK_ATTEMPTS
var _word_buttons: Array[Button] = []
var _attempts_label: Label
var _log: Label


func open_for(p_slot: int, p_gate: Node) -> void:
	slot = p_slot
	gate = p_gate
	mode = String(gate.get("lock"))
	InputService.set_blocked(slot, true)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.015, 0.045, 0.025, 0.97)
	style.border_color = Color(0.3, 0.9, 0.5, 0.55)
	style.set_border_width_all(2)
	style.set_content_margin_all(22)
	add_theme_stylebox_override("panel", style)
	custom_minimum_size = Vector2(700, 0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	_title = _mono("", 22, GREEN)
	column.add_child(_title)
	if mode == "invasao":
		_build_hack(column)
	else:
		_build_code(column)
	_status = _mono("", 17, GREEN)
	column.add_child(_status)
	var hint := _mono("", 15, Color(GREEN, 0.8), true)
	column.add_child(hint)
	var pad := "Direcional escolhe · A tenta · B sai" if mode == "invasao" else ("Direcional anda · A digita · X apaga · Y usa a chave anotada · Start confirma · B sai" if not _noted.is_empty() else "Direcional anda · A digita · X apaga · Start confirma · B sai")
	var keys := "Clique numa palavra · Esc sai" if mode == "invasao" else "Digite a chave e Enter · Esc sai"
	var refresh := func() -> void: hint.text = InputService.prompt(Txt.t(pad), Txt.t(keys), slot)
	refresh.call()
	InputService.prompts_changed.connect(refresh)
	hint.tree_exiting.connect(func() -> void: InputService.prompts_changed.disconnect(refresh))
	Sound.play("ui_confirm")
	_refresh_lockout()


## Letra de terminal, com o zero cortado (não se confunde com O nem D).
static func _mono_font() -> SystemFont:
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Menlo", "monospace"])
	return mono


func _mono(text: String, size: int, color: Color, wrap := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", _mono_font())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _key() -> String:
	return String(gate.get("unlock_fact")) if is_instance_valid(gate) else ""


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func is_locked_out() -> bool:
	return _now() < float(_locked_until.get(_key(), 0.0))


## Código

func _build_code(column: VBoxContainer) -> void:
	_title.text = Txt.t("SINAPSE · TERMINAL DE MANUTENÇÃO\n> DIGITE A CHAVE DE SERVIÇO")
	_typed = LineEdit.new()
	_typed.add_theme_font_override("font", _mono_font())
	_typed.add_theme_font_size_override("font_size", 30)
	_typed.add_theme_color_override("font_color", GREEN)
	_typed.add_theme_color_override("caret_color", GREEN)
	var field := StyleBoxFlat.new()
	field.bg_color = Color(0.0, 0.0, 0.0, 0.6)
	field.border_color = Color(0.3, 0.9, 0.5, 0.4)
	field.set_border_width_all(1)
	field.set_content_margin_all(8)
	_typed.add_theme_stylebox_override("normal", field)
	_typed.add_theme_stylebox_override("focus", field)
	_typed.add_theme_stylebox_override("read_only", field)
	_typed.add_theme_color_override("font_uneditable_color", GREEN)
	_typed.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_typed.max_length = 24
	_typed.custom_minimum_size = Vector2(0, 54)
	_typed.text_submitted.connect(func(_text: String) -> void: submit_code())
	_typed.text_changed.connect(func(text: String) -> void:
		var upper := text.to_upper()
		if upper != text:
			var caret := _typed.caret_column
			_typed.text = upper
			_typed.caret_column = caret)
	column.add_child(_typed)
	_noted = _noted_code()
	if not _noted.is_empty():
		var note := _key_button(Txt.t("ANOTADO:  %s") % _noted, 0, use_noted)
		note.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
		column.add_child(note)
	for row in KEY_ROWS.size():
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", KEY_GAP)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_child(line)
		for character: String in KEY_ROWS[row]:
			_add_key(line, character, 1, _type.bind(character))
		if row == KEY_ROWS.size() - 1:
			_add_key(line, "←", 1, _erase)
			_ok_button = _add_key(line, "OK", 2, submit_code)
	InputService.prompts_changed.connect(_sync_device)
	tree_exiting.connect(func() -> void: InputService.prompts_changed.disconnect(_sync_device))
	_sync_device()


func _key_button(text: String, cells: int, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(KEY_SIZE.x * cells + KEY_GAP * maxi(cells - 1, 0), KEY_SIZE.y)
	button.add_theme_font_override("font", _mono_font())
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", GREEN)
	for state: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, _key_style(state != "normal"))
	button.pressed.connect(action)
	return button


func _add_key(line: Container, text: String, cells: int, action: Callable) -> Button:
	var button := _key_button(text, cells, action)
	line.add_child(button)
	_key_buttons.append(button)
	return button


static func _key_style(lit: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(GREEN, 0.9) if lit else Color(0.05, 0.13, 0.08, 0.9)
	style.border_color = Color(GREEN, 1.0 if lit else 0.25)
	style.set_border_width_all(1)
	return style


func _on_pad() -> bool:
	return InputService.device_of(slot) != InputService.KEYBOARD


## Trocou entre teclado e controle com o painel aberto: o campo de digitar e o cursor acompanham.
func _sync_device() -> void:
	if mode != "codigo" or _typed == null:
		return
	_typed.editable = not _on_pad()
	if _on_pad():
		_typed.release_focus()
	else:
		_typed.grab_focus.call_deferred()
	_show_cursor()


## A chave deste portão, se o grupo já sabe algum fato em que ela está escrita.
func _noted_code() -> String:
	var code := String(gate.get("code"))
	if code.is_empty():
		return ""
	var whole := RegEx.create_from_string("(?<!\\w)" + code.replace("-", "\\-") + "(?!\\w)")
	for id in Lore.known_facts():
		if whole.search(Lore.fact_title(id) + " " + Lore.fact_description(id)):
			return code
	return ""


## Preenche a chave anotada; falta só confirmar.
func use_noted() -> void:
	if _noted.is_empty() or is_locked_out():
		return
	_typed.text = _noted
	_typed.caret_column = _noted.length()
	_cursor = _key_buttons.find(_ok_button)
	Sound.play("ui_type")
	_show_cursor()


func _erase() -> void:
	if not _typed.text.is_empty():
		_typed.text = _typed.text.left(-1)
		_typed.caret_column = _typed.text.length()
		Sound.play("ui_back")


func _type(character: String) -> void:
	if is_locked_out() or _typed.text.length() >= _typed.max_length:
		return
	_typed.text += character
	_typed.caret_column = _typed.text.length()
	Sound.play("ui_type")


## Tira espaços e tracinhos, maiúsculo, e junta as letras que se confundem: "7d r alfa 9" vale "70-R-ALFA-9".
static func normalize(code: String) -> String:
	var plain := code.to_upper().replace(" ", "").replace("-", "").replace("_", "")
	for letter: String in LOOKALIKES:
		plain = plain.replace(letter, LOOKALIKES[letter])
	return plain


func submit_code() -> bool:
	if is_locked_out():
		Sound.play("ui_error")
		return false
	var right := normalize(_typed.text) == normalize(String(gate.get("code"))) and not normalize(_typed.text).is_empty()
	if right:
		_status.text = Txt.t("> CHAVE ACEITA. DESTRAVANDO...")
		Sound.play("container_open")
		_finish()
		return true
	_wrong += 1
	_typed.text = ""
	Sound.play("ui_error")
	if _wrong >= MAX_WRONG:
		_wrong = 0
		_locked_until[_key()] = _now() + LOCKOUT
		_refresh_lockout()
	else:
		_status.text = Txt.t("> CHAVE INVÁLIDA (%d/%d)") % [_wrong, MAX_WRONG]
	return false


## Invasão

func _build_hack(column: VBoxContainer) -> void:
	_title.text = Txt.t("SINAPSE · NÚCLEO-7 · ACESSO RESTRITO\n> SENHA NECESSÁRIA")
	_attempts_label = _mono("", 17, GREEN)
	column.add_child(_attempts_label)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var pool: Array = WORDS.duplicate()
	pool.shuffle()
	for i in mini(HACK_ROWS, pool.size()):
		_words.append(String(pool[i]))
	_secret = _words[rng.randi_range(0, _words.size() - 1)]
	var rows := HBoxContainer.new()
	rows.add_theme_constant_override("separation", 18)
	column.add_child(rows)
	var dump := VBoxContainer.new()
	dump.add_theme_constant_override("separation", 2)
	rows.add_child(dump)
	var address := rng.randi_range(0xF000, 0xFA00)
	for word in _words:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		dump.add_child(row)
		row.add_child(_mono("0x%04X  " % address, 17, DIM))
		address += 12
		row.add_child(_mono(_junk(rng, rng.randi_range(2, 6)), 17, DIM))
		var button := Button.new()
		button.text = word
		button.flat = true
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_override("font", _mono_font())
		button.add_theme_font_size_override("font_size", 17)
		button.add_theme_color_override("font_color", GREEN)
		button.add_theme_color_override("font_hover_color", Color.BLACK)
		var hover := StyleBoxFlat.new()
		hover.bg_color = GREEN
		button.add_theme_stylebox_override("hover", hover)
		button.pressed.connect(try_word.bind(word))
		row.add_child(button)
		_word_buttons.append(button)
		row.add_child(_mono(_junk(rng, rng.randi_range(2, 6)), 17, DIM))
	_log = _mono("", 16, GREEN, true)
	_log.custom_minimum_size = Vector2(240, 0)
	_log.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_log.size_flags_vertical = Control.SIZE_FILL
	rows.add_child(_log)
	_update_attempts()
	if InputService.device_of(slot) != InputService.KEYBOARD:
		_show_cursor()


func _junk(rng: RandomNumberGenerator, count: int) -> String:
	var text := ""
	for i in count:
		text += JUNK[rng.randi_range(0, JUNK.length() - 1)]
	return text


## Letras iguais na mesma posição.
static func likeness(a: String, b: String) -> int:
	var same := 0
	for i in mini(a.length(), b.length()):
		if a[i] == b[i]:
			same += 1
	return same


func try_word(word: String) -> bool:
	if is_locked_out() or _attempts <= 0:
		Sound.play("ui_error")
		return false
	if word == _secret:
		_log.text += Txt.t("\n> %s\n> ACESSO LIBERADO") % word
		Sound.play("container_open")
		_finish()
		return true
	_attempts -= 1
	_log.text += Txt.t("\n> %s\n> NEGADO. SEMELHANÇA %d/%d") % [word, likeness(word, _secret), _secret.length()]
	Sound.play("ui_error")
	for button in _word_buttons:
		if button.text == word:
			button.disabled = true
	if _attempts <= 0:
		_locked_until[_key()] = _now() + HACK_LOCKOUT
		_refresh_lockout()
	_update_attempts()
	return false


func _update_attempts() -> void:
	if _attempts_label:
		_attempts_label.text = Txt.t("TENTATIVAS RESTANTES: ") + "■ ".repeat(_attempts).strip_edges()


## Comum

func _finish() -> void:
	unlocked.emit()
	var fact := String(gate.get("unlock_fact"))
	if not fact.is_empty():
		Lore.learn([fact], "terminal|" if String(gate.get("lock")) == "invasao" else "porta|")
	get_tree().create_timer(0.9).timeout.connect(func() -> void:
		if is_inside_tree():
			close_requested.emit())


func _refresh_lockout() -> void:
	if _status == null:
		return
	if is_locked_out():
		_status.text = Txt.t("> TERMINAL TRAVADO. AGUARDE %d s") % ceili(float(_locked_until[_key()]) - _now())


func _exit_tree() -> void:
	InputService.set_blocked(slot, false)


func _buttons() -> Array[Button]:
	return _word_buttons if mode == "invasao" else _key_buttons


func _show_cursor() -> void:
	var list := _buttons()
	for i in list.size():
		var on := i == _cursor and _on_pad()
		list[i].add_theme_color_override("font_color", Color.BLACK if on else GREEN)
		if mode == "invasao":
			var style := StyleBoxFlat.new()
			style.bg_color = GREEN if on else Color(0, 0, 0, 0)
			list[i].add_theme_stylebox_override("normal", style)
		else:
			list[i].add_theme_stylebox_override("normal", _key_style(on))


func _physics_process(delta: float) -> void:
	if not InputService.is_active(slot):
		return
	if is_locked_out():
		_refresh_lockout()
	elif _status and _status.text.begins_with("> TERMINAL TRAVADO"):
		_status.text = ""
		if mode == "invasao":
			_reset_hack()
	_guard -= delta
	if _guard > 0.0:
		return
	if InputService.back_just_pressed(slot) and not (_typed and _typed.has_focus()):
		close_requested.emit()
		return
	if InputService.device_of(slot) == InputService.KEYBOARD:
		return
	var list := _buttons()
	if list.is_empty():
		return
	var dir := InputService.menu_step(slot)
	if dir != Vector2i.ZERO:
		_move(dir)
	if InputService.raw_just_pressed(slot, InputService.Action.JUMP):
		list[_cursor].pressed.emit()
	if mode == "codigo":
		if InputService.raw_just_pressed(slot, InputService.Action.MELEE):
			_erase()
		if InputService.raw_just_pressed(slot, InputService.Action.POTION):
			use_noted()
		if InputService.raw_just_pressed(slot, InputService.Action.PAUSE):
			submit_code()


func _move(dir: Vector2i) -> void:
	var list := _buttons()
	if mode == "invasao":
		_cursor = wrapi(_cursor + dir.y + dir.x, 0, list.size())
	else:
		_cursor = _next_key(dir)
	Sound.play("ui_move")
	_show_cursor()


## Tecla ao lado (dando a volta na linha) ou a mais próxima na linha de cima/baixo (dando a volta).
func _next_key(dir: Vector2i) -> int:
	var here := _key_buttons[_cursor]
	var lines := here.get_parent().get_parent().get_children().filter(func(node: Node) -> bool: return node is HBoxContainer)
	var line := here.get_parent()
	if dir.x != 0:
		return _key_buttons.find(line.get_child(wrapi(here.get_index() + dir.x, 0, line.get_child_count())))
	var target: Node = lines[wrapi(lines.find(line) + dir.y, 0, lines.size())]
	var best: Button = target.get_child(0)
	var center := here.get_global_rect().get_center().x
	for key: Button in target.get_children():
		if absf(key.get_global_rect().get_center().x - center) < absf(best.get_global_rect().get_center().x - center):
			best = key
	return _key_buttons.find(best)


## Depois do bloqueio, a memória embaralha: palavras e senha novas.
func _reset_hack() -> void:
	close_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE \
			and InputService.device_of(slot) == InputService.KEYBOARD:
		get_viewport().set_input_as_handled()
		close_requested.emit()
