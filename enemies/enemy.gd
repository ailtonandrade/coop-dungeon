class_name Enemy
extends CharacterBody3D
## Inimigo básico com navegação. MELEE corre até o herói e bate; RANGED mantém
## distância e atira. Todo ataque tem um tempo de preparo visível (a animação de preparo e o
## nome acendendo em vermelho) para dar chance de rolar. O corpo fica sempre com a cor normal:
## a gangue aparece só na cor do nome.
##
## Briga em grupo: no máximo MAX_MELEE_ATTACKERS batem ao mesmo tempo no mesmo herói; os
## outros rodeiam a CIRCLE_RADIUS esperando a vez (e a vez vai rodando). Ninguém se amontoa
## (afastam-se uns dos outros), quem leva dano chama os aliados por perto, e quem avista
## alguém leva um instante para reagir.
## A IA roda só no host; nos clientes o inimigo mostra o estado replicado.
##
## No mundo aberto a criatura tem "casa" (o ponto do gerador dela): só persegue quem chega
## a `aggro_radius`, e desiste se o alvo a arrastar para mais de `leash_radius` da casa;
## aí volta e se cura. Na arena de teste os dois raios são infinitos.

signal died(enemy: Enemy)

## MELEE e RANGED são os bandidos das gangues; CORRUPTED é o Corrompido (humano + máquina que
## deu errado: chip queimando na cabeça, rápido e furioso).
## RANGED atira de pistola; RIFLEMAN, de rifle: mira por mais tempo, de mais longe, e dói mais.
## ANDROID é o androide de segurança da Sinapse (guarda laboratórios): lento, duro, atira laser.
enum Kind { MELEE, RANGED, CORRUPTED, ANDROID, RIFLEMAN }
enum State { CHASE, WINDUP, RECOVER, STAGGER, DEAD }

const EnemyLook := preload("res://enemies/enemy_look.gd")

