extends RefCounted
## Capacetes, capuzes e máscaras SOB MEDIDA para a cabeça de cada corpo.
##
## Em vez de um modelo fixo encaixado num osso (que fura no cabelo comprido e flutua na cabeça
## pequena), a peça é montada na hora a partir da cabeça medida: o crânio SEM o cabelo (`fit`),
## a altura da sobrancelha, dos olhos e do queixo, a frente do rosto. O mesmo capacete serve no
## homem, na mulher e em qualquer cabeça nova, sem ajuste por item ou por corpo. O capacete tem
## sempre o tamanho da cabeça: é o cabelo que amassa para caber nele (tuck_hair), e o que passa
## da borda (cabelo comprido, rabo) sai por baixo.
##
## Cada tipo de peça (o `look` da ficha do item) é uma função de montagem com cascos, abas,
## viseiras e cilindros, tudo em volta da cabeça medida. Tipo novo: uma função aqui + o nome em
## LOOKS (e em ItemDef.LOOKS, para aparecer no painel Itens). Item com modelo 3D próprio na ficha
## continua usando o modelo (ItemVisuals), não isto.
##
## A geometria sai no espaço do esqueleto, na pose em que a malha foi feita (y para cima, frente
## +Z), e é presa no osso da cabeça (rígida: capacete não dobra).
##
## Carregado por caminho (preload), sem class_name.

const LOOKS := ["hood", "helmet", "hardhat", "gasmask", "riot"]
## Voltas em torno da cabeça (estilo do jogo: poucos polígonos, faces retas).
const SEGMENTS := 18
## Cabeça padrão (item no chão, na vitrine, sem corpo para medir), em metros, com o centro do
## crânio na origem.
const DEFAULT_FIT := {"cx": 0.0, "cz": 0.0, "cy": 0.0, "rx": 0.105, "ry": 0.1, "rz": 0.12,
		"base": -0.14, "top": 0.1, "brow": 0.0, "eye": -0.035, "face_z": 0.125, "jaw_rx": 0.075}

## Cascos que cobrem o crânio: folga sobre a cabeça e espessura (m), e quanto a coroa é mais alta.
const SHELLS := {
	"hood": {"margin": 0.024, "thickness": 0.012},
	"helmet": {"margin": 0.016, "thickness": 0.01},
	"hardhat": {"margin": 0.02, "thickness": 0.01, "crown": 1.12},
	"riot": {"margin": 0.02, "thickness": 0.012},
}
## Peças com modelo próprio (tools/escultor/capacete.py), esticadas para a cabeça medida: a folga e
## a coroa são as do modelo, para o cabelo amassar só o que precisa.
const MODEL_SHELLS := {
	"combat": {"margin": 0.022, "thickness": 0.008, "crown": 1.02},
	"tactical": {"margin": 0.022, "thickness": 0.008, "crown": 1.03},
	"assault": {"margin": 0.027, "thickness": 0.01, "crown": 1.02},
	"cap": {"margin": 0.013, "thickness": 0.005, "crown": 1.12},
	"beanie": {"margin": 0.015, "thickness": 0.005, "crown": 1.14},
}
## Borda de cada modelo em metros acima da sobrancelha: [frente, lados, nuca].
const MODEL_RIMS := {"combat": [0.01, -0.05, -0.066], "tactical": [0.012, 0.012, -0.05],
		"assault": [0.004, -0.088, -0.096], "cap": [0.016, -0.004, -0.03], "beanie": [0.012, -0.04, -0.052]}
## Raios da cabeça para a qual os modelos foram feitos (RX, RY e RZ de capacete.py).
const MODEL_RADII := Vector3(0.1124, 0.1137, 0.1272)
## Crânio em relação à meia largura do rosto (a pele some embaixo do cabelo em alguns cortes, e o
## que falta sai daqui): altura acima dos olhos e fundo a partir da ponta do nariz.
const SKULL_ABOVE_EYES := 1.26
const SKULL_DEPTH := 2.2
## Meia largura do crânio (o rosto medido conta as orelhas).
const SKULL_SIDE := 0.88
## Cabelo amassado: folga até o casco (m) e, abaixo da borda, em quantos metros ele volta ao volume.
const HAIR_GAP := 0.004
const HAIR_RELEASE := 0.09
## A tira da máscara passa no máximo este tanto além do crânio.
const BAND_PRESS := 1.12

