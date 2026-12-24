extends "res://tools/escultor/predio.gd"
## Casas e ruínas da cidade, montadas com as fachadas que repetem (fachada.py): casa de tijolo furado
## em andares tortos, esqueleto de prédio que nunca acabou, prédio rasgado ao meio e galpão de zinco
## em que dá para entrar. Paredes finas têm os dois lados; tudo em metros, base em y = 0.
## Uso: godot --headless --path . -s tools/escultor/casas.gd   (gera assets/proprios/<id>.tscn)

const STORY := 3.0

var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	for id: String in ["casa_laranja_1", "casa_laranja_2", "casa_laranja_3"]:
		_house(id, int(id.right(1)))
	_skeleton()
	_torn()
	_warehouse()
	_ramp()
	quit()


## Bloco maciço: `skins` = [frente/fundo, lados, cima/baixo]; textura em metros (8 m por repetição).
func _solid(low: Vector3, size: Vector3, skins: Array, shift := 0.0) -> void:
	var center := low + Vector3(size.x, 0, size.z) * 0.5
	for side in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var wide := size.x if side % 2 == 0 else size.z
		var deep := (size.z if side % 2 == 0 else size.x) * 0.5
		var skin: String = skins[side % 2]
		var tall := _tall(skin)
		var w := wide * 0.5
		var u := (shift + side * 0.25)
		_quad(skin, [center + turn * Vector3(-w, 0, deep), center + turn * Vector3(w, 0, deep), center + turn * Vector3(w, size.y, deep), center + turn * Vector3(-w, size.y, deep)],
				turn * Vector3.BACK, Rect2(u, low.y / tall, wide / _wide(skin), size.y / tall))
	var s := Vector2(size.x, size.z) * 0.5
	var uv := Rect2(low.x * 0.25, low.z * 0.25, size.x / 4.0, size.z / 4.0)
	var top := center + Vector3.UP * size.y
	_quad(skins[2], [top + Vector3(-s.x, 0, s.y), top + Vector3(s.x, 0, s.y), top + Vector3(s.x, 0, -s.y), top + Vector3(-s.x, 0, -s.y)], Vector3.UP, uv)
	_quad(skins[2], [center + Vector3(-s.x, 0, -s.y), center + Vector3(s.x, 0, -s.y), center + Vector3(s.x, 0, s.y), center + Vector3(-s.x, 0, s.y)], Vector3.DOWN, uv)


func _tall(skin: String) -> float:
	return {"fachada_laranja": 3.0, "fachada_laranja_cega": 3.0, "fachada_andar": 6.0}.get(skin, 4.0)


func _wide(skin: String) -> float:
	return 4.0 if skin == "piso_cimento" else TILE


func _cement(low: Vector3, size: Vector3) -> void:
	_solid(low, size, ["piso_cimento", "piso_cimento", "piso_cimento"])