const STATS := {
	Kind.MELEE: {
		"id": "punk", "xp": 12, "look": {"body": "saqueador_couro", "heads": ["saqueador_mascara", "saqueador_oculos"]}, "name_color": Color(0.55, 0.85, 0.4), "scale": 1.1,
		"hp": 30.0, "speed": 3.4, "attack_range": 1.6, "windup": 0.5, "recover": 0.8,
		"damage": 12.0, "knockback": 6.0, "attack": "punch", "anims": "humanoid",
	},
	Kind.RANGED: {
		"id": "atirador", "xp": 14, "look": {"body": "saqueador_casaco", "heads": ["saqueador_turbante", "saqueador_oculos"]}, "name_color": Color(0.75, 0.6, 1.0), "scale": 1.0,
		"hp": 20.0, "speed": 3.0, "attack_range": 10.0, "windup": 0.7, "recover": 1.6,
		"damage": 10.0, "knockback": 3.0, "attack": "shoot", "anims": "humanoid",
		"ranged": true, "gun": "pistola_9mm", "bullet_speed": 20.0,
	},
	Kind.RIFLEMAN: {
		"id": "atirador_rifle", "family": "atirador", "xp": 24, "look": {"body": "saqueador_casaco", "heads": ["saqueador_mascara", "saqueador_turbante"]},
		"name_color": Color(1.0, 0.55, 0.35), "scale": 1.05,
		"hp": 32.0, "speed": 2.7, "attack_range": 15.0, "windup": 1.1, "recover": 2.0,
		"damage": 22.0, "knockback": 5.0, "attack": "shoot", "anims": "humanoid",
		"ranged": true, "gun": "rifle_de_caca", "bullet_speed": 30.0,
	},
	Kind.CORRUPTED: {
		"id": "corrompido", "xp": 18, "look": {"body": "corrompido_corpo", "heads": ["corrompido_chip", "corrompido_visor"]}, "name_color": Color(1.0, 0.45, 0.3), "scale": 1.05,
		"hp": 22.0, "speed": 5.0, "attack_range": 1.5, "windup": 0.3, "recover": 0.5,
		"damage": 9.0, "knockback": 4.0, "attack": "punch", "anims": "zombie",
	},
	Kind.ANDROID: {
		"id": "androide", "xp": 26, "look": {"body": "androide_corpo", "heads": ["androide_cabeca"]}, "name_color": Color(0.65, 0.8, 0.95), "scale": 1.08,
		"hp": 48.0, "speed": 2.5, "attack_range": 11.0, "windup": 0.9, "recover": 1.3,
		"damage": 13.0, "knockback": 3.0, "attack": "shoot", "anims": "humanoid",
		"ranged": true, "laser": Color(1.0, 0.15, 0.1),
	},
}
## Um a cada tantos atiradores dos geradores vem de rifle.
const RIFLE_SHARE := 0.35
const RANGED_MIN_DIST := 5.0
## Atirou: fica na pose do tiro por este tempo (s) antes de voltar a andar.
const SHOT_POSE_TIME := 0.35
## Altura do cano (m) e quanto ele fica à frente do corpo.
const MUZZLE := Vector2(1.35, 0.7)
## Corpo no chão: fica este tempo (s) depois da queda e afunda em CORPSE_SINK_TIME.
const CORPSE_TIME := 5.0
const CORPSE_SINK_TIME := 1.2
## Empurrão a partir do qual o golpe conta como pesado (finalizador do combo).
const HEAVY_KNOCKBACK := 6.0
## Atirador: entre um tiro e outro anda de lado (desvia), olhando para o alvo.
const STRAFE_SPEED_FACTOR := 0.6
const PROJECTILE_SPEED := 9.0
const STAGGER_TIME := 0.25
## Levou dano: fica provocado por esse tempo (persegue de longe e não recupera a vida em casa).
const PROVOKED_TIME := 10.0
## Provocado, enxerga o atirador até essa distância (tiro de longe não fica de graça).
const PROVOKED_REACH := 45.0
var _provoked := 0.0
const TURN_SPEED := 12.0
## Cor do nome enquanto prepara o golpe (o aviso para rolar).
const WINDUP_NAME_COLOR := Color(1.0, 0.2, 0.12)
## Nome em cima da cabeça: tamanho (px em 1080p), altura (m, antes da escala) e até onde aparece.
const NAME_PX := 15.0
const NAME_HEIGHT := 2.05
const NAME_DISTANCE := 20.0
## Clarão curto quando apanha (o único brilho no corpo).
const HIT_FLASH := Color(1.0, 1.0, 1.0, 0.35)
const HIT_FLASH_TIME := 0.06
## Briga em grupo (ver o topo do arquivo).
const MAX_MELEE_ATTACKERS := 2
const CIRCLE_RADIUS := 3.4
## Velocidade (rad/s) com que quem espera a vez anda em volta do herói.
const CIRCLE_DRIFT := 0.35
## Depois de bater, espera isso antes de pedir a vez de novo (os outros entram).
const TOKEN_COOLDOWN := 1.2
const SEPARATION_RADIUS := 1.3
const SEPARATION_PUSH := 2.2
## Quem leva dano chama os aliados até essa distância.
const ALERT_RADIUS := 14.0
## Avistou alguém: tempo (s) até começar a agir.
const REACTION_TIME := Vector2(0.25, 0.6)
const REACTION_SKIP_DIST := 4.0
const NET_SMOOTHING := 18.0
const NET_SNAP_DISTANCE := 3.0

var kind := Kind.MELEE
var state := State.CHASE
var health := Health.new()
var home := Vector3.ZERO
## Volta para casa: menor distância já alcançada e há quanto tempo ela não diminui.
var _home_nearest := INF
var _home_stuck := 0.0
var aggro_radius := INF
var asleep := false
var leash_radius := INF
## Poder do loot que essa criatura deixa (vem do perigo da região).
var power := 1

