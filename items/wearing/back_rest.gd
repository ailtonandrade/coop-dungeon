extends RefCounted
## Encosta a arma guardada nas costas DESTE corpo, com a roupa que ele está usando: mede as costas,
## deita a arma de lado (a parte fina para o corpo) e chega ela até o primeiro ponto tocar.
## Distância fixa não serve: cada corpo, colete e modelo de arma tem uma espessura.

const DressContext := preload("res://items/wearing/dress_context.gd")
const Backpack := preload("res://items/wearing/backpack.gd")

## Folga entre a arma e a roupa (m).
const GAP := 0.004
## Quadradinho do mapa das costas e passo dos pontos da arma (m).
const CELL := 0.025
const STEP := 0.03
const MAX_FACES := 1200
## Quanto a lombar arqueia em relação ao peito, em pé (rad; medido com tools/bench/coldre.gd).
const ARCH := 0.187
const CORE := ["Chest", "Torso", "Abdomen"]
## Quanto a roupa cede onde a arma aperta (m), e que parte da arma pode apertar.
const GIVE := 0.035
const PRESSED := 0.35
## Meia largura das costas que conta (m): para fora disso o corpo faz a curva.
const FLAT_BACK := 0.13
## Altura do meio da arma em relação ao osso do peito (m).
const MIDDLE_Y := 0.02
## O mesmo, em relação ao meio da mochila.
const PACK_MIDDLE_Y := 0.06

## A arma acompanha a inclinação do apoio até aqui (rad): as costas curvam, a mochila é quase reta.
const LEAN_BACK := 0.35
const LEAN_PACK := 0.08
## Faixa em que a inclinação é medida (m): meia largura, até onde desce e até onde sobe. Para no alto
## das escápulas: dali para cima o ombro dobra para a frente e a reta sairia ao contrário.
const SPINE := 0.08
const PROFILE_DOWN := 0.32
const PROFILE_UP := 0.07
## Mais raso que isto (m, a partir do osso) é a lateral do corpo, não as costas.
const SHALLOW := 0.06

## Apoio -> {quadradinho: z mais para trás}; item -> pontos do modelo; apoio + item + giro -> lugar.
static var _surfaces := {}
static var _points := {}
static var _seats := {}


## Nas costas, com o giro `tilt` (graus) do coldre. null = não deu para medir este corpo.
static func seat(ctx: DressContext, bone: String, id: String, piece: Node3D, tilt: Vector3) -> Variant:
	var index := ctx.skeleton.find_bone(bone)
	if index == -1:
		return null
	var chest := ctx.bind()[index].origin
	return _rest(body_key(ctx), func() -> PackedVector3Array: return body_points(ctx, bone, _standing(ctx, index)),
			Basis.IDENTITY, id, piece, tilt, chest + Vector3(0, MIDDLE_Y, 0), LEAN_BACK)


## Em pé, encostada no lado `side` (-1 direita, 1 esquerda) da mochila `pack` (ctx.pack).
static func beside(pack: Dictionary, id: String, piece: Node3D, side: float) -> Variant:
	var bag := pack_points(pack)
	if bag.is_empty():
		return null
	var middle := _box(bag, Basis.IDENTITY).get_center() + Vector3(0, PACK_MIDDLE_Y, 0)
	# Visto do lado, a lateral da mochila faz o papel das costas.
	return _rest("%s|%.3v" % [pack.id, pack.at.origin], func() -> PackedVector3Array: return bag,
			Basis(Vector3.UP, side * PI * 0.5), id, piece, Vector3(0, 0, 180), middle, LEAN_PACK)


## A pose da malha com a lombar arqueada de quem está em pé no jogo (nela a malha é reta).
static func _standing(ctx: DressContext, index: int) -> Array[Transform3D]:
	var pose: Array[Transform3D] = ctx.bind().duplicate()
	var joint := Transform3D(Basis.IDENTITY, pose[index].origin)
	for lower: String in ["Hips", "Abdomen", "Torso"]:
		var b := ctx.skeleton.find_bone(lower)
		if b != -1:
			pose[b] = joint * Transform3D(Basis(Vector3.RIGHT, -ARCH), Vector3.ZERO) * joint.affine_inverse() * pose[b]
	return pose