## Puxadinho em cima de puxadinho: cada andar um pouco fora do de baixo, com esperas de pilar no topo.
func _house(id: String, kind: int) -> void:
	_tools = {}
	_rng.seed = 40 + kind
	var stories := [2, 3, 4][kind - 1] as int
	var base := Vector2([8.0, 6.0, 7.0][kind - 1], [6.0, 7.0, 6.0][kind - 1])
	var at := -base * 0.5
	var size := base
	var second_wall := 0.0
	for floor in stories:
		var low := Vector3(at.x, floor * STORY, at.y)
		_solid(low, Vector3(size.x, STORY, size.y), ["fachada_terreo" if floor == 0 and kind != 2 else "fachada_laranja", "fachada_laranja_cega" if floor % 2 == 0 else "fachada_laranja", "piso_cimento"], floor * 0.5)
		# Laje que sobra para a frente.
		_cement(low + Vector3(-0.25, STORY - 0.14, -0.2), Vector3(size.x + 0.5, 0.18, size.y + 0.9))
		if floor + 1 < stories:
			size = base * Vector2(_rng.randf_range(0.80, 1.06), _rng.randf_range(0.84, 1.04))
			at = -base * 0.5 + Vector2(_rng.randf_range(-0.3, 0.5), _rng.randf_range(-0.2, 0.3))
		if floor == 0:
			second_wall = at.x + size.x
	var top := stories * STORY + 0.04
	# Meia parede do próximo andar, que ficou na metade.
	_solid(Vector3(at.x, top, at.y), Vector3(size.x * 0.62, 1.25, 0.16), ["fachada_laranja_cega", "piso_cimento", "piso_cimento"])
	_solid(Vector3(at.x, top, at.y), Vector3(0.16, 0.85, size.y * 0.7), ["piso_cimento", "fachada_laranja_cega", "piso_cimento"])
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var spot := at + corner * (size - Vector2.ONE * 0.24)
		_cement(Vector3(spot.x, top, spot.y), Vector3(0.24, 1.5 + _rng.randf() * 0.5, 0.24))
	# Escada de fora, no lado: para lá da beirada da laje e do segundo andar, que senão batem na cabeça.
	var side := maxf(base.x * 0.5 + 0.25, second_wall) + 0.03
	for i in 12:
		_cement(Vector3(side, 0.0, base.y * 0.5 - 0.3 - i * 0.29), Vector3(0.95, (i + 1) * 0.25, 0.29))
	# Patamar no alto, com a porta de zinco do segundo andar.
	var landing := Vector3(maxf(base.x * 0.5 + 0.2, second_wall), STORY - 0.14, base.y * 0.5 - 0.3 - 11 * 0.29 - 1.3)
	_cement(landing, Vector3(side + 0.95 - landing.x, 0.18, 1.3))
	_cement(Vector3(side + 0.7, 0.0, landing.z + 0.05), Vector3(0.2, STORY - 0.14, 0.2))
	_solid(Vector3(second_wall, STORY + 0.04, landing.z + 0.15), Vector3(0.05, 2.05, 0.95), ["piso_cimento", "fachada_zinco", "piso_cimento"])
	for edge: float in [0.05, 1.10]:
		_cement(Vector3(second_wall, STORY + 0.04, landing.z + edge), Vector3(0.10, 2.15, 0.10))
	_cement(Vector3(second_wall, STORY + 2.09, landing.z + 0.05), Vector3(0.10, 0.12, 1.15))
	_tank(Vector3(at.x + size.x * 0.70, top, at.y + size.y * 0.32))
	_finish(id, [Color.WHITE, Color(1.0, 0.94, 0.88), Color(0.94, 0.96, 1.0)][kind - 1])


## Caixa d'água redonda num banquinho de tijolo.
func _tank(at: Vector3) -> void:
	_solid(at - Vector3(0.6, 0, 0.6), Vector3(1.2, 0.7, 1.2), ["fachada_laranja_cega", "fachada_laranja_cega", "piso_cimento"])
	var sides := 12
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var low := at + Vector3.UP * 0.7
		var p := Vector3(cos(a), 0, sin(a))
		var q := Vector3(cos(b), 0, sin(b))
		_quad("fachada_zinco", [low + q * 0.62, low + p * 0.62, low + p * 0.74 + Vector3.UP * 0.85, low + q * 0.74 + Vector3.UP * 0.85], (p + q).normalized(), Rect2(0.26, 0.55, 0.06, 0.2))
		_quad("fachada_zinco", [low + q * 0.78 + Vector3.UP * 0.85, low + p * 0.78 + Vector3.UP * 0.85, low + Vector3.UP * 1.05, low + Vector3.UP * 1.05], ((p + q) * 0.2 + Vector3.UP).normalized(), Rect2(0.26, 0.55, 0.06, 0.1))