var _stats: Dictionary
var _target: Player
var _retarget := 0.0
var _timer := 0.0
var _facing := Vector3.FORWARD
var _knockback := Vector3.ZERO
var _model: Node3D
var _animator: CharacterAnimator
var _name_label: Label3D
## Tem a vez de bater no alvo (briga em grupo).
var _engaged := false
var _token_cooldown := 0.0
var _reaction := 0.0
var _agent: NavigationAgent3D
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _net_synced := false
var _strafe_side := 1.0
## Empurrão do último golpe (para onde ele cai).
var _last_push := Vector3.ZERO


## Ações que uma criatura usa (começo do nome; o golpe da ficha tem que estar aqui).
const ANIM_ACTIONS := ["idle", "walk", "move", "sprint", "death", "shoot", "punch"]


## Sorteia o tipo de verdade de um ponto de criaturas: parte dos atiradores vem de rifle.
static func roll_kind(wanted: int) -> int:
	return Kind.RIFLEMAN if wanted == Kind.RANGED and randf() < RIFLE_SHARE else wanted


## `data` (do NetReplicator): kind, pos e, no mundo aberto, home, aggro, leash, power.
static func create(data: Dictionary) -> Enemy:
	var enemy := Enemy.new()
	enemy.kind = data.kind
	enemy.home = data.get("home", data.get("pos", Vector3.ZERO))
	enemy.aggro_radius = data.get("aggro", INF)
	enemy.leash_radius = data.get("leash", INF)
	enemy.power = data.get("power", 1)
	return enemy


func _ready() -> void:
	_stats = STATS[kind]
	add_to_group("enemies")
	collision_layer = GameConfig.LAYER_ENEMIES
	collision_mask = GameConfig.LAYER_SOLID | GameConfig.LAYER_STAIRS | GameConfig.LAYER_PLAYERS | GameConfig.LAYER_ENEMIES

	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.9
	add_child(collision)

	_agent = NavigationAgent3D.new()
	_agent.radius = 0.4
	_agent.height = 1.8
	_agent.path_desired_distance = 0.6
	_agent.target_desired_distance = 0.6
	add_child(_agent)

	var pivot := Node3D.new()
	pivot.rotation.y = PI  # modelos olham para +Z; o jogo usa -Z como frente
	pivot.scale = Vector3.ONE * _stats.scale
	add_child(pivot)
	_model = EnemyLook.build(_stats.look, name)
	pivot.add_child(_model)
	if _stats.has("gun"):
		# Arma de verdade na mão: a mesma ficha do item que o herói usa.
		_model.set_meta("drawn_weapon", "ranged")
		ItemVisuals.dress(_model, [ItemDB.make(_stats.gun)])
	_add_name(pivot)
	# Conjunto de animação pela ficha (characters/anims/<id>.tres).
	_animator = CharacterAnimator.new(_model, AnimSets.get_set(_stats.anims), ANIM_ACTIONS)
	# Motion matching também nos inimigos (o banco é compartilhado por tipo de corpo).
	_animator.enable_matching()

	health.max_hp = _stats.hp
	add_child(health)
	health.died.connect(_on_died)


## Nome da criatura em cima da cabeça, na cor da gangue (some longe ou atrás de parede).
func _add_name(pivot: Node3D) -> void:
	_name_label = WorldText.make(Txt.t(String(GameConfig.CREATURES.get(_stats.id, _stats.id))), NAME_PX, _stats.name_color)
	(_name_label as WorldText).max_distance = NAME_DISTANCE
	_name_label.position = Vector3(0.0, NAME_HEIGHT, 0.0)
	pivot.add_child(_name_label)


func _show_windup(on: bool) -> void:
	if _name_label:
		_name_label.modulate = WINDUP_NAME_COLOR if on else (_stats.name_color as Color)


func is_targetable() -> bool:
	return state != State.DEAD


