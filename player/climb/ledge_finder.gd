extends RefCounted
## Acha uma borda escalável à frente de um corpo, em qualquer superfície (muro, contêiner, caixote,
## lataria de carro), só com raios na física: não depende de marcação no objeto.
##
##  1. face: raios horizontais à frente, de baixo para cima (probe_heights), até bater numa parede;
##  2. quina verdadeira: varre de fora para dentro (de lip_outside antes da face até lip_inside
##     depois dela) com um raio de cima a cada lip_step; cada ponto onde começa uma superfície de
##     topo (normal para cima) é uma quina candidata. Face inclinada ou curva (lataria saltada,
##     frente do capô) não conta como topo. Vale a primeira candidata com fundo, onde pisar e
##     espaço para o corpo (a linha da janela da cabine não serve; o teto, sim);
##  4. uma quina para cada mão (mesma busca, deslocada hand_spread para cada lado);
##  5. onde pisar do outro lado (em cima, ou um pouco mais baixo: borda fina como a lateral da
##     caçamba) e se cabe o corpo lá.
##  6. obstáculo fino com piso do outro lado (lateral da caçamba, mureta, barreira): devolve
##     também "over", onde o corpo pousa ao passar por cima dele.
## Devolve {} se não há borda escalável. Números na ficha (climb_profile.gd).
## Carregado por caminho (preload), sem class_name.

const ClimbProfile := preload("res://player/climb/climb_profile.gd")
const SIDES := {"L": 1.0, "R": -1.0}
## Por que a última busca não achou borda (para teste e depuração; vazio = achou).
static var last_reason := ""
## Só o banco de medida desliga (tools/bench/dentro.gd), para contar o que a checagem evita.
static var check_path := true


## `feet` = pé do corpo (base da cápsula); `facing` = direção horizontal (normalizada).
## Retorna {"face": Vector3, "normal": Vector3, "lip": Vector3, "hands": {"L": Vector3, "R": Vector3},
## "stand": Vector3, "over": Vector3 (ou INF: não dá para passar por cima), "height": float (quina acima do chão)}.
static func find(space: PhysicsDirectSpaceState3D, feet: Vector3, facing: Vector3, profile: ClimbProfile,
		radius: float, body_height: float, mask: int, exclude: Array[RID]) -> Dictionary:
	var wall := {}
	for height: float in profile.probe_heights:
		var from := feet + Vector3.UP * height
		wall = _ray(space, from, from + facing * (radius + profile.probe_distance), mask, exclude)
		if not wall.is_empty() and absf((wall.normal as Vector3).y) <= profile.wall_max_normal_y:
			break
		wall = {}
	if wall.is_empty():
		return _fail("sem parede à frente")
	var face: Vector3 = wall.position
	var ceiling := feet.y + profile.reach + 0.3
	var ground := _down(space, feet + Vector3.UP * 0.2, feet.y + 0.2, feet.y - 3.0, mask, exclude)
	var ground_y: float = (ground.position as Vector3).y if not ground.is_empty() else feet.y
	# Quinas candidatas de fora para dentro (topos mais baixos que min_height, como para-choque e
	# degrau, ficam de fora). Vale a primeira com fundo, lugar para pisar e espaço para o corpo:
	# a linha da janela da cabine é uma quina estreita; o teto, mais para dentro, é a certa.
	var candidates := _scan_lips(space, face, facing, ceiling, ground_y + profile.min_height, profile, mask, exclude)
	if candidates.is_empty():
		return _fail("sem topo acima de min_height")
	var lip := Vector3.INF
	var stand := Vector3.ZERO
	var over := Vector3.INF
	for candidate: Vector3 in candidates:
		over = _check_over(space, candidate, facing, feet, profile, radius, body_height, mask, exclude)
		var reason: Variant = _check_top(space, candidate, facing, feet, profile, radius, body_height, mask, exclude)
		if reason is Vector3:
			lip = candidate
			stand = reason
			break
		if over != Vector3.INF:
			lip = candidate
			stand = Vector3.INF
			break
		last_reason = String(reason)
	if lip == Vector3.INF:
		return _fail(last_reason)
	# Uma quina para cada mão (a borda pode ser torta); sem topo embaixo dela, a do meio deslocada.
	var side := Vector3.UP.cross(facing).normalized()
	var hands := {}
	for hand: String in SIDES:
		var offset: Vector3 = side * profile.hand_spread * float(SIDES[hand])
		var hand_lip := lip + offset
		for hand_candidate: Vector3 in _scan_lips(space, face + offset, facing, ceiling, lip.y - 0.25, profile, mask, exclude):
			if absf(hand_candidate.y - lip.y) < 0.25:
				hand_lip = hand_candidate
				break
		hands[hand] = hand_lip
	last_reason = ""
	return {"face": face, "normal": wall.normal, "lip": lip, "hands": hands, "stand": stand, "over": over,
		"height": lip.y - ground_y}


