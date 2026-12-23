extends SkeletonModifier3D
## Camada de "malemolência" por cima de qualquer animação de andar/correr (estilo GTA):
##
## 1. Pés no chão (IK): cada pé procura o chão embaixo dele; em degrau, rampa ou calçada o pé
##    pisa na altura certa, o quadril desce o que for preciso e o pé deita na inclinação.
##    No chão plano não muda nada.
## 2. Corpo com peso: o tronco inclina para a frente ao arrancar, para trás ao frear e para dentro
##    da curva (pela aceleração de verdade do corpo, numa mola, não por clipe).
##
## 3. Pé cravado: o pé que pisou fica no mesmo ponto do chão até a passada tirar ele de lá (o corpo
##    gira e freia por cima dele), em vez de escorregar.
##
## Lê só o movimento do próprio esqueleto no mundo: funciona no host, nos clientes e em qualquer
## boneco com o mesmo esqueleto. Carregado por caminho (preload), sem class_name.

const LEGS := {"L": ["UpperLeg.L", "LowerLeg.L", "Foot.L"], "R": ["UpperLeg.R", "LowerLeg.R", "Foot.R"]}
## Tronco que inclina (osso: parte da inclinação).
const SPINE := {"Abdomen": 0.35, "Torso": 0.3, "Chest": 0.35}
## Quanto o quadril pode descer para o pé de baixo alcançar o chão (m).
const MAX_HIP_DROP := 0.32
## Diferença de altura que um pé corrige (acima disso é pulo/queda, não degrau).
const MAX_FOOT_FIX := 0.45
## Inclinação: rad por m/s² de aceleração, e o máximo.
const LEAN_PER_ACCEL := 0.022
const MAX_LEAN := 0.2
const LEAN_STIFFNESS := 60.0
## Pernas no ar: quanto juntar (0..1), coxa à frente (graus) e dobra do joelho (graus).
const AIR_TUCK := 0.85
## Quanto o quadril desce por unidade de passada esticada (m).
const STRIDE_HIP_DROP := 0.12
const AIR_THIGH_FORWARD := 22.0
## Distância quadril-pé no ar (fração da perna esticada: menos = joelho mais dobrado).
const AIR_REACH := 0.8
const LEAN_DAMPING := 11.0
## Pé cravado: tornozelo até isto (m) acima da altura dele de pé conta como pisando; longe mais que
## LOCK_REACH (m) do pé da animação, solta; solto, volta para a animação nesta rapidez (1/s).
const LOCK_LIFT := 0.05
const LOCK_REACH := 0.22
const LOCK_RETURN := 14.0
## Corpo mais devagar que isto (m/s): os pés assentam na pose de parado.
const LOCK_MIN_SPEED := 0.3

var mask := 1
var _legs := {}  # lado -> [coxa, canela, pé]
var _hips := -1
var _spine := {}  # osso -> parte
var _last_origin := Vector3.ZERO
var _velocity := Vector3.ZERO
var _accel := Vector3.ZERO
var _has_last := false
## Inclinação atual (x: frente/trás, z: lado) e velocidade da mola.
var _lean := Vector2.ZERO
var _lean_speed := Vector2.ZERO
var _hip_drop := 0.0
## Passada esticada (stride warping): >1 alonga o passo para a frente/trás no lugar de acelerar
## o clipe (passo curto e rápido = andar de pato). Quem define é o motion matching.
var stride := 1.0
## No ar de verdade (o jogo avisa): as pernas fecham já na saída do chão.
var airborne := false
## Quanto a pose de pernas encolhidas (montada por código) vale no ar: 0 com clipe de captura.
var tuck := 1.0
## Mãos presas num ponto do mundo (escalada: agarrar a quina). Lado -> posição global.
var hand_targets := {}
var hand_weight := 0.0
## Pés presos num ponto do mundo (escalada: pisar no topo ainda agachado). Lado -> posição global
## do tornozelo.
var foot_targets := {}
var foot_weight := 0.0
## Movimento de travessia tocando (subir, descer): a captura conduz o corpo inteiro. Sem
## inclinação de arranque, sem pés procurando o chão e sem pernas de pulo; só mãos e pés nos alvos.
var scripted := false
var _arms := {}
## Pé cravado por lado: {on, point (mundo), offset (do pé da animação até onde ele está)}.
var _locks := {}
var _plant := 0.0  # 0..1: quanto a correção dos pés vale agora (some no ar)