## `ranged`: tiro (prego) em vez de golpe; muda só o som.
func take_hit(amount: float, knockback := Vector3.ZERO, ranged := false) -> void:
	if state == State.DEAD:
		return
	_last_push = knockback
	if not health.take_hit(amount):
		return
	_provoked = PROVOKED_TIME
	_alert_allies()
	# Número, faísca e som em todas as máquinas (o golpe que mata também mostra o número).
	_broadcast("fx_hit", [amount, knockback.length() >= HEAVY_KNOCKBACK, ranged, Combat.flat(knockback)])
	_knockback = Combat.flat(knockback)
	if state == State.DEAD:
		return
	# Apanhar interrompe o ataque em preparo.
	state = State.STAGGER
	_timer = STAGGER_TIME
	_show_windup(false)
	_animator.react(knockback, _facing, knockback.length() >= HEAVY_KNOCKBACK, STAGGER_TIME)


func _broadcast(method: String, args: Array) -> void:
	var replicator := NetReplicator.of(self)
	if replicator:
		replicator.broadcast_fx(self, method, args)
	else:
		callv(method, args)


func fx_hit(amount: float, heavy: bool, ranged := false, push := Vector3.ZERO) -> void:
	fx_flash()
	if _animator:
		_animator.kick(push, heavy)
	var chest := global_position + Vector3.UP * 1.2
	HitFx.damage_number(self, global_position + Vector3.UP * 2.0, amount, "heavy" if heavy else "hit")
	var spark := Color(1.0, 0.75, 0.35)
	if kind == Kind.CORRUPTED:
		spark = Color(1.0, 0.25, 0.15)
	elif kind == Kind.ANDROID:
		spark = Color(0.6, 0.85, 1.0)
	HitFx.sparks(self, chest, spark, 18 if heavy else 10)
	var metal := kind == Kind.ANDROID
	if ranged:
		Sound.play("hit_metal" if metal else "bullet_body", chest)
	elif metal:
		Sound.play("hit_metal_heavy" if heavy else "hit_metal", chest)
	else:
		Sound.play("hit_heavy" if heavy else "hit", chest)
	Sound.play("enemy_hurt", chest)


func fx_die() -> void:
	var chest := global_position + Vector3.UP * 1.0
	var color: Color = _stats.get("chip", Color(1.0, 0.6, 0.25))
	HitFx.death_burst(self, chest, color)
	Sound.play("chip_burn" if kind == Kind.CORRUPTED else "enemy_destroy", chest)


func fx_alert() -> void:
	Sound.play("corrupted_alert", global_position + Vector3.UP * 1.6)


func fx_flash() -> void:
	Combat.flash(_model, HIT_FLASH, null, HIT_FLASH_TIME)


func _process(delta: float) -> void:
	if multiplayer.is_server() or not _net_synced:
		return
	if global_position.distance_to(_net_pos) > NET_SNAP_DISTANCE:
		global_position = _net_pos
	else:
		global_position = global_position.lerp(_net_pos, 1.0 - exp(-NET_SMOOTHING * delta))
	rotation.y = lerp_angle(rotation.y, _net_yaw, 1.0 - exp(-NET_SMOOTHING * delta))


## Longe do alvo (m) ou voltando para casa, a criatura decide e anda a cada 2 passos da física; parada
## sem ninguém por perto, a cada 4. De longe não se vê diferença, e o quadro com dezenas delas respira.
const FULL_PACE_RANGE := 16.0
var _pace := 1
var _waited := 0
var _waited_time := 0.0