## Superfície embaixo de `at` (raio de `from_y` até `to_y`), ou Vector3.INF se não houver.
static func surface_below(space: PhysicsDirectSpaceState3D, at: Vector3, from_y: float, to_y: float,
		mask: int, exclude: Array[RID]) -> Vector3:
	var hit := _down(space, at, from_y, to_y, mask, exclude)
	return hit.position if not hit.is_empty() else Vector3.INF


## Ponto da face à frente na altura `height` (m acima de `feet`), ou Vector3.INF se não houver.
static func face_at(space: PhysicsDirectSpaceState3D, feet: Vector3, facing: Vector3, height: float,
		distance: float, mask: int, exclude: Array[RID]) -> Vector3:
	var from := feet + Vector3.UP * height
	var hit := _ray(space, from, from + facing * distance, mask, exclude)
	return hit.position if not hit.is_empty() else Vector3.INF


## A quina `lip` serve? Devolve onde pisar (Vector3) ou o motivo de não servir (String).
static func _check_top(space: PhysicsDirectSpaceState3D, lip: Vector3, facing: Vector3, feet: Vector3,
		profile: ClimbProfile, radius: float, body_height: float, mask: int, exclude: Array[RID]) -> Variant:
	if lip.y - feet.y > profile.reach:
		return "quina alta demais"
	# Topo com fundo: precisa ter onde pisar depois da quina.
	var deep := _down(space, lip + facing * profile.min_depth, lip.y + 0.3, lip.y - profile.step_down, mask, exclude)
	if deep.is_empty() or (deep.normal as Vector3).y < profile.top_min_normal_y:
		return "topo sem fundo"
	var stand_hit := _down(space, lip + facing * (radius + profile.stand_inset), lip.y + 0.4, lip.y - profile.step_down, mask, exclude)
	if stand_hit.is_empty() or (stand_hit.normal as Vector3).y < profile.top_min_normal_y:
		return "sem onde pisar"
	if not room(space, stand_hit.position, radius, body_height, profile.room_lift, mask, exclude):
		return "não cabe em cima"
	if check_path and not _path_clear(space, feet, lip, stand_hit.position, radius, body_height, mask, exclude):
		return "tem parede no caminho"
	return stand_hit.position


