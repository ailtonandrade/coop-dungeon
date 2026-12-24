extends CanvasLayer
## Tela de carregamento ao entrar no mundo: fundo escuro, engrenagem girando, dica do ferro-velho
## e barra de progresso. Fica por cima de tudo até o mundo estar de pé.
##
## Etapas:
## 1. carrega em segundo plano a cena do mundo (a tela continua animando);
## 2. troca para o mundo e espera tudo ficar pronto: o streamer montar os blocos em volta do
##    jogador, o herói desta máquina entrar e nenhum sistema estar no grupo PENDING_GROUP;
## 3. segura alguns quadros (sombras e materiais compilando) e some num esmaecer.
##
## Sistema que monta algo devagar ao entrar no mundo (missões, interface, escombros...) e não
## quer aparecer pela metade: entra no grupo PENDING_GROUP no _ready e sai quando terminar. A
## tela espera todos (até TIMEOUT), sem precisar saber quem são.
##
## Sem class_name de propósito: é chamada pelo caminho (NetService), e assim funciona mesmo
## quando o editor ainda não registrou classes novas depois de um git pull.

const TIPS := [
	"Cada arma de fogo gasta a própria munição: prego, 9mm, rifle ou cartucho. Fique de olho no contador.",
	"Segure LB + RB para abrir o modo de construção perto do terminal da sua base.",
	"O mapa completo abre no M ou no direcional ◀: mostra missões, bases e quem está por perto.",
	"Granada é para grupo: espere os bichos se juntarem antes de arremessar.",
	"Material de base (lata, madeira, fibra de vidro) cai dos inimigos e das pilhas de sucata.",
	"O que você constrói fica salvo no mundo. Os amigos que entrarem veem tudo igual.",
	"Robô da Sinapse não tem medo: tem bateria. Quebre a distância e ataque pelos lados.",
	"No sofá, cada controle aperta Start para entrar com o próprio personagem.",
	"Diários e papéis no chão contam o que aconteceu. Alguns começam missões.",
	"Correndo para trás você ainda atira: o tronco segue a mira, as pernas seguem o caminho.",
	"Rodovia interditada não é enfeite: o que vem de lá não volta para a vila.",
	"O ferro-velho fica no fim da rua sem saída. Quem entra sem ferramenta sai sem nada.",
	"Barra de vida baixa? Afaste-se, beba e volte. Morrer custa tempo, não paciência.",
	"Chuva apaga o barulho dos passos. Ótima hora para chegar de mansinho.",
	"No terminal da base dá para guardar o que não cabe na mochila.",
	"Raridade aparece no brilho do item no chão: quanto mais forte, melhor a peça.",
]
const TIP_SECONDS := 7.0
## Desiste de esperar o mundo depois disso (nunca prende o jogador na tela).
const TIMEOUT := 45.0
## Grupo de quem ainda está montando algo (a tela espera o grupo esvaziar).
const PENDING_GROUP := "load_pending"
## Espera no máximo isso pelo herói desta máquina entrar (sem controle escolhido, não entra).
const PLAYER_WAIT := 4.0
const SETTLE_FRAMES := 30
## Quadro abaixo disso conta como fluido (~25 fps).
const SMOOTH_FRAME := 0.04
## Espera no máximo isso pelo jogo ficar fluido.
const SETTLE_MAX := 20.0

static var _current: CanvasLayer

var _scene := ""
var _stage := 0
var _paths: Array[String] = []
## Blocos já carregados ficam seguros aqui até o mundo nascer (o cache não os solta).
var _held: Array[Resource] = []
var _shown := 0.0
var _target := 0.0
var _time := 0.0
var _tip_time := 0.0
var _tip := 0
var _settle := 0
var _settle_time := 0.0
var _world_time := 0.0
var _fade := 1.0
var _canvas: Control
var _status: Label
var _percent: Label
var _tip_label: Label


## Leva para `scene` (o mundo) com a tela de carregamento.
static func go(tree: SceneTree, scene: String) -> void:
	if is_instance_valid(_current):
		return
	var screen: CanvasLayer = (load("res://ui/loading_screen.gd") as GDScript).new()
	screen.set("_scene", scene)
	tree.root.add_child(screen)
	_current = screen