## Esqueleto: lajes e pilares de concreto, algumas paredes já levantadas, o canto de cima caído.
func _skeleton() -> void:
	_tools = {}
	_rng.seed = 9
	var wide := 15.0
	var deep := 12.0
	var stories := 5
	for floor in stories + 1:
		var y := floor * 3.2
		var reach := wide if floor < 4 else ([10.5, 6.0][floor - 4] as float)
		if floor > 0:
			if floor <= 3:
				_slab_with_hole(Vector3(-wide * 0.5, y - 0.22, -deep * 0.5), Vector3(reach, 0.22, deep), _flight(floor - 1))
			else:
				_cement(Vector3(-wide * 0.5, y - 0.22, -deep * 0.5), Vector3(reach, 0.22, deep))
		else:
			_cement(Vector3(-wide * 0.5 - 0.3, 0.0, -deep * 0.5 - 0.3), Vector3(wide + 0.6, 0.12, deep + 0.6))
		if floor == stories:
			break
		for i in 4:
			for j in 3:
				var x := -wide * 0.5 + 0.1 + i * (wide - 0.6) / 3.0
				var z := -deep * 0.5 + 0.1 + j * (deep - 0.6) / 2.0
				var above := wide if floor + 1 < 4 else ([10.5, 6.0][floor + 1 - 4] as float)
				if x > -wide * 0.5 + reach:
					continue
				var tall := 3.2 if x < -wide * 0.5 + above else _rng.randf_range(0.6, 2.4)
				_cement(Vector3(x, y, z), Vector3(0.4, tall, 0.4))
		# Paredes de tijolo em alguns vãos.
		for i in 3:
			for back: float in [-deep * 0.5 + 0.2, deep * 0.5 - 0.4]:
				var x := -wide * 0.5 + 0.5 + i * (wide - 0.6) / 3.0
				if floor == 0 and back > 0.0 or _rng.randf() < 0.42 or x + 4.4 > -wide * 0.5 + reach:
					continue
				var full := _rng.randf() < 0.6 and floor < 3
				_solid(Vector3(x, y, back), Vector3(4.4, 2.98 if full else _rng.randf_range(0.8, 1.7), 0.18), ["fachada_laranja" if full else "fachada_laranja_cega", "piso_cimento", "piso_cimento"], i * 0.5)
		if floor < 4 and floor != 1:
			_solid(Vector3(-wide * 0.5 + 0.2, y, -deep * 0.5 + 0.5), Vector3(0.18, 2.98 if floor < 2 else 1.3, 5.0), ["piso_cimento", "fachada_laranja_cega", "piso_cimento"])
		# Escada: rampa de degraus no meio.
		if floor < 3:
			for k in 11:
				_cement(Vector3(-1.2 + (0.0 if floor % 2 == 0 else 1.3), y + k * 0.27 + (0.0 if floor > 0 else 0.0), 3.6 - k * 0.34), Vector3(1.2, 0.29, 0.36))
	_finish("predio_esqueleto", Color.WHITE)


## Vão da laje por onde passa a escada que sai do andar `floor` (x, z): cabe quem sobe de pé.
func _flight(floor: int) -> Rect2:
	return Rect2(-1.25 + (0.0 if floor % 2 == 0 else 1.3), 0.2, 1.3, 3.2)


func _slab_with_hole(low: Vector3, size: Vector3, hole: Rect2) -> void:
	var end := low + size
	_cement(low, Vector3(hole.position.x - low.x, size.y, size.z))
	_cement(Vector3(hole.end.x, low.y, low.z), Vector3(end.x - hole.end.x, size.y, size.z))
	_cement(Vector3(hole.position.x, low.y, low.z), Vector3(hole.size.x, size.y, hole.position.y - low.z))
	_cement(Vector3(hole.position.x, low.y, hole.end.y), Vector3(hole.size.x, size.y, end.z - hole.end.y))