func setup(skeleton: Skeleton3D, collision_mask: int) -> void:
	mask = collision_mask
	for side: String in LEGS:
		var bones: Array = []
		for bone_name: String in LEGS[side]:
			bones.append(skeleton.find_bone(bone_name))
		if not bones.has(-1):
			# Comprimentos de coxa e canela pela pose de descanso (no homem o pé não é filho da
			# canela: a distância joelho-pé da animação muda quando a bacia desce).
			var hip := skeleton.get_bone_global_rest(bones[0]).origin
			var knee := skeleton.get_bone_global_rest(bones[1]).origin
			var ankle := skeleton.get_bone_global_rest(bones[2]).origin
			bones.append(hip.distance_to(knee))
			bones.append(knee.distance_to(ankle))
			_legs[side] = bones
	for side: String in ["L", "R"]:
		var arm: Array = [skeleton.find_bone("UpperArm." + side), skeleton.find_bone("LowerArm." + side), skeleton.find_bone("Wrist." + side)]
		if not arm.has(-1):
			var shoulder := skeleton.get_bone_global_rest(arm[0]).origin
			var elbow := skeleton.get_bone_global_rest(arm[1]).origin
			arm.append(shoulder.distance_to(elbow))
			arm.append(elbow.distance_to(skeleton.get_bone_global_rest(arm[2]).origin))
			_arms[side] = arm
	# Bacia: o osso de onde as pernas saem (no homem "Body", na mulher a raiz).
	if _legs.has("L"):
		_hips = skeleton.get_bone_parent(_legs.L[0])
	for bone_name: String in SPINE:
		var bone := skeleton.find_bone(bone_name)
		if bone != -1:
			_spine[bone] = SPINE[bone_name]


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or not skeleton.is_inside_tree() or delta <= 0.0:
		return
	delta = minf(delta, 0.05)
	_track_motion(skeleton, delta)
	if scripted:
		# Ao voltar, a correção dos pés recomeça do zero (sem tranco do que ficou de antes).
		_plant = 0.0
		_hip_drop = 0.0
		_lean = Vector2.ZERO
		_lean_speed = Vector2.ZERO
		_locks.clear()
	else:
		_apply_lean(skeleton, delta)
		_apply_feet(skeleton, delta)
		_apply_locks(skeleton, delta)
		_apply_air_tuck(skeleton)
	_apply_hands(skeleton)
	_apply_foot_targets(skeleton)


## Mãos nos alvos (IK de dois ossos no braço), na proporção de hand_weight.
func _apply_hands(skeleton: Skeleton3D) -> void:
	if hand_weight < 0.01:
		return
	var to_skeleton := skeleton.global_transform.affine_inverse()
	for side: String in hand_targets:
		if not _arms.has(side):
			continue
		var arm: Array = _arms[side]
		_two_bone_weighted(skeleton, arm, to_skeleton * (hand_targets[side] as Vector3), hand_weight)


## Pés nos alvos (IK de dois ossos na perna), na proporção de foot_weight.
func _apply_foot_targets(skeleton: Skeleton3D) -> void:
	if foot_weight < 0.01:
		return
	var to_skeleton := skeleton.global_transform.affine_inverse()
	for side: String in foot_targets:
		if not _legs.has(side):
			continue
		_two_bone_weighted(skeleton, _legs[side], to_skeleton * (foot_targets[side] as Vector3), foot_weight)


func _track_motion(skeleton: Skeleton3D, delta: float) -> void:
	var origin := skeleton.global_position
	if not _has_last or origin.distance_to(_last_origin) > 3.0:
		_last_origin = origin
		_has_last = true
		return
	var velocity := (origin - _last_origin) / delta
	velocity.y = 0.0
	_last_origin = origin
	var smoothing := 1.0 - exp(-14.0 * delta)
	var accel := (velocity - _velocity) / delta
	_velocity = _velocity.lerp(velocity, smoothing)
	_accel = _accel.lerp(accel, 1.0 - exp(-8.0 * delta))


