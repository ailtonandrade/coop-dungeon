class_name Minimap
extends Control
## Minimapa: uma câmera de cima (ortográfica) desenha o terreno num SubViewport de tempos em
## tempos (TERRAIN_REDRAW); a cada quadro essa imagem desliza e gira para a vista atual, então o
## mapa anda liso sem desenhar o mundo de novo a cada quadro. Por cima vão os marcadores (heróis com a cor de cada um, inimigos em vermelho).
## Modo câmera (padrão): gira junto com a câmera, então o que está pra cima na tela está pra
## cima no mapa (na isométrica e na câmera atrás do herói). Modo fixo: norte pra cima.
## Segue o centro dos jogadores desta máquina, como a câmera principal.

const SIZE := 260
## Metros mostrados de uma borda à outra.
const RANGE := 44.0
## Camada de render só para o mundo; o rótulo P1-P4 dos heróis fica fora do minimapa.
const WORLD_LAYER := 1
const ENEMY_COLOR := Color(1.0, 0.25, 0.2)
const QUEST_COLOR := Color(1.0, 0.8, 0.28)
## Largura da moldura de metal em volta do mapa.
const FRAME := 9
## O terreno é desenhado numa área este tanto maior que a mostrada: entre um desenho e outro a
## imagem desliza e gira (a cada quadro) sem a borda vazia aparecer (√2 cobre o giro).
const TERRAIN_PAD := 1.5
## A cada quantos segundos o terreno é desenhado de novo, por qualidade gráfica (o mundo
## desenhado de novo pesa; os marcadores e o deslize da imagem são a cada quadro).
const TERRAIN_REDRAW := {"minima": 0.25, "baixa": 0.2, "media": 0.1, "alta": 0.05, "ultra": 0.05}

var _viewport: SubViewport
var _camera: Camera3D
var _terrain: TextureRect
var _markers: Control
var _focus := Vector3.ZERO
var _yaw := 0.0
var _redraw_wait := 0.0
## Onde e com que giro o terreno atual foi desenhado.
var _drawn_focus := Vector3.ZERO
var _drawn_yaw := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var inner := SIZE - FRAME * 2
	var drawn := roundi(inner * TERRAIN_PAD)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(drawn, drawn)
	_viewport.positional_shadow_atlas_size = 0
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = RANGE * TERRAIN_PAD
	_camera.far = 200.0
	_camera.cull_mask = WORLD_LAYER
	_viewport.add_child(_camera)

	# Janela do mapa (recorta) com a imagem do terreno, que desliza e gira dentro dela.
	var window := Control.new()
	window.position = Vector2(FRAME, FRAME)
	window.size = Vector2(inner, inner)
	window.clip_contents = true
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.modulate = Color(1, 1, 1, 0.85)
	add_child(window)
	_terrain = TextureRect.new()
	_terrain.texture = _viewport.get_texture()
	_terrain.size = Vector2(drawn, drawn)
	_terrain.pivot_offset = Vector2(drawn, drawn) / 2.0
	_terrain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.add_child(_terrain)

	_markers = Control.new()
	_markers.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_markers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_markers.draw.connect(_draw_markers)
	add_child(_markers)


func _process(delta: float) -> void:
	var local := _local_players()
	if not local.is_empty():
		var center := Vector3.ZERO
		for player in local:
			center += player.global_position
		_focus = _focus.lerp(center / local.size(), 1.0 - exp(-8.0 * delta))
	var target_yaw := 0.0
	if Settings.minimap_mode != "fixed":
		target_yaw = deg_to_rad(InputService.view_yaw_deg)
	_yaw = lerp_angle(_yaw, target_yaw, 1.0 - exp(-10.0 * delta))
	_redraw_wait -= delta
	if _redraw_wait <= 0.0:
		_redraw_wait = float(TERRAIN_REDRAW.get(Settings.graphics_quality, 0.1))
		# Olhando reto pra baixo; girar em Y define o que fica "pra cima" no mapa.
		_drawn_focus = _focus
		_drawn_yaw = _yaw
		_camera.rotation = Vector3(-PI / 2.0, _drawn_yaw, 0.0)
		_camera.global_position = _drawn_focus + Vector3.UP * 80.0
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	# A imagem desenhada vai para onde o centro dela está agora, girada pelo que a vista girou.
	var center_on_map := _to_map(_drawn_focus) - Vector2(FRAME, FRAME)
	_terrain.position = center_on_map - _terrain.size / 2.0
	_terrain.rotation = _yaw - _drawn_yaw
	_markers.queue_redraw()