## As costas vestidas em `pose`, vistas do osso `bone` (que carrega a arma). Só o miolo delas, que
## anda junto com esse osso: pescoço e ombros sobem e descem, e apoiada neles a arma ficava longe.
static func body_points(ctx: DressContext, bone: String, pose: Array[Transform3D]) -> PackedVector3Array:
	var bind := ctx.bind()
	var index := ctx.skeleton.find_bone(bone)
	var home := bind[index] * pose[index].affine_inverse()
	var moves := {}
	var body := Backpack._trunk_points(ctx)
	var points: PackedVector3Array = body[0]
	var bent := PackedVector3Array()
	for i in points.size():
		# As costas só: a frente do corpo não segura arma.
		if points[i].z > bind[index].origin.z + 0.02:
			continue
		var at := Vector3.ZERO
		var mix: Dictionary = body[1][i]
		var core := 0.0
		for b: int in mix:
			if ctx.skeleton.get_bone_name(b) in CORE:
				core += float(mix[b])
		if core < 0.6:
			continue
		for b: int in mix:
			if not moves.has(b):
				moves[b] = home * pose[b] * bind[b].affine_inverse()
			at += (moves[b] as Transform3D) * points[i] * float(mix[b])
		bent.append(at)
	return bent


static func pack_points(pack: Dictionary) -> PackedVector3Array:
	return (pack.at as Transform3D) * points_of(pack.id, pack.piece)


## `view` leva o esqueleto para o espaço em que o apoio está em +Z e a arma chega por trás.
static func _rest(key: String, support: Callable, view: Basis, id: String, piece: Node3D, tilt: Vector3, middle: Vector3, lean_max: float) -> Variant:
	var seat_key := "%s|%s|%s|%s" % [key, view, id, tilt]
	if _seats.has(seat_key):
		return _seats[seat_key]
	var points := points_of(id, piece)
	var wall := surface(key + str(view), support, view)
	if points.is_empty() or wall.is_empty():
		return null
	var hold := Basis.from_euler(tilt * PI / 180.0)
	var flat := INF
	for turn: float in [0.0, 90.0]:
		flat = minf(flat, _box(points, _level(points, hold * Basis(Vector3.UP, deg_to_rad(turn)))).size.z)
	var at := view * middle
	var lean := Basis(Vector3.RIGHT, _slope(wall, at, lean_max))
	var best := INF
	var turned := Basis.IDENTITY
	var center := Vector3.ZERO
	var depth := 0.0
	for turn: float in [0.0, 90.0, 180.0, 270.0]:
		var basis := _level(points, hold * Basis(Vector3.UP, deg_to_rad(turn)))
		var box := _box(points, basis)
		if box.size.z > flat + 0.005:
			continue
		# Só a face virada para o apoio interessa: um ponto por quadradinho.
		var facing := {}
		for p in points:
			var q := basis * p - box.get_center()
			var cell := Vector2i(floori(q.x / CELL), floori(q.y / CELL))
			if not facing.has(cell) or (facing[cell] as Vector3).z < q.z:
				facing[cell] = q
		# O lado liso vai para o corpo: luneta e ferrolho deixariam a arma longe.
		var bumps := 0.0
		var rooms := PackedFloat32Array()
		for q: Vector3 in facing.values():
			bumps += box.size.z * 0.5 - q.z
			var p := lean * q + at
			var cell := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
			if absf(p.x - at.x) < FLAT_BACK and wall.has(cell):
				rooms.append(float(wall[cell]) - p.z)
		bumps /= facing.size()
		if rooms.is_empty() or bumps >= best:
			continue
		rooms.sort()
		best = bumps
		depth = minf(rooms[int(rooms.size() * PRESSED)], rooms[0] + GIVE)
		turned = lean * basis
		center = basis.inverse() * box.get_center()
	if best == INF:
		return null
	var back := view.inverse()
	turned = back * turned
	var place := back * (at + Vector3(0, 0, depth - GAP))
	var result := Transform3D(turned, place - turned * center)
	if _seats.size() > 128:
		_seats.clear()
	_seats[seat_key] = result
	return result