func _apply_lean(skeleton: Skeleton3D, delta: float) -> void:
	if _spine.is_empty():
		return
	# Aceleração no espaço do corpo (frente = +Z do modelo).
	var body := skeleton.global_basis.orthonormalized()
	var local := body.inverse() * _accel
	var target := Vector2(clampf(local.z * LEAN_PER_ACCEL, -MAX_LEAN, MAX_LEAN),
			clampf(-local.x * LEAN_PER_ACCEL, -MAX_LEAN, MAX_LEAN))
	_lean_speed += (LEAN_STIFFNESS * (target - _lean) - LEAN_DAMPING * _lean_speed) * delta
	_lean += _lean_speed * delta
	if _lean.length_squared() < 0.00001:
		return
	# Frente/trás: gira no eixo X do corpo; lado: no eixo Z (para dentro da curva).
	for bone: int in _spine:
		var part: float = _spine[bone]
		var global_rotation := skeleton.get_bone_global_pose(bone).basis.orthonormalized()
		var tilt := Quaternion(global_rotation.inverse() * Vector3.RIGHT, _lean.x * part) \
				* Quaternion(global_rotation.inverse() * Vector3.BACK, _lean.y * part)
		skeleton.set_bone_pose_rotation(bone, (skeleton.get_bone_pose_rotation(bone) * tilt).normalized())


## Pés: chão embaixo de cada pé, quadril desce, perna dobra (IK de dois ossos), pé deita na rampa.
func _apply_feet(skeleton: Skeleton3D, delta: float) -> void:
	if _legs.size() < 2 or _hips == -1:
		return
	var to_world := skeleton.global_transform
	var to_skeleton := to_world.affine_inverse()
	var space := skeleton.get_world_3d().direct_space_state
	# Chão embaixo do próprio corpo: a altura de referência da animação.
	var root_hit := _ground(space, to_world.origin, 0.6, 0.6)
	var grounded := not root_hit.is_empty() and not airborne
	_plant = move_toward(_plant, 1.0 if grounded else 0.0, delta * (6.0 if grounded else 12.0))
	var offsets := {}
	var normals := {}
	var lowest := 0.0
	if grounded:
		var root_y: float = root_hit.position.y
		for side: String in _legs:
			var foot_world := to_world * skeleton.get_bone_global_pose(_legs[side][2]).origin
			var lift := foot_world.y - root_y
			var hit := _ground(space, Vector3(foot_world.x, root_y, foot_world.z), 0.5, 0.7)
			if hit.is_empty():
				continue
			var fix: float = hit.position.y - root_y
			if absf(fix) > MAX_FOOT_FIX:
				continue
			offsets[side] = fix
			normals[side] = hit.normal
			lowest = minf(lowest, fix)
			# O pé no alto do passo não precisa descer até o chão: só pisa quem está pisando.
			if lift > 0.25:
				offsets[side] = maxf(fix, 0.0) * 0.5
	# Passada esticada: todos os pés que tocam o chão entram (mesmo em chão plano).
	var stretch := (stride - 1.0) * _plant
	if stretch > 0.01:
		for side: String in _legs:
			if not offsets.has(side):
				offsets[side] = 0.0
				normals[side] = Vector3.UP
		# Perna mais aberta pede quadril um tiquinho mais baixo.
		lowest = minf(lowest, -stretch * STRIDE_HIP_DROP)
	var drop := clampf(lowest, -MAX_HIP_DROP, 0.0) * _plant
	_hip_drop = lerpf(_hip_drop, drop, 1.0 - exp(-12.0 * delta))
	if absf(_hip_drop) < 0.002 and offsets.values().all(func(v: float) -> bool: return absf(v) < 0.01):
		return
	# Quadril desce (no espaço do esqueleto, o "cima" do mundo).
	var up := (to_skeleton.basis * Vector3.UP)
	# Onde cada pé estava na animação (antes do quadril descer: no homem o pé é um controlador
	# preso na raiz e não desce junto com a bacia).
	var feet_before := {}
	for side: String in offsets:
		feet_before[side] = skeleton.get_bone_global_pose(_legs[side][2]).origin
	var hips_global := skeleton.get_bone_global_pose(_hips)
	hips_global.origin += up * _hip_drop
	_set_global(skeleton, _hips, hips_global)
	for side: String in offsets:
		var bones: Array = _legs[side]
		var target: Vector3 = feet_before[side] + up * float(offsets[side]) * _plant
		if stretch > 0.01:
			# Afasta o pé da bacia na direção da frente do corpo (frente = +Z do modelo).
			var forward := (to_skeleton.basis * skeleton.global_basis.z).normalized()
			var pelvis := skeleton.get_bone_global_pose(_hips).origin
			var ahead := (target - pelvis).dot(forward)
			target += forward * ahead * stretch
		_two_bone(skeleton, bones[0], bones[1], bones[2], target, bones[3], bones[4])
		# Pé deitado na inclinação do chão.
		var normal: Vector3 = (to_skeleton.basis * (normals[side] as Vector3)).normalized()
		var tilt := Quaternion(up.normalized(), normal).slerp(Quaternion.IDENTITY, 1.0 - _plant)
		var foot_now := skeleton.get_bone_global_pose(bones[2])
		foot_now.basis = Basis(tilt) * foot_now.basis
		_set_global(skeleton, bones[2], foot_now)