func _next_pace() -> int:
	if state != State.CHASE or not is_on_floor() or _knockback != Vector3.ZERO:
		return 1
	if _target == null or not is_instance_valid(_target):
		return 4 if velocity == Vector3.ZERO else 2
	return 2 if global_position.distance_squared_to(_target.global_position) > FULL_PACE_RANGE * FULL_PACE_RANGE else 1


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_waited += 1
	_waited_time += delta
	if _waited < _pace and state == State.CHASE and _knockback == Vector3.ZERO:
		return
	# Um passo que vale pelos que ela pulou.
	var steps := _waited
	delta = _waited_time
	_waited = 0
	_waited_time = 0.0
	_knockback = _knockback.move_toward(Vector3.ZERO, 25.0 * delta)
	_provoked = maxf(_provoked - delta, 0.0)
	var desired := Vector3.ZERO

	if state != State.DEAD:
		_retarget -= delta
		if _retarget <= 0.0 or _target == null or not is_instance_valid(_target) or not _target.is_targetable():
			var had_target := _target != null and is_instance_valid(_target)
			var previous := _target if had_target else null
			_target = _find_target()
			_retarget = 0.5
			if _target and not had_target:
				_reaction = randf_range(REACTION_TIME.x, REACTION_TIME.y)
			# Trocou de alvo (ou perdeu): a vez de bater era no outro.
			if _target != previous:
				_release_token()
			# Corrompido avistou alguém: grito de chip queimado.
			if _target and not had_target and kind == Kind.CORRUPTED:
				_broadcast("fx_alert", [])
		_timer -= delta
		_token_cooldown = maxf(_token_cooldown - delta, 0.0)
		match state:
			State.CHASE:
				desired = _chase()
			State.WINDUP:
				if _timer <= 0.0:
					_strike()
			State.RECOVER:
				desired = _recover_move()
				if _timer <= 0.0:
					state = State.CHASE
					# Bateu: passa a vez para quem está esperando.
					if _engaged:
						_release_token()
						_token_cooldown = TOKEN_COOLDOWN
			State.STAGGER:
				if _timer <= 0.0:
					state = State.CHASE

	if desired != Vector3.ZERO:
		desired += _separation()
	velocity.x = desired.x + _knockback.x
	velocity.z = desired.z + _knockback.z
	velocity.y = 0.0 if is_on_floor() else velocity.y - GameConfig.GRAVITY * delta
	# Parada no chão (em casa, esperando, mirando): não passa pela física, que é o mais caro
	# do quadro e não mudaria nada. Qualquer empurrão, passo ou queda volta a mover.
	var resting := is_on_floor() and velocity == Vector3.ZERO
	if not resting:
		var was_on_floor := is_on_floor()
		var wanted_flat := Vector3(velocity.x, 0.0, velocity.z)
		velocity *= steps
		move_and_slide()
		velocity /= steps
		# Degrau baixo (piso, calçada, laje): sobe em vez de travar, como o herói.
		if was_on_floor and wanted_flat.length() > 0.5:
			Player.step_up(self, wanted_flat, delta)
		# Zona segura de um abrigo: criatura não entra (volta para a borda).
		if BaseManager.safe_at(global_position):
			global_position = BaseManager.push_out(global_position)
	_pace = _next_pace()

	if state == State.DEAD:
		return
	basis = basis.slerp(Basis.looking_at(_facing), minf(TURN_SPEED * delta, 1.0)).orthonormalized()
	if state == State.CHASE or (state == State.RECOVER and desired != Vector3.ZERO):
		# Recuando ou desviando de frente para o alvo, as pernas andam de costas ou de lado.
		# Perto de um jogador: motion matching (troca de passo sem tranco). Longe, o caminho
		# barato de clipes, que ninguém vê de perto.
		if _animator.matching() and _target and global_position.distance_squared_to(_target.global_position) < MATCH_RANGE * MATCH_RANGE:
			var side := Vector3.UP.cross(_facing).normalized()
			var flat := Vector3(velocity.x, 0.0, velocity.z)
			_animator.play_matched(delta, Vector2(flat.dot(side), flat.dot(_facing)), Vector2(desired.dot(side), desired.dot(_facing)), false, _stance())
			return
		var action := CharacterAnimator.locomotion_action(desired, _facing, 0.3)
		if _animator.has(action + _stance()):
			action += _stance()
		if action.begins_with("idle"):
			_animator.play(action)
		else:
			_animator.play_move(action, Vector2(desired.x, desired.z).length())
	elif state == State.RECOVER and not _in_shot_pose():
		_animator.play("idle" + _stance())


