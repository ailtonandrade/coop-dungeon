extends VBoxContainer
## Páginas com abas em cima, iguais no pause e nas configurações do menu principal.
## Troca clicando na aba, com LB/RB em qualquer controle ou Q/E no teclado
## (InputService.menu_tab_step). Ao trocar, o foco vai para o primeiro item da página: o
## direcional anda por ela e o A confirma sem precisar do mouse.

var current := ""
var _bar: HBoxContainer
var _pages := {}  # nome -> página
var _tabs := {}  # nome -> botão da aba


func _init() -> void:
	add_theme_constant_override("separation", 12)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 8)
	add_child(_bar)
	# Marcadores nas pontas: LB/RB (L1/R1) no controle, Q/E no teclado.
	_bar.add_child(_edge("LB", "Q"))
	_bar.add_child(_edge("RB", "E"))


## Põe uma página; a primeira fica aberta.
func add_page(title: String, page: Control) -> void:
	add_child(page)
	var tab := Button.new()
	tab.text = title
	tab.toggle_mode = true
	tab.custom_minimum_size = Vector2(0, 50)
	tab.add_theme_font_size_override("font_size", 21)
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.pressed.connect(show_page.bind(title))
	_bar.add_child(tab)
	_bar.move_child(tab, _bar.get_child_count() - 2)
	_pages[title] = page
	_tabs[title] = tab
	if current.is_empty():
		show_page(title, false)


func show_page(title: String, focus := true) -> void:
	for key: String in _pages:
		(_pages[key] as Control).visible = key == title
		(_tabs[key] as Button).set_pressed_no_signal(key == title)
	current = title
	if focus:
		focus_page()


## Próxima (+1) ou anterior (-1), dando a volta.
func step(direction: int) -> void:
	var names := _pages.keys()
	show_page(names[wrapi(names.find(current) + direction, 0, names.size())])
	Sound.play("ui_move")


## Foco no primeiro item da página aberta (página sem nada para apertar: na própria aba).
func focus_page() -> void:
	var page: Control = _pages[current]
	var target: Control = page.call("first_focus") if page.has_method("first_focus") else _first_focusable(page)
	if target == null or not target.is_visible_in_tree():
		target = _tabs[current]
	target.grab_focus.call_deferred()


static func _edge(pad: String, key: String) -> Label:
	var edge := UiSkin.prompt(pad, key, 15, UiSkin.DIM, "Bold", 3)
	edge.custom_minimum_size = Vector2(30, 0)
	edge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	edge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return edge


static func _first_focusable(root: Control) -> Control:
	for node in root.find_children("*", "Control", true, false):
		var control := node as Control
		if control.focus_mode == Control.FOCUS_ALL and control.is_visible_in_tree() \
				and not (control is BaseButton and (control as BaseButton).disabled):
			return control
	return null


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var direction := InputService.menu_tab_step(event)
	if direction != 0:
		step(direction)
		get_viewport().set_input_as_handled()