## Prédio rasgado: um quarto da frente caiu, e dá para ver os andares por dentro.
func _torn() -> void:
	_tools = {}
	_rng.seed = 21
	var wide := 16.0
	var deep := 14.0
	var top := 22.0
	var cut := Vector2(7.5, 6.5)
	var left := Vector3(-wide * 0.5, 0, -deep * 0.5)
	for part: Array in [[left, Vector3(wide, 0, deep - cut.y)], [left + Vector3(0, 0, deep - cut.y), Vector3(wide - cut.x, 0, cut.y)]]:
		var low: Vector3 = part[0]
		var size: Vector3 = part[1]
		_solid(low, Vector3(size.x, GROUND, size.z), ["fachada_terreo", "fachada_terreo", "piso_cimento"], 0.975)
		_solid(low + Vector3.UP * GROUND, Vector3(size.x, top - GROUND, size.z), ["fachada_andar", "fachada_andar", "piso_cimento"])
	# O canto que caiu: paredes de dentro e lajes mordidas, cada uma até onde aguentou.
	var inner := Vector3(wide * 0.5 - cut.x, 0, deep * 0.5 - cut.y)
	var stories := 7
	for floor in stories:
		var y := GROUND + floor * 3.0 - 3.0 if floor > 0 else 0.0
		var tall := 3.0 if floor > 0 else GROUND
		if floor == 0:
			tall = GROUND - 3.0 + 3.0
		_solid(Vector3(inner.x, y, inner.z), Vector3(cut.x, tall, 0.06), ["fachada_laranja_cega" if floor % 3 == 1 else "piso_cimento", "piso_cimento", "piso_cimento"], floor * 0.3)
		_solid(Vector3(inner.x, y, inner.z), Vector3(0.06, tall, cut.y), ["piso_cimento", "piso_cimento" if floor % 2 == 0 else "fachada_laranja_cega", "piso_cimento"], floor * 0.2)
		if floor == 0:
			continue
		# Laje em pedaços: as faixas mais longe da parede faltam primeiro.
		for i in 5:
			var reach := cut.y * clampf(0.92 - 0.10 * floor - 0.12 * i + _rng.randf_range(-0.10, 0.14), 0.10, 1.0)
			_cement(Vector3(inner.x + i * cut.x / 5.0, y - 0.24 - 0.05 * i, inner.z), Vector3(cut.x / 5.0, 0.24, reach))
		if floor < 5:
			_cement(Vector3(inner.x + 3.4, y, inner.z), Vector3(0.14, 2.8, cut.y * (0.45 - 0.08 * floor)))
	for i in 6:
		var x := -wide * 0.5 + i * (wide - cut.x) / 6.0
		_cement(Vector3(x, top, deep * 0.5 - 0.25), Vector3((wide - cut.x) / 6.0, _rng.randf_range(0.1, 1.0), 0.25))
	_cement(Vector3(-wide * 0.5, top, -deep * 0.5), Vector3(wide, 0.9, 0.25))
	_cement(Vector3(-wide * 0.5, top, -deep * 0.5), Vector3(0.25, 0.9, deep))
	_cement(Vector3(-5.5, top, -4.5), Vector3(3.2, 2.7, 3.0))
	_finish("predio_rasgado", Color(1.0, 0.95, 0.88))


## Galpão de zinco com portão aberto na frente e atrás: dá para entrar (e, um dia, guardar carro).
func _warehouse() -> void:
	_tools = {}
	var wide := 14.0
	var deep := 20.0
	var tall := 5.2
	var gate := 5.0
	var skins := ["fachada_zinco", "fachada_zinco", "piso_cimento"]
	for back in 2:
		var z := deep * 0.5 - 0.12 if back == 0 else -deep * 0.5
		var side := (wide - gate) * 0.5
		_solid(Vector3(-wide * 0.5, 0, z), Vector3(side, tall, 0.12), skins)
		_solid(Vector3(gate * 0.5, 0, z), Vector3(side, tall, 0.12), skins, 0.5)
		_solid(Vector3(-gate * 0.5, 4.2, z), Vector3(gate, tall - 4.2, 0.12), skins)
	for x: float in [-wide * 0.5, wide * 0.5 - 0.12]:
		_solid(Vector3(x, 0, -deep * 0.5), Vector3(0.12, tall, deep), skins)
		_solid(Vector3(x - 0.06, 0, -deep * 0.5), Vector3(0.24, 0.7, deep), ["piso_cimento", "piso_cimento", "piso_cimento"])
	# Pórticos de aço e telhado em duas águas, com telhas faltando.
	for i in 6:
		var z := -deep * 0.5 + 0.2 + i * (deep - 0.6) / 5.0
		for x: float in [-wide * 0.5 + 0.12, wide * 0.5 - 0.37]:
			_cement(Vector3(x, 0, z), Vector3(0.25, tall, 0.2))
		_slope(Vector3(-wide * 0.5, tall - 0.1, z), Vector3(0, tall + 1.9, z + 0.2), 0.22, "piso_cimento")
		_slope(Vector3(wide * 0.5, tall - 0.1, z), Vector3(0, tall + 1.9, z + 0.2), 0.22, "piso_cimento")
	for i in 8:
		var z := -deep * 0.5 - 0.3 + i * (deep + 0.6) / 8.0
		if i != 2:
			_slope(Vector3(-wide * 0.5 - 0.35, tall, z), Vector3(0, tall + 2.0, z + (deep + 0.6) / 8.0), 0.05, "fachada_zinco")
		if i != 5 and i != 6:
			_slope(Vector3(wide * 0.5 + 0.35, tall, z), Vector3(0, tall + 2.0, z + (deep + 0.6) / 8.0), 0.05, "fachada_zinco")
	# Oitão: o triângulo em cima do portão.
	for z: float in [deep * 0.5 - 0.06, -deep * 0.5 + 0.06]:
		for face: float in [1.0, -1.0]:
			var a := Vector3(-wide * 0.5 * face, tall, z)
			var b := Vector3(wide * 0.5 * face, tall, z)
			var peak := Vector3(0, tall + 1.95, z)
			_quad("fachada_zinco", [a, b, peak, peak], Vector3.BACK * face, Rect2(0, 0, wide / TILE, 0.5))
	_cement(Vector3(-wide * 0.5, 0.0, -deep * 0.5), Vector3(wide, 0.05, deep))
	_finish("galpao", Color.WHITE)