## Postura da arma ("_rifle" = arma comprida nas duas mãos), como no herói.
func _stance() -> String:
	return "_rifle" if kind == Kind.RIFLEMAN else ""


## Acabou de atirar: segura a pose do tiro.
func _in_shot_pose() -> bool:
	return _stats.has("gun") and _timer > float(_stats.recover) - SHOT_POSE_TIME


## Até onde (m) o inimigo usa motion matching (mais longe, troca de clipe simples).
const MATCH_RANGE := 22.0


func _chase() -> Vector3:
	if _target == null:
		return _return_home()
	_home_nearest = INF
	_home_stuck = 0.0
	var to := Combat.flat(_target.global_position - global_position)
	var dist := to.length()
	if dist > 0.01:
		_facing = to / dist
	# Acabou de avistar de longe: encara o alvo antes de agir (colado nele, reage na hora).
	if dist < REACTION_SKIP_DIST:
		_reaction = 0.0
	if _reaction > 0.0:
		_reaction -= get_physics_process_delta_time()
		return Vector3.ZERO

	if _is_ranged():
		if dist < RANGED_MIN_DIST:
			return -_facing * _stats.speed * 0.8
		if dist <= _stats.attack_range and _has_line_of_sight():
			_begin_windup()
			return Vector3.ZERO
		return _nav_velocity(_target.global_position)
	if not _engaged and _token_cooldown <= 0.0:
		_engaged = _attackers_on(_target) < MAX_MELEE_ATTACKERS
	if not _engaged:
		return _circle(to, dist)
	if dist <= _stats.attack_range:
		_begin_windup()
		return Vector3.ZERO
	return _nav_velocity(_target.global_position)


func _is_ranged() -> bool:
	return _stats.get("ranged", false)


## Esperando a vez: anda em volta do herói a CIRCLE_RADIUS, olhando para ele. Perto demais
## recua; longe, chega pelo caminho da navegação.
func _circle(to: Vector3, dist: float) -> Vector3:
	if dist > CIRCLE_RADIUS + 3.0:
		return _nav_velocity(_target.global_position)
	var away := -to / maxf(dist, 0.01)
	var spot := _target.global_position + away.rotated(Vector3.UP, CIRCLE_DRIFT * _strafe_side) * CIRCLE_RADIUS
	var move := Combat.flat(spot - global_position)
	if move.length() < 0.3:
		return Vector3.ZERO
	return move.normalized() * minf(_stats.speed * 0.55, move.length() * 2.0)


## Quantos outros (corpo a corpo) têm a vez de bater em `target` agora.
func _attackers_on(target: Player) -> int:
	var count := 0
	for other: Enemy in get_tree().get_nodes_in_group("enemies"):
		if other != self and other._engaged and other._target == target:
			count += 1
	return count


func _release_token() -> void:
	_engaged = false


## Afasta de aliados muito perto (não se amontoam nem atravessam).
func _separation() -> Vector3:
	var push := Vector3.ZERO
	for other: Enemy in get_tree().get_nodes_in_group("enemies"):
		if other == self:
			continue
		var gap := Combat.flat(global_position - other.global_position)
		var d2 := gap.length_squared()
		if d2 < SEPARATION_RADIUS * SEPARATION_RADIUS and d2 > 0.0001:
			var d := sqrt(d2)
			push += gap / d * (1.0 - d / SEPARATION_RADIUS)
	return push * SEPARATION_PUSH