static func is_active() -> bool:
	return is_instance_valid(_current)


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tip = randi() % TIPS.size()
	_build()
	_paths.append(_scene)
	for path in _paths:
		ResourceLoader.load_threaded_request(path)


func _build() -> void:
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.draw.connect(_paint)
	add_child(_canvas)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 64)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(margin)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(column)
	var title := UiSkin.title("CORRUMPTED", 54)
	column.add_child(title)
	column.add_child(UiSkin.label(Txt.t("Ferro-velho do fim do mundo"), 16, UiSkin.DIM))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	var tip_box := VBoxContainer.new()
	tip_box.custom_minimum_size = Vector2(0, 110)
	tip_box.add_theme_constant_override("separation", 6)
	column.add_child(tip_box)
	tip_box.add_child(UiSkin.label(Txt.t("DICA"), 15, UiSkin.BRASS, "Bold"))
	_tip_label = UiSkin.label("", 20, UiSkin.TEXT, "Regular", 4)
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.custom_minimum_size = Vector2(420, 0)
	_tip_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip_box.add_child(_tip_label)
	var bottom := HBoxContainer.new()
	bottom.custom_minimum_size = Vector2(0, 52)
	column.add_child(bottom)
	_status = UiSkin.label("", 16, UiSkin.DIM)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(_status)
	_percent = UiSkin.label("0%", 16, UiSkin.AMBER, "Bold")
	bottom.add_child(_percent)
	_show_tip()


func _show_tip() -> void:
	_tip_label.text = InputService.pad_text(Txt.t(TIPS[_tip]), InputService.last_pad_family())


func _process(delta: float) -> void:
	_time += delta
	_tip_time += delta
	if _tip_time > TIP_SECONDS:
		_tip_time = 0.0
		_tip = (_tip + 1) % TIPS.size()
		_show_tip()
	match _stage:
		0:
			_status.text = Txt.t("Abrindo o portão do ferro-velho...")
			_loading_files()
		1:
			_status.text = Txt.t("Montando o terreno e a vizinhança...")
			_building_world()
		2:
			_status.text = Txt.t("Acendendo os postes...")
			# Só sai quando o jogo estiver fluido: SETTLE_FRAMES quadros seguidos rápidos
			# (materiais compilando, caminhos e escombros montando deixam os primeiros lentos).
			_settle = _settle + 1 if delta < SMOOTH_FRAME else 0
			_settle_time += delta
			_target = maxf(_target, 0.9 + 0.1 * float(_settle) / SETTLE_FRAMES)
			if _settle >= SETTLE_FRAMES or _settle_time > SETTLE_MAX:
				_stage = 3
		3:
			_target = 1.0
			if _shown > 0.995:
				_fade -= delta * 2.5
				_canvas.modulate.a = clampf(_fade, 0.0, 1.0)
				if _fade <= 0.0:
					_held.clear()
					queue_free()
					return
	# Demorou demais: entra no mundo do jeito que estiver (nunca prende na tela nem no menu).
	if _time > TIMEOUT and _stage == 0:
		_stage = 1
		get_tree().change_scene_to_file(_scene)
	elif _time > TIMEOUT * 1.5 and _stage < 3:
		_stage = 3
	_shown = move_toward(_shown, _target, delta * 0.8)
	_shown = lerpf(_shown, _target, minf(delta * 4.0, 1.0))
	_percent.text = "%d%%" % int(round(_shown * 100.0))
	_canvas.queue_redraw()


func _loading_files() -> void:
	var total := 0.0
	var done := true
	for path in _paths:
		var progress := []
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		match status:
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				done = false
				total += float(progress[0]) if not progress.is_empty() else 0.0
			_:
				total += 1.0
	# O carregador avisa o progresso aos saltos: a barra anda devagar entre um e outro.
	_target = maxf(0.5 * total / maxf(_paths.size(), 1.0), minf(0.45, _time * 0.035))
	if not done:
		return
	var world: PackedScene = null
	for path in _paths:
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_LOADED:
			continue
		var resource := ResourceLoader.load_threaded_get(path)
		if path == _scene:
			world = resource as PackedScene
		else:
			_held.append(resource)
	if world == null:
		push_error("Mundo não carregou: %s" % _scene)
		world = load(_scene)
	_stage = 1
	get_tree().change_scene_to_packed(world)