const RUBBER := Color(0.1, 0.1, 0.11)
const GLASS := Color(0.06, 0.08, 0.09)
const STEEL := Color(0.45, 0.47, 0.5)


## Mede a cabeça na pose da malha: o crânio (sem o cabelo) acima da sobrancelha vira um
## elipsoide que contém todos os pontos dele; abaixo, a parede desce sem encostar nas orelhas.
## `bind`: pose da malha (OutfitShell.bind_pose). Vazio se o corpo não tem cabeça com pele.
static func measure(skeleton: Skeleton3D, bind: Array[Transform3D]) -> Dictionary:
	var head := skeleton.find_bone("Head")
	if head == -1:
		return {}
	var base := bind[head].origin.y
	# Pele de um lado, tudo (com cabelo e barba) do outro.
	var points := PackedVector3Array()
	var everything := PackedVector3Array()
	for mesh in _head_meshes(skeleton):
		for surface in mesh.mesh.get_surface_count():
			var is_skin := _is_skin(mesh, surface)
			for vertex: Vector3 in _source_mesh(mesh).surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var at := mesh.transform * vertex
				if at.y > base:
					everything.append(at)
					if is_skin:
						points.append(at)
	if points.size() < 20:
		points = everything.duplicate()
	else:
		_complete_skull(points, base)
	if points.size() < 20:
		return {}
	var top := -INF
	for p in points:
		top = maxf(top, p.y)
	var height := top - base
	var brow := base + 0.6 * height
	var low_x := INF
	var high_x := -INF
	var low_z := INF
	var high_z := -INF
	for p in points:
		if p.y >= brow:
			low_x = minf(low_x, p.x)
			high_x = maxf(high_x, p.x)
			low_z = minf(low_z, p.z)
			high_z = maxf(high_z, p.z)
	var fit := {"cx": (low_x + high_x) / 2.0, "cz": (low_z + high_z) / 2.0, "cy": brow,
			"rx": (high_x - low_x) / 2.0, "ry": top - brow, "rz": (high_z - low_z) / 2.0,
			"base": base, "top": top, "brow": brow, "eye": base + 0.48 * height}
	# Aumenta o elipsoide até conter todos os pontos do crânio (tufo de cabelo na diagonal).
	var dome := 1.0
	var wall := 1.0
	var face_z: float = fit.cz
	var jaw := 0.0
	for p in points:
		var dx: float = (p.x - fit.cx) / fit.rx
		var dz: float = (p.z - fit.cz) / fit.rz
		if p.y >= brow:
			var dy: float = (p.y - brow) / fit.ry
			dome = maxf(dome, sqrt(dx * dx + dy * dy + dz * dz))
		elif p.y > base + 0.2 * height:
			# Laterais e nuca (orelhas, cabelo): a parede passa por fora. A frente é o rosto.
			if p.z < fit.cz + 0.4 * fit.rz:
				wall = maxf(wall, sqrt(dx * dx + dz * dz))
			face_z = maxf(face_z, p.z)
			jaw = maxf(jaw, absf(p.x - fit.cx))
	fit.rx *= maxf(dome, wall)
	fit.rz *= maxf(dome, wall)
	fit.ry *= dome
	fit["face_z"] = face_z
	fit["jaw_rx"] = jaw
	# Pontos da cabeça (para peças que seguem o contorno de perto, como as tiras da máscara).
	fit["points"] = everything
	return fit


## Malhas da cabeça (rosto com cabelo, barba), sem o equipamento.
static func _head_meshes(skeleton: Skeleton3D) -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false, false):
		if mesh.has_meta("equipment_piece") or mesh.mesh == null or mesh.skin == null:
			continue
		if load("res://characters/rig_profile.gd").body_part(mesh, skeleton) == "head":
			found.append(mesh)
	return found


## Pele (o crânio de verdade); o resto é cabelo, barba, olho, brinco. Pelo material do modelo.
static func _is_skin(mesh: MeshInstance3D, surface: int) -> bool:
	var material := mesh.mesh.surface_get_material(surface)
	return material != null and material.resource_name.begins_with("Skin")