func _apply_locks(skeleton: Skeleton3D, delta: float) -> void:
	var to_world := skeleton.global_transform
	var to_skeleton := to_world.affine_inverse()
	var walking := _plant > 0.9 and not airborne and _velocity.length() > LOCK_MIN_SPEED
	for side: String in _legs:
		var bones: Array = _legs[side]
		var lock: Dictionary = _locks.get_or_add(side, {"on": false, "point": Vector3.ZERO, "offset": Vector3.ZERO})
		var foot := to_world * skeleton.get_bone_global_pose(bones[2]).origin
		var standing := (to_world.basis * skeleton.get_bone_global_rest(bones[2]).origin).y
		var stepping := walking and foot.y - to_world.origin.y < standing + LOCK_LIFT
		if lock.on:
			var away := Combat.flat((lock.point as Vector3) - foot)
			lock.on = stepping and away.length() < LOCK_REACH
			if lock.on:
				lock.offset = away
		elif stepping and (lock.offset as Vector3).length() < LOCK_REACH * 0.5:
			lock.on = true
			lock.point = foot + (lock.offset as Vector3)
		if not lock.on:
			lock.offset = (lock.offset as Vector3) * exp(-LOCK_RETURN * delta)
		if (lock.offset as Vector3).length_squared() > 0.00001:
			_two_bone(skeleton, bones[0], bones[1], bones[2], to_skeleton * (foot + (lock.offset as Vector3)), bones[3], bones[4])


## No ar (pulo/queda): as coxas vão para a mesma direção, um pouco à frente, e os joelhos
## dobram — pernas juntas e encolhidas em vez da tesoura aberta do clipe de pulo.
func _apply_air_tuck(skeleton: Skeleton3D) -> void:
	var weight := (1.0 - _plant) * AIR_TUCK * tuck
	if weight < 0.01 or _legs.size() < 2:
		return
	var body := skeleton.global_basis.orthonormalized().inverse()
	var up := (body * Vector3.UP).normalized()
	var forward := (body * skeleton.global_basis.z).normalized()
	for side: String in _legs:
		var bones: Array = _legs[side]
		var hip := skeleton.get_bone_global_pose(bones[0]).origin
		var foot := skeleton.get_bone_global_pose(bones[2]).origin
		var reach := (float(bones[3]) + float(bones[4])) * AIR_REACH
		# Pé embaixo do próprio quadril, um pouco à frente: as duas pernas iguais.
		var tucked := hip - up * reach * cos(deg_to_rad(AIR_THIGH_FORWARD)) + forward * reach * sin(deg_to_rad(AIR_THIGH_FORWARD))
		_two_bone(skeleton, bones[0], bones[1], bones[2], foot.lerp(tucked, weight), bones[3], bones[4])


func _ground(space: PhysicsDirectSpaceState3D, at: Vector3, above: float, below: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * above, at - Vector3.UP * below, mask)
	return space.intersect_ray(query)


## IK analítico de dois ossos: dobra o joelho para a distância certa e aponta a perna para o alvo,
## mantendo o plano do joelho da animação.
## IK do membro `bones` ([osso de cima, de baixo, ponta, comprimento de cima, de baixo]) até
## `target`, com peso: resolve o membro inteiro no alvo e mistura a pose resolvida com a da
## animação. (Arrastar o alvo em linha reta da mão até lá faz ele passar rente ao ombro no
## caminho, e o braço gira de vez.)
func _two_bone_weighted(skeleton: Skeleton3D, bones: Array, target: Vector3, weight: float) -> void:
	weight = clampf(weight, 0.0, 1.0)
	var before: Array[Quaternion] = []
	var end_position := skeleton.get_bone_pose_position(bones[2])
	for i in 3:
		before.append(skeleton.get_bone_pose_rotation(bones[i]))
	_two_bone(skeleton, bones[0], bones[1], bones[2], target, bones[3], bones[4])
	if weight >= 0.999:
		return
	for i in 3:
		skeleton.set_bone_pose_rotation(bones[i], before[i].slerp(skeleton.get_bone_pose_rotation(bones[i]), weight))
	skeleton.set_bone_pose_position(bones[2], end_position.lerp(skeleton.get_bone_pose_position(bones[2]), weight))