## Levou dano: aliados por perto que ainda não estão brigando entram na briga.
func _alert_allies() -> void:
	for other: Enemy in get_tree().get_nodes_in_group("enemies"):
		if other == self or other.state == State.DEAD or other._provoked > 0.0:
			continue
		if other.global_position.distance_squared_to(global_position) <= ALERT_RADIUS * ALERT_RADIUS:
			other._provoked = PROVOKED_TIME
			other._retarget = 0.0


## Sem alvo, sem briga e parada no chão: nada muda se ela deixar de ser calculada.
func is_quiet() -> bool:
	return state == State.CHASE and _target == null and _provoked <= 0.0 and is_on_floor() and velocity == Vector3.ZERO


## Dormindo, nem física nem animação rodam (quem decide é o CreatureSpawner, pela distância).
func set_asleep(on: bool) -> void:
	asleep = on
	process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT


## Sem alvo: volta para casa e, chegando, recupera a vida.
func _return_home() -> Vector3:
	if Combat.flat(home - global_position).length() < 1.5:
		# Só recupera em casa quem parou de apanhar (senão o tiro de longe nunca mata).
		if _provoked <= 0.0:
			health.reset()
		return Vector3.ZERO
	# Casa tapada (parede, carro): sem chegar mais perto, fica onde deu em vez de empurrar a parede.
	var left := Combat.flat(home - global_position).length()
	if left < _home_nearest - 0.2:
		_home_nearest = left
		_home_stuck = 0.0
	elif _home_stuck < GameConfig.CREATURE_HOME_PATIENCE:
		_home_stuck += get_physics_process_delta_time()
	else:
		return Vector3.ZERO
	_facing = Combat.flat(home - global_position).normalized()
	return _nav_velocity(home)


func _nav_velocity(target: Vector3) -> Vector3:
	if _agent.target_position.distance_to(target) > 0.5:
		_agent.target_position = target
	var next := Combat.flat(_agent.get_next_path_position() - global_position)
	if next.length_squared() < 0.0001:
		return Vector3.ZERO
	return next.normalized() * _stats.speed


## Atirador entre tiros: anda de lado em volta do alvo, sempre olhando para ele.
func _recover_move() -> Vector3:
	if not _is_ranged() or _target == null or _timer < 0.2 or _in_shot_pose():
		return Vector3.ZERO
	var to := Combat.flat(_target.global_position - global_position)
	if to.length() < 0.01:
		return Vector3.ZERO
	_facing = to.normalized()
	return _facing.cross(Vector3.UP) * _strafe_side * _stats.speed * STRAFE_SPEED_FACTOR


func _begin_windup() -> void:
	state = State.WINDUP
	_timer = _stats.windup
	_show_windup(true)
	if _stats.has("gun"):
		# Ergue a arma e mira: é o aviso de que vem tiro.
		_animator.play("idle_aim" + _stance(), 0.0, true, 0.2)
	else:
		_animator.play(_stats.attack, _stats.windup + 0.2, true)


func _strike() -> void:
	state = State.RECOVER
	_timer = _stats.recover
	_strafe_side = -1.0 if randf() < 0.5 else 1.0
	_show_windup(false)
	if not _is_ranged():
		for body in Combat.query_arc(self, _facing, _stats.attack_range + 0.4, 100.0, GameConfig.LAYER_PLAYERS):
			body.take_hit(_stats.damage, _facing * _stats.knockback)
	elif _stats.has("gun"):
		_shoot_gun()
	elif _target:
		var from := global_position + Vector3.UP * 1.1 + _facing * 0.5
		var dir := (_target.global_position + Vector3.UP * 1.0 - from).normalized()
		# Androide: raio de laser fino e comprido.
		Projectile.fire(self, from, dir, PROJECTILE_SPEED * 1.6, _stats.damage,
				GameConfig.LAYER_PLAYERS, _stats.laser, Vector3(0.08, 0.08, 0.9))