## Rampa que fecha a ponta da calçada (calcada.py): sobe de x = 0 até 0,8 m, 2,6 m de largura.
func _ramp() -> void:
	_tools = {}
	var up := Vector3(-0.17, 0.8, 0).normalized()
	_quad("piso_cimento", [Vector3(0, -0.04, 1.3), Vector3(0.8, 0.13, 1.18), Vector3(0.8, 0.13, -1.15), Vector3(0, -0.04, -1.3)], up, Rect2(0.1, 0.2, 0.2, 0.62))
	for z: float in [1.0, -1.0]:
		var a := Vector3(0, -0.04, 1.3 * z)
		var b := Vector3(0.8, -0.04, 1.3 * z)
		var c := Vector3(0.8, 0.13, (1.18 if z > 0.0 else 1.15) * z)
		var order: Array[Vector3] = [a, b, c, c]
		if z < 0.0:
			order = [b, a, c, c]
		_quad("piso_cimento", order, Vector3(0, 0.5, z).normalized(), Rect2(0.1, 0.1, 0.2, 0.05))
	_finish("calcada_rampa", Color(0.92, 0.88, 0.80))


## Chapa inclinada de `low` (beiral) até `high` (cumeeira), da largura dada em z, com os dois lados.
func _slope(low: Vector3, high: Vector3, thick: float, skin: String) -> void:
	var z0 := low.z
	var z1 := high.z
	var a := Vector3(low.x, low.y, z1)
	var b := Vector3(low.x, low.y, z0)
	var c := Vector3(high.x, high.y, z0)
	var d := Vector3(high.x, high.y, z1)
	var up := (d - a).cross(b - a).normalized()
	if up.y < 0.0:
		up = -up
	var long := a.distance_to(d)
	var uv := Rect2(z0 / 8.0, 0.0, (z1 - z0) / _wide(skin), long / 4.0)
	var down := -up * thick
	if low.x < high.x:
		_quad(skin, [b, a, d, c], up, uv)
		_quad(skin, [a + down, b + down, c + down, d + down], -up, uv)
	else:
		_quad(skin, [a, b, c, d], up, uv)
		_quad(skin, [b + down, a + down, d + down, c + down], -up, uv)
	if thick > 0.1:
		var edge := Rect2(0, 0, long / 4.0, thick / 4.0)
		for front: Array in [[a, d, Vector3.BACK], [b, c, Vector3.FORWARD]]:
			var p: Vector3 = front[0]
			var q: Vector3 = front[1]
			var flip := (q.x > p.x) == ((front[2] as Vector3).z > 0.0)
			if flip:
				_quad(skin, [p + down, q + down, q, p], front[2], edge)
			else:
				_quad(skin, [q + down, p + down, p, q], front[2], edge)
