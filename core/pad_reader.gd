extends RefCounted
## Leitura crua dos controles, para o InputService:
## - Cópias: programas como DS4Windows e Steam criam um controle de Xbox virtual que repete o de verdade.
##   O jogo via os dois e cada toque valia duas vezes. A cópia é ignorada enquanto o original está ligado.
## - Analógicos: zona morta redonda, fundo de escala (muito controle não chega a 1.0) e curva.
## - Direção de menu: um passo por vez, sem diagonal, repetindo se segurar.

## Fabricante:modelo que esses programas usam no controle virtual (Xbox 360 e Steam).
const COPY_IDS := ["1118:654", "10462:4607"]
## O toque da cópia chega junto com o do original (s).
const MATCH_WINDOW := 0.2
## Tantos toques sem par, e nenhum com par: é um controle de verdade, de outra pessoa.
const MISSES_TO_FREE := 2

const MENU_ENTER := 0.55
const MENU_LEAVE := 0.35
const MENU_DELAY := 0.34
const MENU_RATE := 0.11

var _copies: Array[int] = []
var _confirmed := {}
var _misses := {}
var _free := {}
## Controle -> {botão: quando foi apertado}.
var _pressed_at := {}
## Toques de cópias esperando o par: [controle, botão, quando].
var _waiting: Array = []


static func _id(device: int) -> String:
	var info := Input.get_joy_info(device)
	return "%d:%d" % [int(info.get("vendor_id", 0)), int(info.get("product_id", 0))]


## Refaz a lista de cópias (controle ligou, desligou ou provou que é de verdade).
func refresh() -> void:
	var ids := {}
	for device in Input.get_connected_joypads():
		ids[device] = _id(device)
	_copies = copies_in(ids, _free)


## `ids`: controle -> "fabricante:modelo". Só há cópia se houver um original de outro modelo.
static func copies_in(ids: Dictionary, freed := {}) -> Array[int]:
	var originals := ids.values().filter(func(id: String) -> bool: return id not in COPY_IDS).size()
	var found: Array[int] = []
	for device: int in ids:
		# Cada original tem no máximo uma cópia.
		if ids[device] in COPY_IDS and not freed.has(device) and found.size() < originals:
			found.append(device)
	return found


func is_copy(device: int) -> bool:
	return device in _copies


func forget(device: int) -> void:
	for memory: Dictionary in [_confirmed, _misses, _free, _pressed_at]:
		memory.erase(device)
	_waiting = _waiting.filter(func(entry: Array) -> bool: return entry[0] != device)


func note_press(device: int, button: int, now: float) -> void:
	if not _pressed_at.has(device):
		_pressed_at[device] = {}
	_pressed_at[device][button] = now
	# Confere na hora, dos dois lados: apertando rápido, o toque seguinte apagaria este da memória.
	if is_copy(device):
		if _confirmed.has(device):
			return
		for other: int in _pressed_at:
			if other != device and not is_copy(other) and now - float(_pressed_at[other].get(button, -INF)) <= MATCH_WINDOW:
				_confirmed[device] = true
				return
		_waiting.append([device, button, now])
		return
	for entry: Array in _waiting:
		if entry[1] == button and now - float(entry[2]) <= MATCH_WINDOW:
			_confirmed[entry[0]] = true


## Confere os toques das cópias. Devolve true se alguma provou ser um controle de verdade.
func check_copies(now: float) -> bool:
	var changed := false
	while not _waiting.is_empty() and now - float(_waiting[0][2]) > MATCH_WINDOW:
		var entry: Array = _waiting.pop_front()
		var device: int = entry[0]
		if not _confirmed.has(device):
			_misses[device] = int(_misses.get(device, 0)) + 1
			if _misses[device] >= MISSES_TO_FREE:
				_free[device] = true
				changed = true
	if changed:
		refresh()
	return changed


## Controles que valem, incluindo os simulados pelos testes (só mandam eventos).
func usable() -> Array[int]:
	var list: Array[int] = []
	for device: int in Input.get_connected_joypads() + _pressed_at.keys():
		if not is_copy(device) and not list.has(device):
			list.append(device)
	return list


## Analógico com zona morta redonda; de `full` para cima já vale tudo. `curve` > 1: mais fino no começo.
static func shape(stick: Vector2, dead: float, full: float, curve := 1.0) -> Vector2:
	var amount := stick.length()
	if amount <= dead:
		return Vector2.ZERO
	return stick / amount * pow(clampf(inverse_lerp(dead, full, amount), 0.0, 1.0), curve)


static func left(device: int) -> Vector2:
	return Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))


static func right(device: int) -> Vector2:
	return Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))


## Toques desde a última leitura: apertou e soltou dentro do mesmo quadro (PC engasgando) também vale.
var _taps := {}


func note_tap(device: int, button: int) -> void:
	_taps[Vector2i(device, button)] = true


func clear_taps() -> void:
	_taps.clear()


func is_down(device: int, button: int) -> bool:
	return Input.is_joy_button_pressed(device, button as JoyButton) or _taps.has(Vector2i(device, button))


func dpad(device: int) -> Vector2:
	return Vector2(
		float(is_down(device, JOY_BUTTON_DPAD_RIGHT)) - float(is_down(device, JOY_BUTTON_DPAD_LEFT)),
		float(is_down(device, JOY_BUTTON_DPAD_DOWN)) - float(is_down(device, JOY_BUTTON_DPAD_UP)))


## Direção de menu de um aparelho, com memória: um eixo só, e folga entre ligar e desligar para o
## analógico tremendo no limite não andar várias casas.
class MenuStep:
	var _dir := Vector2i.ZERO
	var _repeat := 0.0
	## Espera soltar antes de valer (a tela abriu com o analógico já inclinado).
	var hold := false

	func read(value: Vector2, delta: float) -> Vector2i:
		var dir := _direction(value)
		if hold:
			hold = dir != Vector2i.ZERO
			_dir = dir
			_repeat = MENU_DELAY
			return Vector2i.ZERO
		if dir == Vector2i.ZERO:
			_dir = dir
			return dir
		if dir != _dir:
			_dir = dir
			_repeat = MENU_DELAY
			return dir
		_repeat -= delta
		if _repeat > 0.0:
			return Vector2i.ZERO
		_repeat = MENU_RATE
		return dir

	func _direction(value: Vector2) -> Vector2i:
		# Já indo num eixo: continua nele até soltar ou o outro passar com folga.
		var along := absf(value.x) if _dir.x != 0 else absf(value.y)
		var across := absf(value.y) if _dir.x != 0 else absf(value.x)
		if _dir != Vector2i.ZERO and along > MENU_LEAVE and across < along + 0.15:
			return Vector2i(signi(roundi(signf(value.x))), 0) if _dir.x != 0 else Vector2i(0, signi(roundi(signf(value.y))))
		if maxf(absf(value.x), absf(value.y)) < MENU_ENTER:
			return Vector2i.ZERO
		return Vector2i(int(signf(value.x)), 0) if absf(value.x) > absf(value.y) else Vector2i(0, int(signf(value.y)))