## Bala saindo do cano, com o visual e o som da arma da ficha. Mais lenta que a do herói, para dar
## tempo de rolar.
func _shoot_gun() -> void:
	_animator.play("shoot" + _stance(), SHOT_POSE_TIME, true, 0.05)
	if _target == null:
		return
	var gun := ItemDB.def({"id": _stats.gun})
	var from := global_position + Vector3.UP * MUZZLE.x + _facing * MUZZLE.y
	var dir := (_target.global_position + Vector3.UP * 1.0 - from).normalized()
	var look: Array = Player.PROJECTILE_LOOKS.bala
	Projectile.fire(self, from, dir, _stats.bullet_speed, _stats.damage, GameConfig.LAYER_PLAYERS,
			look[0], look[1], false, look[2], {"sound": String(gun.get("shot_sound", "shot_9mm"))})


func _has_line_of_sight() -> bool:
	var query := PhysicsRayQueryParameters3D.create(
			global_position + Vector3.UP * 1.1, _target.global_position + Vector3.UP * 1.1, GameConfig.LAYER_SOLID)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Jogador de pé mais perto dentro do alcance de perseguição e sem sair do limite da casa.
## O alvo atual tem uma folga, para a criatura não desistir na borda do alcance.
func _find_target() -> Player:
	var best: Player = null
	var best_dist := INF
	for player: Player in get_tree().get_nodes_in_group("players"):
		var dist := player.global_position.distance_squared_to(global_position)
		var reach := aggro_radius * (1.5 if player == _target else 1.0)
		if _provoked > 0.0:
			reach = maxf(reach, PROVOKED_REACH)
		if not player.is_targetable() or dist > reach * reach:
			continue
		if Combat.flat(player.global_position - home).length() > leash_radius:
			continue
		if dist < best_dist:
			best = player
			best_dist = dist
	return best


func _on_died() -> void:
	_broadcast("fx_die", [])
	_become_dead()
	_animator.play_death(_last_push, _facing, _last_push.length() >= HEAVY_KNOCKBACK)
	# Loot e missão contam pela família (atirador de rifle é um atirador).
	var family := String(_stats.get("family", _stats.id))
	Loot.roll_drops(self, power + randi_range(0, 1), family)
	_grant_xp()
	Quests.on_kill(family)
	died.emit(self)
	_leave_corpse()


## O corpo termina a queda, fica no chão um tempo e afunda.
func _leave_corpse() -> void:
	var tween := create_tween()
	tween.tween_interval(_animator.length(_animator.current) + CORPSE_TIME)
	tween.tween_callback(set_physics_process.bind(false))
	tween.tween_property(self, "global_position:y", -0.8, CORPSE_SINK_TIME).as_relative()
	tween.tween_callback(queue_free)


## XP para todo o time por perto (co-op: ninguém precisa dar o último golpe).
func _grant_xp() -> void:
	var amount := roundi(float(_stats.get("xp", 10)) * (1.0 + 0.25 * (maxi(power, 1) - 1)))
	for player: Player in get_tree().get_nodes_in_group("players"):
		if player.global_position.distance_to(global_position) <= GameConfig.XP_SHARE_RADIUS:
			player.add_xp(amount)


func _become_dead() -> void:
	state = State.DEAD
	collision_layer = 0
	collision_mask = GameConfig.LAYER_SOLID
	remove_from_group("enemies")
	_engaged = false
	_show_windup(false)
	if _name_label:
		_name_label.visible = false


## Rede

func get_net_state() -> Array:
	return [global_position, rotation.y, _animator.net_state(), state, health.hp]


func apply_net_state(s: Array) -> void:
	_net_pos = s[0]
	_net_yaw = s[1]
	if not _net_synced:
		_net_synced = true
		global_position = _net_pos
		rotation.y = _net_yaw
	_animator.apply_net_state(s[2])
	health.hp = s[4]
	var new_state: State = s[3]
	if new_state == state:
		return
	state = new_state
	if state == State.DEAD:
		_become_dead()
	else:
		_show_windup(state == State.WINDUP)