## Base da vista atual (de cima, girada pelo `_yaw`): x é a direita do mapa, y o "pra cima".
func _view_basis() -> Basis:
	return Basis.from_euler(Vector3(-PI / 2.0, _yaw, 0.0))


## Posição no mapa (pixels) de um ponto do mundo.
func _to_map(world_pos: Vector3) -> Vector2:
	var rel := world_pos - _focus
	var basis := _view_basis()
	var scale_px := (SIZE - FRAME * 2) / RANGE
	return Vector2(SIZE, SIZE) / 2.0 + Vector2(rel.dot(basis.x), -rel.dot(basis.y)) * scale_px


func _direction_on_map(world_dir: Vector3) -> Vector2:
	var basis := _view_basis()
	return Vector2(world_dir.dot(basis.x), -world_dir.dot(basis.y)).normalized()


func _draw_markers() -> void:
	var inner := Rect2(Vector2(FRAME + 3, FRAME + 3), Vector2(SIZE - FRAME * 2 - 6, SIZE - FRAME * 2 - 6))
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var point := _to_map(enemy.global_position)
		if inner.has_point(point):
			_markers.draw_circle(point, 4.0, ENEMY_COLOR)
	for player: Player in get_tree().get_nodes_in_group("players"):
		var point := _to_map(player.global_position).clamp(inner.position, inner.end)
		var color := GameConfig.PLAYER_COLORS[player.index]
		if player.is_downed():
			_markers.draw_arc(point, 7.0, 0.0, TAU, 16, color, 2.0)
			continue
		var forward := _direction_on_map(-player.global_basis.z)
		var side := Vector2(-forward.y, forward.x)
		var tip := point + forward * 11.0
		var points := PackedVector2Array([tip, point - forward * 6.0 + side * 7.0, point - forward * 6.0 - side * 7.0])
		_markers.draw_colored_polygon(points, color)
		_markers.draw_polyline(PackedVector2Array([points[0], points[1], points[2], points[0]]), Color.BLACK, 1.5)
	_draw_bases(inner)
	_draw_quest_targets(inner)
	_draw_frame()
	# Norte: na moldura (no contorno do mapa), girando em volta quando o mapa gira.
	var north := _direction_on_map(Vector3.FORWARD)
	var n_pos := _on_frame(north)
	_markers.draw_circle(n_pos, 11.0, UiSkin.INK)
	_markers.draw_arc(n_pos, 11.0, 0.0, TAU, 20, UiSkin.BRASS, 2.0)
	_markers.draw_string(UiSkin.font("Bold"), n_pos + Vector2(-11, 6), "N", HORIZONTAL_ALIGNMENT_CENTER, 22, 16, UiSkin.AMBER)


## Ponto da moldura (no meio da faixa de metal) na direção `dir` a partir do centro.
func _on_frame(dir: Vector2) -> Vector2:
	var half := SIZE / 2.0 - FRAME / 2.0
	var reach := half / maxf(absf(dir.x), absf(dir.y)) if dir != Vector2.ZERO else half
	return Vector2(SIZE, SIZE) / 2.0 + dir * reach


## Abrigos dos jogadores: área e a casinha no terminal (longe, presa na borda).
func _draw_bases(inner: Rect2) -> void:
	var scale_px := (SIZE - FRAME * 2) / RANGE
	for key: String in BaseManager.bases():
		var center := BaseManager.center_of(BaseManager.bases()[key])
		var point := _to_map(center)
		_markers.draw_arc(point, BaseCatalog.BASE_RADIUS * scale_px, 0.0, TAU, 40, Color(0.45, 1.0, 0.85, 0.45), 1.5)
		if not inner.grow(-8).has_point(point):
			var dir := (point - Vector2(SIZE, SIZE) / 2.0).normalized()
			var half := inner.size.x / 2.0 - 10.0
			point = Vector2(SIZE, SIZE) / 2.0 + dir * (half / maxf(absf(dir.x), absf(dir.y)))
		WorldMapPanel.draw_house(_markers, point, 8.0, Color(0.45, 1.0, 0.85))