## Em alguns cortes a pele para na linha do cabelo: põe os pontos que faltam no alto, nos lados e
## atrás do crânio, na proporção da largura do rosto.
static func _complete_skull(points: PackedVector3Array, base: float) -> void:
	var low := Vector3.INF
	var high := -Vector3.INF
	for p in points:
		low = low.min(p)
		high = high.max(p)
	var middle := (low.x + high.x) / 2.0
	var half := (high.x - low.x) / 2.0
	var eyes := base
	# Altura dos olhos: a do nariz (ponto mais à frente) mais um palmo do próprio rosto.
	for p in points:
		if p.z >= high.z - 0.001:
			eyes = p.y + half * 0.35
	var top := maxf(high.y, eyes + half * SKULL_ABOVE_EYES)
	var back := minf(low.z, high.z - half * SKULL_DEPTH)
	var center := (high.z + back) / 2.0
	points.append(Vector3(middle, top, center - half * 0.1))
	for height: float in [0.3, 0.6]:
		var y := eyes + half * height
		points.append(Vector3(middle, y, back + half * 0.25 * (height - 0.3)))
		for side: float in [-1.0, 1.0]:
			points.append(Vector3(middle + side * half * SKULL_SIDE, y, center))


# --- Cabelo embaixo do capacete ---------------------------------------------------------------

const HAIR_META := "hair_before_helmet"
## Malha de origem + capacete -> malha com o cabelo amassado (a mesma para todos iguais).
static var _tucked := {}


## Malha da cabeça como ela é (sem o cabelo amassado).
static func _source_mesh(mesh: MeshInstance3D) -> Mesh:
	return mesh.get_meta(HAIR_META) if mesh.has_meta(HAIR_META) else mesh.mesh


## Tirou o capacete: o cabelo volta.
static func release_hair(skeleton: Skeleton3D) -> void:
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", false, false):
		if mesh.has_meta(HAIR_META):
			mesh.mesh = mesh.get_meta(HAIR_META)
			mesh.remove_meta(HAIR_META)


## Amassa o cabelo que ficaria fora do casco `look` para dentro dele. Abaixo da borda volta ao
## volume normal aos poucos.
static func tuck_hair(skeleton: Skeleton3D, look: String, fit: Dictionary) -> void:
	if _shell_of(look).is_empty():
		return
	for mesh in _head_meshes(skeleton):
		var source := _source_mesh(mesh) as ArrayMesh
		if source == null:
			continue
		var key := "%s|%s|%s" % [source.get_instance_id(), look, mesh.transform]
		if not _tucked.has(key):
			_tucked[key] = [source, _tuck(mesh, source, look, fit)]
		mesh.set_meta(HAIR_META, source)
		mesh.mesh = _tucked[key][1]


static func _shell_of(look: String) -> Dictionary:
	return SHELLS.get(look, MODEL_SHELLS.get(look, {}))


## Onde vai um modelo próprio (feito para MODEL_RADII) nesta cabeça.
static func model_transform(fit: Dictionary) -> Transform3D:
	var size := Vector3(fit.rx, fit.ry, fit.rz) / MODEL_RADII
	return Transform3D(Basis.from_scale(size), Vector3(fit.cx, fit.cy, fit.cz))


static func _tuck(mesh: MeshInstance3D, source: ArrayMesh, look: String, fit: Dictionary) -> ArrayMesh:
	var shell := _shell_of(look)
	var room := Vector3.ONE * (float(shell.margin) - float(shell.thickness) - HAIR_GAP)
	var radii := Vector3(fit.rx, fit.ry * float(shell.get("crown", 1.0)), fit.rz) + room
	var rim := _rim(look, fit)
	var back := mesh.transform.affine_inverse()
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		if not _is_skin(mesh, surface):
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for i in vertices.size():
				vertices[i] = back * _pressed(mesh.transform * vertices[i], fit, radii, rim)
			arrays[Mesh.ARRAY_VERTEX] = vertices
		var eight := source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		result.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, [], {}, eight)
		result.surface_set_material(surface, source.surface_get_material(surface))
	return result