## Dá para passar por cima do obstáculo que começa em `lip`? Ele é fino, do outro lado há piso onde
## o corpo cabe, e o caminho por cima está livre. Devolve onde pousar, ou Vector3.INF.
static func _check_over(space: PhysicsDirectSpaceState3D, lip: Vector3, facing: Vector3, feet: Vector3,
		profile: ClimbProfile, radius: float, body_height: float, mask: int, exclude: Array[RID]) -> Vector3:
	if lip.y - feet.y > profile.reach:
		return Vector3.INF
	var depth := profile.lip_step
	while depth <= profile.thin:
		var top := _down(space, lip + facing * depth, lip.y + 0.3, lip.y - profile.thin_drop, mask, exclude)
		if top.is_empty():
			break
		depth += profile.lip_step
	if depth > profile.thin:
		return Vector3.INF
	for gap: float in profile.far_gaps:
		var at := lip + facing * (depth + radius + gap)
		var ground := _down(space, at, lip.y, lip.y - profile.far_drop, mask, exclude)
		if ground.is_empty() or (ground.normal as Vector3).y < profile.top_min_normal_y:
			continue
		if not room(space, ground.position, radius, body_height, profile.room_lift, mask, exclude):
			continue
		# O corpo encolhido passa por cima do obstáculo até lá.
		var ball := SphereShape3D.new()
		ball.radius = radius * 0.9
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = ball
		query.collision_mask = mask
		query.exclude = exclude
		query.transform.origin = Vector3(feet.x, lip.y + radius + 0.1, feet.z)
		query.motion = Vector3(at.x, lip.y + radius + 0.1, at.z) - query.transform.origin
		if space.cast_motion(query)[0] >= 1.0:
			return ground.position
	return Vector3.INF


## Varre de fora para dentro ao longo de `facing`, a partir de `face`, com um raio de cima a cada
## lip_step: cada ponto em que começa uma superfície de topo (acima de `floor_y`) é uma quina
## candidata, na ordem em que aparecem.
static func _scan_lips(space: PhysicsDirectSpaceState3D, face: Vector3, facing: Vector3, ceiling: float,
		floor_y: float, profile: ClimbProfile, mask: int, exclude: Array[RID]) -> Array[Vector3]:
	var found: Array[Vector3] = []
	var on_top := false
	var last_y := -INF
	var steps := int((profile.lip_outside + profile.lip_inside) / profile.lip_step)
	for i in steps + 1:
		var probe := face + facing * (-profile.lip_outside + profile.lip_step * i)
		var hit := _down(space, probe, ceiling, floor_y, mask, exclude)
		var top := not hit.is_empty() and (hit.normal as Vector3).y >= profile.top_min_normal_y
		# Começo de um topo: depois de face/vão, ou um degrau acima do topo em que estava.
		if top and (not on_top or (hit.position as Vector3).y > last_y + profile.min_step):
			found.append(hit.position)
		on_top = top
		if top:
			last_y = (hit.position as Vector3).y
	return found


static func _fail(reason: String) -> Dictionary:
	last_reason = reason
	return {}


## Dá para ir de onde o corpo está até `stand` por cima da quina sem atravessar nada? Caber lá não basta:
## prédio oco tem espaço do lado de dentro da parede.
static func _path_clear(space: PhysicsDirectSpaceState3D, feet: Vector3, lip: Vector3, stand: Vector3,
		radius: float, body_height: float, mask: int, exclude: Array[RID]) -> bool:
	var low := maxf(lip.y, stand.y) + 0.12
	for y: float in [low, low + radius, stand.y + body_height * 0.7]:
		if not _ray(space, Vector3(feet.x, y, feet.z), Vector3(stand.x, y, stand.z), mask, exclude).is_empty():
			return false
	# Para cima, rente à face: laje ou marquise entre o corpo e a quina.
	return _ray(space, feet + Vector3.UP * (body_height * 0.5), Vector3(feet.x, low + radius, feet.z), mask, exclude).is_empty()


## O corpo de pé cabe em `stand`?
static func room(space: PhysicsDirectSpaceState3D, stand: Vector3, radius: float, body_height: float,
		lift: float, mask: int, exclude: Array[RID]) -> bool:
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = body_height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, stand + Vector3.UP * (body_height / 2.0 + lift))
	query.collision_mask = mask
	query.exclude = exclude
	return space.intersect_shape(query, 1).is_empty()


static func _down(space: PhysicsDirectSpaceState3D, at: Vector3, from_y: float, to_y: float,
		mask: int, exclude: Array[RID]) -> Dictionary:
	return _ray(space, Vector3(at.x, from_y, at.z), Vector3(at.x, to_y, at.z), mask, exclude)


static func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, mask: int,
		exclude: Array[RID]) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask)
	query.exclude = exclude
	return space.intersect_ray(query)