## Endireita a arma cujo modelo é torto na ficha: as duas pontas ficam à mesma distância do apoio.
static func _level(points: PackedVector3Array, basis: Basis) -> Basis:
	var box := _box(points, basis)
	var high := Vector3.ZERO
	var low := Vector3.ZERO
	var highs := 0
	var lows := 0
	for p in points:
		var q := basis * p
		if q.y > box.end.y - box.size.y * 0.15:
			high += q
			highs += 1
		elif q.y < box.position.y + box.size.y * 0.15:
			low += q
			lows += 1
	if highs == 0 or lows == 0:
		return basis
	var along := high / highs - low / lows
	return Basis(Vector3.RIGHT, -atan2(along.z, along.y)) * basis


## Inclinação do apoio no meio dele (rad, em volta do eixo X): a reta que melhor segue o perfil.
static func _slope(wall: Dictionary, at: Vector3, limit: float) -> float:
	var sum := Vector2.ZERO
	var count := 0
	var spots := PackedVector2Array()
	for cell: Vector2i in wall:
		var spot := Vector2((cell.y + 0.5) * CELL - at.y, wall[cell])
		if absf((cell.x + 0.5) * CELL - at.x) < SPINE and spot.x > -PROFILE_DOWN and spot.x < PROFILE_UP \
				and spot.y < at.z - SHALLOW:
			spots.append(spot)
			sum += spot
			count += 1
	if count < 4:
		return 0.0
	var mean := sum / count
	var both := 0.0
	var tall := 0.0
	for spot in spots:
		both += (spot.x - mean.x) * (spot.y - mean.y)
		tall += (spot.x - mean.x) * (spot.x - mean.x)
	return clampf(atan2(both, tall), -limit, limit)


## Folga da arma em `at` até o apoio: [menor, média] (m); menor negativa = entrou nele.
static func gap(wall: Dictionary, points: PackedVector3Array, at: Transform3D) -> Array[float]:
	var facing := {}
	for point in points:
		var p := at * point
		var cell := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
		if wall.has(cell):
			facing[cell] = minf(facing.get(cell, INF), float(wall[cell]) - p.z)
	var total := 0.0
	var least := INF
	for room: float in facing.values():
		total += room
		least = minf(least, room)
	return [least, total / maxi(facing.size(), 1)]


static func body_key(ctx: DressContext) -> String:
	var key := ""
	for mesh in Backpack._worn_meshes(ctx.skeleton):
		key += "|%d" % mesh.mesh.get_instance_id()
	return key


static func surface(key: String, support: Callable, view: Basis) -> Dictionary:
	if _surfaces.has(key):
		return _surfaces[key]
	var wall := {}
	for point: Vector3 in support.call():
		var p := view * point
		var cell := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
		wall[cell] = minf(wall.get(cell, INF), p.z)
	# Entre um ponto e outro da malha há pele: os buracos ficam na média dos vizinhos.
	var holes := {}
	for cell: Vector2i in wall:
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not wall.has(cell + way):
				var sum: Vector2 = holes.get(cell + way, Vector2.ZERO)
				holes[cell + way] = sum + Vector2(wall[cell], 1.0)
	for cell: Vector2i in holes:
		if (holes[cell] as Vector2).y >= 2.0:
			wall[cell] = holes[cell].x / holes[cell].y
	if _surfaces.size() > 32:
		_surfaces.clear()
	_surfaces[key] = wall
	return wall


## Pontos do modelo no espaço de `piece`, também no meio das faces compridas.
static func points_of(id: String, piece: Node3D) -> PackedVector3Array:
	if _points.has(id):
		return _points[id]
	var seen := {}
	for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null:
			continue
		var place := Transform3D.IDENTITY
		var node: Node = mesh
		while node != piece:
			if node is Node3D:
				place = (node as Node3D).transform * place
			node = node.get_parent()
		var faces := mesh.mesh.get_faces()
		faces = place * faces
		# Malha densa tem face miúda: pular algumas não deixa buraco.
		var stride := 3 * maxi(1, faces.size() / 3 / MAX_FACES)
		for i in range(0, faces.size(), stride):
			for side in 2:
				var a := faces[i + side]
				var b := faces[i + side + 1]
				var steps := maxi(1, ceili(a.distance_to(b) / STEP))
				for k in steps:
					var p := a.lerp(b, k / float(steps))
					seen[Vector3i(p * 100.0)] = p
	var points := PackedVector3Array(seen.values())
	_points[id] = points
	return points


static func _box(points: PackedVector3Array, basis: Basis) -> AABB:
	var box := AABB(basis * points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(basis * p)
	return box