## Ponto do cabelo `at` puxado para dentro do casco (elipsoide em cima, parede reta até a borda).
static func _pressed(at: Vector3, f: Dictionary, radii: Vector3, rim: Callable) -> Vector3:
	var x: float = (at.x - f.cx) / radii.x
	var z: float = (at.z - f.cz) / radii.z
	var y: float = maxf((at.y - f.cy) / radii.y, 0.0)
	var out := sqrt(x * x + y * y + z * z)
	if out <= 1.0:
		return at
	var edge: float = rim.call(atan2(x, z))
	var below := edge - at.y
	if below >= HAIR_RELEASE:
		return at
	# Na frente (rosto) a franja abaixo da borda fica como é.
	var hold := 1.0 if below <= 0.0 else 1.0 - below / HAIR_RELEASE
	var scale := lerpf(1.0, 1.0 / out, hold)
	return Vector3(f.cx + (at.x - f.cx) * scale, f.cy + (at.y - f.cy) * scale if y > 0.0 else at.y, f.cz + (at.z - f.cz) * scale)


## Altura da borda do casco em cada direção (theta: 0 = frente).
static func _rim(look: String, f: Dictionary) -> Callable:
	if MODEL_RIMS.has(look):
		var rim: Array = MODEL_RIMS[look]
		var tall: float = f.ry / MODEL_RADII.y
		return func(theta: float) -> float:
			var side := lerpf(rim[0], rim[1], smoothstep(0.55, 1.15, absf(theta)))
			return f.brow + tall * lerpf(side, rim[2], smoothstep(1.8, 2.5, absf(theta)))
	match look:
		"hood":
			# Rosto: a borda passa na testa; dos lados desce até o pescoço.
			return func(theta: float) -> float:
				return lerpf(f.brow + 0.012, f.base - 0.05, smoothstep(0.6, 1.25, absf(theta)))
		"helmet":
			return func(theta: float) -> float:
				return lerpf(f.brow + 0.004, f.base + 0.3 * (f.top - f.base), smoothstep(0.45, 1.2, absf(theta)))
		"riot":
			return func(theta: float) -> float:
				return lerpf(f.brow + 0.01, f.base + 0.18 * (f.top - f.base), smoothstep(0.55, 1.15, absf(theta)))
	return func(theta: float) -> float: return f.brow - 0.006 - 0.02 * smoothstep(1.4, PI, absf(theta))


## O casco de `look` (SHELLS) sobre a cabeça.
static func _shell(root: Node3D, look: String, f: Dictionary, material: Material) -> void:
	var shell: Dictionary = SHELLS[look]
	var tall := f.duplicate()
	tall.ry = f.ry * float(shell.get("crown", 1.0))
	_dome(root, tall, shell.margin, shell.thickness, _rim(look, f), material)


## Monta a peça `look` em volta da cabeça `fit`. `color`: cor da ficha; `shine`: brilho da
## raridade (preto = comum).
static func build(look: String, fit: Dictionary, color: Color, shine := Color.BLACK) -> Node3D:
	var root := Node3D.new()
	root.name = "Capacete"
	match look:
		"hood":
			_hood(root, fit, color, shine)
		"helmet":
			_welding_helmet(root, fit, color, shine)
		"hardhat":
			_hard_hat(root, fit, color, shine)
		"gasmask":
			_gas_mask(root, fit, color, shine)
		"riot":
			_riot_helmet(root, fit, color, shine)
	return root


# --- Os modelos -------------------------------------------------------------------------------

## Capuz de lona: pano folgado sobre a cabeça, descendo pelos lados até o pescoço, com o rosto
## aberto e uma gola caída nos ombros.
static func _hood(root: Node3D, f: Dictionary, color: Color, shine: Color) -> void:
	var cloth := _material(color, 0.0, 0.95, shine)
	var neck: float = f.base - 0.05
	_shell(root, "hood", f, cloth)
	# Gola: um cone curto que abre da nuca para os ombros (sem passar na frente do pescoço).
	_cone(root, Vector3(f.cx, neck, f.cz - 0.01), f.rx + 0.022, f.rz + 0.02, neck - 0.07, f.rx + 0.06,
			f.rz + 0.05, deg_to_rad(70.0), deg_to_rad(290.0), 0.01, _material(color.darkened(0.12), 0.0, 0.95, shine))