func _building_world() -> void:
	var streamer := get_tree().get_first_node_in_group("world_streamer")
	if streamer == null:
		_target = 0.52
		return
	_world_time += get_process_delta_time()
	var loaded: int = streamer.loaded_keys().size()
	var pending: int = streamer._loading.size()
	_target = 0.52 + 0.38 * float(loaded) / maxf(loaded + pending, 1.0)
	if loaded == 0 or streamer.is_busy():
		return
	var tree := get_tree()
	if tree.get_nodes_in_group("players").is_empty() and _world_time < PLAYER_WAIT:
		_status.text = Txt.t("Chamando o seu personagem...")
		return
	if tree.has_group(PENDING_GROUP) and not tree.get_nodes_in_group(PENDING_GROUP).is_empty():
		_status.text = Txt.t("Arrumando as últimas coisas...")
		return
	_stage = 2


## Fundo, linhas de monitor velho, engrenagem girando e a barra.
func _paint() -> void:
	var size := _canvas.size
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), UiSkin.INK)
	# Brilho baixo de ferrugem vindo de baixo.
	var glow := 24
	for i in glow:
		var t := float(i) / glow
		var band := Rect2(0, size.y * (0.55 + 0.45 * t), size.x, size.y * 0.45 / glow + 1.0)
		_canvas.draw_rect(band, Color(UiSkin.RUST, 0.05 * t))
	var y := 0.0
	while y < size.y:
		_canvas.draw_rect(Rect2(0, y, size.x, 1), Color(1, 1, 1, 0.018))
		y += 4.0
	_gear(Vector2(size.x - 170, size.y * 0.42), 92.0, _time * 0.35, Color(UiSkin.BRASS, 0.22))
	_gear(Vector2(size.x - 290, size.y * 0.42 + 112), 52.0, -_time * 0.62 + 0.2, Color(UiSkin.BRASS, 0.14))
	# Barra: trilho escuro, preenchimento de latão, ponta acesa.
	var bar := Rect2(64, size.y - 64 - 8, size.x - 128, 8)
	_canvas.draw_rect(bar.grow(2), Color(UiSkin.BRASS, 0.18), false, 1.0)
	_canvas.draw_rect(bar, Color(0.1, 0.1, 0.11))
	var fill := Rect2(bar.position, Vector2(bar.size.x * _shown, bar.size.y))
	_canvas.draw_rect(fill, UiSkin.BRASS.darkened(0.15))
	if fill.size.x > 3.0:
		_canvas.draw_rect(Rect2(fill.end.x - 3, bar.position.y - 2, 3, bar.size.y + 4), UiSkin.AMBER)
	# Marcas de régua no trilho.
	for i in range(1, 20):
		var x := bar.position.x + bar.size.x * i / 20.0
		_canvas.draw_line(Vector2(x, bar.end.y + 4), Vector2(x, bar.end.y + (9 if i % 5 == 0 else 6)), Color(UiSkin.DIM, 0.35), 1.0)


func _gear(center: Vector2, radius: float, angle: float, color: Color) -> void:
	var teeth := 12
	var points := PackedVector2Array()
	for i in teeth * 4:
		var a := angle + TAU * i / (teeth * 4.0)
		var r := radius if (i % 4) < 2 else radius * 0.82
		points.append(center + Vector2(cos(a), sin(a)) * r)
	points.append(points[0])
	_canvas.draw_polyline(points, color, 3.0, true)
	_canvas.draw_arc(center, radius * 0.38, 0.0, TAU, 32, color, 3.0, true)
	for i in 4:
		var a := angle + TAU * i / 4.0
		_canvas.draw_line(center + Vector2(cos(a), sin(a)) * radius * 0.38, center + Vector2(cos(a), sin(a)) * radius * 0.78, color, 3.0, true)