## Cotovelo (joelho) da pose quase na linha ombro-mão (seno do ângulo abaixo disto): sem plano.
const STRAIGHT_LIMB := 0.07
## Plano de cada membro no quadro anterior (osso de cima -> normal, espaço do esqueleto).
var _bend_side := {}


func _two_bone(skeleton: Skeleton3D, upper: int, lower: int, end: int, target: Vector3, a: float, b: float) -> void:
	if a < 0.001 or b < 0.001:
		return
	var hip := skeleton.get_bone_global_pose(upper)
	var knee := skeleton.get_bone_global_pose(lower)
	var ankle := skeleton.get_bone_global_pose(end)
	var foot_basis := ankle.basis
	var knee_before := knee.origin
	# Ponta do membro na pose: segue o osso de baixo (que aponta para +Y) pelo comprimento dele.
	var tip := knee.origin + knee.basis.y.normalized() * b
	var to_target := target - hip.origin
	var reach := clampf(to_target.length(), absf(a - b) + 0.001, a + b - 0.001)
	if to_target.length() < 0.0001:
		return
	var aim := to_target.normalized()
	# Plano do membro: o da própria pose (ombro, cotovelo e mão da captura), levado junto quando
	# o membro aponta para o alvo. O cotovelo dobra para o lado em que dobra na captura, mesmo
	# com o alvo longe da mão da pose. Membro reto na pose (sem plano) usa o do quadro anterior.
	var reach_now := tip - hip.origin
	var normal := reach_now.cross(knee.origin - hip.origin)
	var last: Vector3 = _bend_side.get(upper, Vector3.ZERO)
	if normal.length() < STRAIGHT_LIMB * a * a:
		normal = last if last != Vector3.ZERO else hip.basis.x
	else:
		normal = normal.normalized()
		var swing_from := reach_now.normalized()
		if swing_from.dot(aim) > -0.999:
			normal = Quaternion(swing_from, aim) * normal
	normal = (normal - aim * normal.dot(aim)).normalized()
	_bend_side[upper] = normal
	var side := normal.cross(aim).normalized()
	# Cotovelo resolvido (lei dos cossenos no ombro).
	var angle := acos(clampf((a * a + reach * reach - b * b) / (2.0 * a * reach), -1.0, 1.0))
	var elbow := hip.origin + (aim * cos(angle) + side * sin(angle)) * a
	# Osso de cima: leva (direção da pose, plano) para (direção resolvida, mesmo plano), sem
	# torcer o osso em volta dele mesmo.
	var upper_from := _frame((knee.origin - hip.origin).normalized(), normal)
	var upper_to := _frame((elbow - hip.origin).normalized(), normal)
	var turn_upper := upper_to * upper_from.inverse()
	hip.basis = turn_upper * hip.basis
	knee.origin = elbow
	knee.basis = turn_upper * knee.basis
	# Osso de baixo: aponta do cotovelo para o alvo (gira no próprio plano).
	var lower_now := (turn_upper * (tip - knee_before)).normalized()
	var lower_dir := (hip.origin + aim * reach - elbow).normalized()
	var lower_from := _frame(lower_now, normal)
	var lower_to := _frame(lower_dir, normal)
	knee.basis = (lower_to * lower_from.inverse()) * knee.basis
	_set_global(skeleton, upper, hip)
	_set_global(skeleton, lower, knee)
	# A ponta vai para o fim do membro novo com a orientação que tinha. (No homem o pé é um
	# controlador preso na raiz, não filho da canela: por isso a posição é posta aqui.)
	_set_global(skeleton, end, Transform3D(foot_basis, elbow + lower_dir * b))


## Base ortonormal com X = `direction` e Y = `normal` (tirada a parte de `normal` ao longo de X).
static func _frame(direction: Vector3, normal: Vector3) -> Basis:
	var y := (normal - direction * normal.dot(direction)).normalized()
	return Basis(direction, y, direction.cross(y))


## Põe a pose global de um osso convertendo para a pose local (relativa ao pai).
static func _set_global(skeleton: Skeleton3D, bone: int, wanted: Transform3D) -> void:
	var parent := skeleton.get_bone_parent(bone)
	var parent_global := skeleton.get_bone_global_pose(parent) if parent != -1 else Transform3D.IDENTITY
	var local := parent_global.affine_inverse() * wanted
	skeleton.set_bone_pose_position(bone, local.origin)
	skeleton.set_bone_pose_rotation(bone, local.basis.get_rotation_quaternion())