## Capacete de solda: casco que cobre crânio e orelhas, máscara levantada por cima da testa com o
## visor escuro, e os pinos do pivô nos lados.
static func _welding_helmet(root: Node3D, f: Dictionary, color: Color, shine: Color) -> void:
	var shell := _material(color, 0.55, 0.45, shine)
	_shell(root, "helmet", f, shell)
	# Máscara levantada: um pedaço de casca maior em volta do pivô, na frente e no alto.
	var pivot := Vector3(f.cx, f.brow - 0.01, f.cz)
	var radii := Vector3(f.rx + 0.034, f.ry + 0.05, maxf(f.rz, f.face_z - f.cz) + 0.03)
	_patch(root, pivot, radii, deg_to_rad(-62.0), deg_to_rad(62.0), deg_to_rad(18.0), deg_to_rad(78.0), 0.012,
			_material(color.darkened(0.18), 0.5, 0.5, shine))
	_patch(root, pivot, radii * 1.012, deg_to_rad(-24.0), deg_to_rad(24.0), deg_to_rad(32.0), deg_to_rad(52.0), 0.004,
			_material(GLASS, 0.2, 0.15, Color.BLACK))
	for side in [-1.0, 1.0]:
		var at := Vector3(pivot.x + side * (radii.x - 0.006), pivot.y, pivot.z)
		_cylinder(root, at, at + Vector3(side * 0.018, 0.0, 0.0), 0.026, _material(STEEL, 0.7, 0.4, shine))


## Capacete de obra: coroa alta, aba em volta com bico na frente e friso no topo.
static func _hard_hat(root: Node3D, f: Dictionary, color: Color, shine: Color) -> void:
	var plastic := _material(color, 0.0, 0.35, shine)
	var tall := f.duplicate()
	tall.ry = f.ry * float(SHELLS.hardhat.crown)
	var margin: float = SHELLS.hardhat.margin
	_shell(root, "hardhat", f, plastic)
	# Aba: anel em volta da borda, mais larga na frente (bico) e atrás.
	_brim(root, tall, margin, _rim("hardhat", f), func(theta: float) -> float:
		return 0.024 + 0.05 * pow(maxf(cos(theta), 0.0), 3.0) + 0.012 * maxf(-cos(theta), 0.0), 0.008, plastic)
	# Friso: tira saltada da frente até a nuca, pelo alto.
	var center := Vector3(f.cx, f.cy, f.cz)
	var radii := Vector3(f.rx, tall.ry, f.rz) + Vector3.ONE * (margin + 0.008)
	_patch(root, center, radii, deg_to_rad(-7.0), deg_to_rad(7.0), deg_to_rad(8.0), deg_to_rad(90.0), 0.008, plastic)
	_patch(root, center, radii, deg_to_rad(173.0), deg_to_rad(187.0), deg_to_rad(12.0), deg_to_rad(90.0), 0.008, plastic)


## Máscara de gás: borracha no rosto (do queixo à sobrancelha), duas lentes redondas, filtro na
## frente da boca e as tiras passando atrás da cabeça.
static func _gas_mask(root: Node3D, f: Dictionary, color: Color, shine: Color) -> void:
	var rubber := _material(RUBBER, 0.0, 0.7, shine)
	var chin: float = f.base + 0.02
	var center := Vector3(f.cx, (chin + f.brow) / 2.0, f.cz)
	var radii := Vector3(f.jaw_rx + 0.016, (f.brow - chin) / 2.0 + 0.012, f.face_z - f.cz + 0.02)
	_patch(root, center, radii, deg_to_rad(-78.0), deg_to_rad(78.0), deg_to_rad(-88.0), deg_to_rad(88.0), 0.01, rubber)
	var front: float = center.z + radii.z
	for side in [-1.0, 1.0]:
		var x: float = f.cx + side * radii.x * 0.38
		var z := center.z + radii.z * sqrt(maxf(1.0 - pow(side * 0.38, 2.0), 0.0)) - 0.012
		_cylinder(root, Vector3(x, f.eye, z), Vector3(x, f.eye, z + 0.018), 0.027, _material(STEEL, 0.6, 0.4, shine))
		_cylinder(root, Vector3(x, f.eye, z + 0.012), Vector3(x, f.eye, z + 0.021), 0.021, _material(GLASS, 0.3, 0.1, Color.BLACK))
	var mouth := Vector3(f.cx, chin + 0.035, front - 0.01)
	_cylinder(root, mouth, mouth + Vector3(0, -0.03, 0.05), 0.038, _material(color, 0.3, 0.6, shine))
	_cylinder(root, mouth + Vector3(0, -0.03, 0.05), mouth + Vector3(0, -0.033, 0.056), 0.03, rubber)
	# Tiras: fitas encostadas na cabeça (por cima do cabelo), na testa e na nuca.
	for y: float in [f.brow + 0.01, f.eye - 0.01]:
		_band(root, f, y, 0.009, deg_to_rad(62.0), deg_to_rad(298.0), 0.005, rubber)