## Para onde ir nas missões do questLog: losango amarelo no lugar; longe, preso na borda,
## apontando para lá.
func _draw_quest_targets(inner: Rect2) -> void:
	var local := _local_players()
	var from := local[0].global_position if not local.is_empty() else _focus
	# "!" e "?" dos NPCs (os mesmos de cima da cabeça); longe, presos na borda.
	var names := Quests.npc_marks().keys()
	if not Quests.focus_npc().is_empty() and not names.has(Quests.focus_npc()):
		names.append(Quests.focus_npc())
	var marked: Array[Vector3] = []
	for npc_name: String in names:
		var where: Variant = Quests.npc_position(npc_name)
		if not where is Vector3:
			continue
		marked.append(where)
		var at := _to_map(where)
		if not inner.grow(-10).has_point(at):
			var away := (at - Vector2(SIZE, SIZE) / 2.0).normalized()
			var reach := inner.size.x / 2.0 - 10.0
			at = Vector2(SIZE, SIZE) / 2.0 + away * (reach / maxf(absf(away.x), absf(away.y)))
		var mark: Array = Quests.npc_mark_of(npc_name)
		WorldMapPanel.draw_quest_mark(_markers, at, String(mark[0]), 8.0, mark[1])
	for quest in Quests.pointed():
		var target: Variant = Quests.target_of(quest, from)
		if not target is Vector3:
			continue
		# NPC com "!"/"?": o sinal já marca o lugar.
		if marked.any(func(m: Vector3) -> bool: return m.distance_to(target) < 1.0):
			continue
		var point := _to_map(target)
		# Área: o círculo de verdade (onde conta "chegou"), além do losango no centro.
		var area_radius := Quests.target_radius(quest) * (SIZE - FRAME * 2) / RANGE
		if area_radius > 0.0 and inner.grow(area_radius).has_point(point):
			_markers.draw_arc(point, area_radius, 0.0, TAU, 40, Color(Quests.FOCUS_COLOR, 0.7), 2.0)
		var inside := inner.grow(-6).has_point(point)
		if not inside:
			var dir := (point - Vector2(SIZE, SIZE) / 2.0).normalized()
			var half := inner.size.x / 2.0 - 8.0
			point = Vector2(SIZE, SIZE) / 2.0 + dir * (half / maxf(absf(dir.x), absf(dir.y)))
		var r := 7.0 if inside else 6.0
		var diamond := PackedVector2Array([point + Vector2(0, -r), point + Vector2(r, 0), point + Vector2(0, r), point + Vector2(-r, 0)])
		_markers.draw_colored_polygon(diamond, Quests.FOCUS_COLOR)
		_markers.draw_polyline(PackedVector2Array([diamond[0], diamond[1], diamond[2], diamond[3], diamond[0]]), Color.BLACK, 1.5)


## Moldura de metal rebitada por cima do mapa.
func _draw_frame() -> void:
	var outer := Rect2(Vector2.ZERO, Vector2(SIZE, SIZE))
	var band := outer.grow(-FRAME / 2.0)
	_markers.draw_rect(band, UiSkin.BRASS.darkened(0.3), false, FRAME)
	_markers.draw_rect(outer.grow(-1), UiSkin.INK, false, 2.0)
	_markers.draw_rect(outer.grow(-FRAME), UiSkin.INK, false, 2.0)
	_markers.draw_rect(outer.grow(-2.5), Color(UiSkin.BRASS.lightened(0.3), 0.7), false, 1.0)
	for corner: Vector2 in [Vector2(0, 0), Vector2(SIZE, 0), Vector2(SIZE, SIZE), Vector2(0, SIZE)]:
		var plate := Rect2(corner - Vector2(14, 14), Vector2(28, 28)).intersection(outer)
		_markers.draw_rect(plate, UiSkin.RUST.darkened(0.2))
		_markers.draw_rect(plate, UiSkin.INK, false, 1.5)
		var bolt := plate.get_center()
		_markers.draw_circle(bolt, 3.2, UiSkin.INK)
		_markers.draw_circle(bolt, 2.4, Color(0.85, 0.78, 0.62))
	# Filete de neon embaixo, como nos painéis.
	_markers.draw_line(Vector2(SIZE * 0.3, SIZE - 1.5), Vector2(SIZE * 0.7, SIZE - 1.5), UiSkin.NEON, 2.0)

func _local_players() -> Array[Player]:
	var local: Array[Player] = []
	for player: Player in get_tree().get_nodes_in_group("players"):
		if player.is_local():
			local.append(player)
	return local