## Capacete de choque: casco fechado até as orelhas, viseira fumê descida na frente do rosto e o
## protetor de nuca.
static func _riot_helmet(root: Node3D, f: Dictionary, color: Color, shine: Color) -> void:
	var shell := _material(color, 0.35, 0.4, shine)
	var low: float = f.base + 0.18 * (f.top - f.base)
	_shell(root, "riot", f, shell)
	var center := Vector3(f.cx, f.brow, f.cz)
	var radii := Vector3(f.rx + 0.03, f.ry + 0.03, maxf(f.rz, f.face_z - f.cz) + 0.035)
	var visor := _material(Color(0.1, 0.12, 0.14, 0.5), 0.4, 0.05, Color.BLACK)
	visor.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_patch(root, center, radii, deg_to_rad(-72.0), deg_to_rad(72.0), deg_to_rad(-62.0), deg_to_rad(24.0), 0.006, visor)
	# Moldura da viseira e protetor de nuca.
	_patch(root, center, radii * 1.01, deg_to_rad(-75.0), deg_to_rad(75.0), deg_to_rad(22.0), deg_to_rad(30.0), 0.01, shell)
	var nape := Vector3(f.cx, low, f.cz)
	_cone(root, nape, f.rx + 0.018, f.rz + 0.018, f.base - 0.03, f.rx + 0.03, f.rz + 0.035,
			deg_to_rad(115.0), deg_to_rad(245.0), 0.01, _material(color.darkened(0.25), 0.3, 0.55, shine))


# --- Peças de montar ------------------------------------------------------------------------

## Casco sobre o crânio: do alto até a borda `rim(theta)` (altura da borda em cada direção;
## theta = 0 na frente, +Z). `margin`: folga sobre a cabeça; `thickness`: espessura.
static func _dome(root: Node3D, f: Dictionary, margin: float, thickness: float, rim: Callable, material: Material) -> void:
	var outer := Vector3(f.rx + margin, f.ry + margin, f.rz + margin)
	var inner := outer - Vector3.ONE * thickness
	var rows := 9
	var grid_out: Array = []
	var grid_in: Array = []
	for i in SEGMENTS + 1:
		var theta := TAU * i / SEGMENTS - PI
		var bottom: float = rim.call(theta)
		var column_out := PackedVector3Array()
		var column_in := PackedVector3Array()
		for j in rows + 1:
			# Metade de cima: elipsoide; o resto desce reto até a borda.
			var y := lerpf(f.cy + outer.y, bottom, float(j) / rows)
			column_out.append(_on_dome(f, outer, theta, y))
			column_in.append(_on_dome(f, inner, theta, y))
		grid_out.append(column_out)
		grid_in.append(column_in)
	var st := _begin()
	for i in SEGMENTS:
		for j in rows:
			_quad(st, grid_out[i][j], grid_out[i + 1][j], grid_out[i + 1][j + 1], grid_out[i][j + 1])
			_quad(st, grid_in[i][j], grid_in[i][j + 1], grid_in[i + 1][j + 1], grid_in[i + 1][j])
		# Borda (a espessura que aparece embaixo).
		_quad(st, grid_out[i][rows], grid_out[i + 1][rows], grid_in[i + 1][rows], grid_in[i][rows])
	_finish(root, st, material)


static func _on_dome(f: Dictionary, radii: Vector3, theta: float, y: float) -> Vector3:
	var up := clampf((y - f.cy) / radii.y, -1.0, 1.0)
	var spread := sqrt(1.0 - up * up) if y > f.cy else 1.0
	return Vector3(f.cx + radii.x * spread * sin(theta), y, f.cz + radii.z * spread * cos(theta))


## Aba em volta da borda do casco: sai `width(theta)` para fora, um pouco caída.
static func _brim(root: Node3D, f: Dictionary, margin: float, rim: Callable, width: Callable, thickness: float, material: Material) -> void:
	var radii := Vector3(f.rx + margin, f.ry + margin, f.rz + margin)
	var st := _begin()
	var ring_in: Array = []
	var ring_out: Array = []
	for i in SEGMENTS * 2 + 1:
		var theta := TAU * i / (SEGMENTS * 2) - PI
		var y: float = rim.call(theta)
		var w: float = width.call(theta)
		var dir := Vector3(radii.x * sin(theta), 0.0, radii.z * cos(theta))
		var flat := Vector3(sin(theta), 0.0, cos(theta))
		var a := Vector3(f.cx, y, f.cz) + dir * 0.96
		ring_in.append(a)
		ring_out.append(Vector3(f.cx, y, f.cz) + dir + flat * w + Vector3.DOWN * w * 0.25)
	for i in SEGMENTS * 2:
		var a: Vector3 = ring_in[i]
		var b: Vector3 = ring_in[i + 1]
		var c: Vector3 = ring_out[i + 1]
		var d: Vector3 = ring_out[i]
		var down := Vector3.DOWN * thickness
		_quad(st, a, b, c, d)
		_quad(st, d + down, c + down, b + down, a + down)
		_quad(st, d, c, c + down, d + down)
	_finish(root, st, material)


## Pedaço de casca de elipsoide (centro, raios), entre os ângulos theta (em volta; 0 = frente) e
## elev (para cima; 0 = altura do centro), com espessura.
static func _patch(root: Node3D, center: Vector3, radii: Vector3, theta0: float, theta1: float,
		elev0: float, elev1: float, thickness: float, material: Material) -> void:
	var columns := maxi(2, ceili((theta1 - theta0) / TAU * SEGMENTS * 1.5))
	var rows := maxi(2, ceili((elev1 - elev0) / PI * 10.0))
	var inner := radii - Vector3.ONE * thickness
	var point := func(r: Vector3, t: float, e: float) -> Vector3:
		return center + Vector3(r.x * cos(e) * sin(t), r.y * sin(e), r.z * cos(e) * cos(t))
	var st := _begin()
	for i in columns:
		var t0 := lerpf(theta0, theta1, float(i) / columns)
		var t1 := lerpf(theta0, theta1, float(i + 1) / columns)
		for j in rows:
			var e0 := lerpf(elev1, elev0, float(j) / rows)
			var e1 := lerpf(elev1, elev0, float(j + 1) / rows)
			_quad(st, point.call(radii, t0, e0), point.call(radii, t1, e0), point.call(radii, t1, e1), point.call(radii, t0, e1))
			_quad(st, point.call(inner, t0, e0), point.call(inner, t0, e1), point.call(inner, t1, e1), point.call(inner, t1, e0))
	# Bordas (a espessura que aparece).
	for i in columns:
		var t0 := lerpf(theta0, theta1, float(i) / columns)
		var t1 := lerpf(theta0, theta1, float(i + 1) / columns)
		for e in [elev0, elev1]:
			_quad(st, point.call(radii, t0, e), point.call(radii, t1, e), point.call(inner, t1, e), point.call(inner, t0, e))
	for j in rows:
		var e0 := lerpf(elev1, elev0, float(j) / rows)
		var e1 := lerpf(elev1, elev0, float(j + 1) / rows)
		for t in [theta0, theta1]:
			_quad(st, point.call(radii, t, e0), point.call(radii, t, e1), point.call(inner, t, e1), point.call(inner, t, e0))
	_finish(root, st, material)


## Saia/gola: tronco de cone de elipses (topo em `top` com raios rx0/rz0 até a altura y1 com
## raios rx1/rz1), entre os ângulos theta0 e theta1.
static func _cone(root: Node3D, top: Vector3, rx0: float, rz0: float, y1: float, rx1: float, rz1: float,
		theta0: float, theta1: float, thickness: float, material: Material) -> void:
	var st := _begin()
	var columns := maxi(2, ceili((theta1 - theta0) / TAU * SEGMENTS * 1.5))
	for i in columns:
		var t0 := lerpf(theta0, theta1, float(i) / columns)
		var t1 := lerpf(theta0, theta1, float(i + 1) / columns)
		var ring := func(t: float, rx: float, rz: float, y: float, inset: float) -> Vector3:
			return Vector3(top.x + (rx - inset) * sin(t), y, top.z + (rz - inset) * cos(t))
		var a: Vector3 = ring.call(t0, rx0, rz0, top.y, 0.0)
		var b: Vector3 = ring.call(t1, rx0, rz0, top.y, 0.0)
		var c: Vector3 = ring.call(t1, rx1, rz1, y1, 0.0)
		var d: Vector3 = ring.call(t0, rx1, rz1, y1, 0.0)
		_quad(st, a, b, c, d)
		var a2: Vector3 = ring.call(t0, rx0, rz0, top.y, thickness)
		var b2: Vector3 = ring.call(t1, rx0, rz0, top.y, thickness)
		var c2: Vector3 = ring.call(t1, rx1, rz1, y1, thickness)
		var d2: Vector3 = ring.call(t0, rx1, rz1, y1, thickness)
		_quad(st, a2, d2, c2, b2)
		_quad(st, d, c, c2, d2)
	_finish(root, st, material)


## Fita em volta da cabeça na altura `y` (meia altura `half`), entre os ângulos theta0 e theta1,
## encostada no contorno medido da cabeça naquela altura (com folga `gap`). Sem pontos medidos
## (cabeça padrão), segue o elipsoide.
static func _band(root: Node3D, f: Dictionary, y: float, half: float, theta0: float, theta1: float,
		gap: float, material: Material) -> void:
	var columns := maxi(2, ceili((theta1 - theta0) / TAU * SEGMENTS * 2.0))
	var sector := (theta1 - theta0) / columns
	var radius := func(theta: float) -> float:
		var base_r: float = 1.0 / sqrt(pow(sin(theta) / f.rx, 2.0) + pow(cos(theta) / f.rz, 2.0))
		var points: PackedVector3Array = f.get("points", PackedVector3Array())
		if points.is_empty():
			return base_r
		var best := 0.0
		for p in points:
			if absf(p.y - y) > half + 0.012:
				continue
			var dx: float = p.x - f.cx
			var dz: float = p.z - f.cz
			if absf(wrapf(atan2(dx, dz) - theta, -PI, PI)) <= sector:
				best = maxf(best, sqrt(dx * dx + dz * dz))
		# Tira de borracha aperta o cabelo volumoso (moicano, coque).
		return minf(best, base_r * BAND_PRESS) if best > 0.0 else base_r
	var st := _begin()
	var previous := Vector3.ZERO
	var previous_in := Vector3.ZERO
	for i in columns + 1:
		var t := lerpf(theta0, theta1, float(i) / columns)
		var r: float = radius.call(t) + gap
		var dir := Vector3(sin(t), 0.0, cos(t))
		var out := Vector3(f.cx, y, f.cz) + dir * r
		var inner := out - dir * 0.004
		if i > 0:
			var up := Vector3.UP * half
			_quad(st, previous + up, out + up, out - up, previous - up)
			_quad(st, previous_in + up, previous_in - up, inner - up, inner + up)
			_quad(st, previous + up, previous_in + up, inner + up, out + up)
			_quad(st, previous - up, out - up, inner - up, previous_in - up)
		previous = out
		previous_in = inner
	_finish(root, st, material)


## Cilindro fechado de `a` até `b`.
static func _cylinder(root: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(axis)
	var st := _begin()
	var count := 10
	for i in count:
		var t0 := TAU * i / count
		var t1 := TAU * (i + 1) / count
		var o0 := (side * cos(t0) + up * sin(t0)) * radius
		var o1 := (side * cos(t1) + up * sin(t1)) * radius
		_quad(st, a + o0, a + o1, b + o1, b + o0)
		_tri(st, b, b + o0, b + o1)
		_tri(st, a, a + o1, a + o0)
	_finish(root, st, material)


# --- Malha ----------------------------------------------------------------------------------

static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)


static func _finish(root: Node3D, st: SurfaceTool, material: Material) -> void:
	# Sem índice: cada face com a sua normal (faces retas, como o resto dos modelos do jogo).
	st.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mesh)


static func _material(color: Color, metallic: float, roughness: float, shine: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if shine != Color.BLACK:
		material.emission_enabled = true
		material.emission = shine
		material.emission_energy_multiplier = 0.25
	return material
