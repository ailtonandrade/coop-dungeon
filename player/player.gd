class_name Player
extends CharacterBody3D
## Herói. Movimento relativo à câmera isométrica, com mira separada do movimento (twin-stick):
## analógico direito ou mouse miram, e o herói anda de costas e de lado olhando para a mira.
## No host (ou offline) ele simula tudo a partir do PlayerInput, seja o controle local
## ou os comandos que chegam pela rede. Nos clientes ele só mostra o estado replicado.

signal downed
signal revived
## O inventário mudou (no dono, para a tela de inventário se atualizar).
signal inventory_updated

const Stairs := preload("res://world/stairs.gd")

## Modelo provisório por jogador da sala (P1 a P4) (Quaternius, CC0). Para trocar, basta outro .glb na mesma
## escala (1 unidade = 1 m, pé na origem) com animações Idle, Run, Roll, Sword_Slash e Death.
## As animações são pedidas por ação (ficha characters/anims/humanoid.tres); pulo, queda e escalada vêm do
## modelo se ele tiver, senão de ProceduralAnims.
const MODELS: Array[PackedScene] = [
	preload("res://assets/characters/Adventurer.glb"),
	preload("res://assets/characters/Beach.glb"),
	preload("res://assets/characters/Suit.glb"),
]
## Suavização da posição replicada nos clientes (maior = segue mais rápido).
const NET_SMOOTHING := 18.0
const NET_SNAP_DISTANCE := 3.0
## Dano sem arma corpo a corpo.
const UNARMED_DAMAGE := 5.0
## Golpes do combo corpo a corpo, em ordem. Apertar ataque durante um golpe encadeia o próximo.
## "damage" é o multiplicador sobre o dano da arma (x10). "windup" é o tempo até o golpe acertar.
const COMBO: Array[Dictionary] = [
	{"damage": 10.0, "knockback": 3.0, "windup": 0.18, "recovery": 0.3, "lunge": 2.5},
	{"damage": 10.0, "knockback": 3.0, "windup": 0.18, "recovery": 0.3, "lunge": 2.5},
	{"damage": 22.0, "knockback": 8.0, "windup": 0.32, "recovery": 0.42, "lunge": 3.2},
]
## Em que fração da animação de golpe ("slash") a lâmina passa pela frente (para casar com o acerto).
const SLASH_IMPACT := 0.4
## Segundos entre os envios do treino das habilidades ao dono (para o save dele).
const PROGRESS_SYNC_TIME := 5.0
## Depois de atirar, por quanto tempo as pernas correm com a animação de "correr atirando".
const SHOOT_POSE_TIME := 0.35
## Projétil de cada tipo de arma: [cor, tamanho, desenho].
const PROJECTILE_LOOKS := {
	"prego": [Color(0.78, 0.78, 0.8), Vector3(0.03, 0.03, 0.25), "nail"],
	"bala": [Color(1.0, 0.82, 0.45), Vector3(0.02, 0.02, 0.3), "bullet"],
	"chumbo": [Color(0.9, 0.75, 0.5), Vector3(0.025, 0.025, 0.12), "pellet"],
}
## Alcance padrão (m) quando a arma não diz: tiro não pode atravessar o mapa.
const PROJECTILE_RANGE := {"prego": 20.0, "bala": 28.0, "chumbo": 12.0}
var _empty_warning := 0.0
## Granada: força do arremesso, dano no centro e espera entre uma e outra.
const GRENADE_THROW_SPEED := 9.0
const GRENADE_DAMAGE := 60.0
const GRENADE_COOLDOWN := 1.0
var grenade_cooldown := 0.0
## Atirando numa animação que não levanta o braço (correr de costas/de lado, pular): o braço
## da arma fica esticado por cima (AimArm). O host decide; vai aos clientes no estado.
var _arm_aim := false
var _aim_arm_node: AimArm
const ARM_POSES := ["idle_aim", "shoot", "idle_aim_rifle", "shoot_rifle"]
## Armas compridas: seguradas com as duas mãos, coronha no ombro (clipes "<ação>_rifle").
const LONG_GUN_LOOKS := preload("res://items/wearing/gun_grip.gd").LONG_LOOKS
## Tempo no ar antes de virar a pose de queda (descer degrau ou quina não chega nisso).
const FALL_POSE_DELAY := 0.22

enum State { NORMAL, DODGING, ATTACKING, CLIMBING, DOWNED, LADDER }

## Distância de uma passada (um som de passo a cada uma).
const STEP_STRIDE := 2.4
var _step_last := Vector3.ZERO
var _step_distance := 0.0


## Máquina dona do jogador (id de rede) e o slot do controle nela.
var owner_peer := 1
var slot := 0
## Posição na sala (P1 a P4): define cor e modelo.
var index := 0
var display_name := ""
## Modo construtor (world/god_mode.gd): anda, mas não luta e as criaturas ignoram.
var building := false
## Modo de construção da base (/construir, LB+RB): anda, não luta; continua alvo das criaturas
## (fora da zona segura). O host decide pelo comando "base_mode".
var base_building := false
## Arma na mão: "melee" ou "ranged" (a outra fica no coldre). Muda ao bater ou atirar.
var drawn_weapon := "melee"
## Botão de ataque que puxou a arma e ainda não foi solto (-1 = nenhum).
var _drawing := -1
## Inventário: no host é o de verdade; no dono é a cópia que ele recebe; nos outros fica vazio.
var inventory := Inventory.new()
var progress := Progression.new()
## Personagem da máquina do dono (para salvar nele); visual escolhido na criação.
var character_id := ""
var model_id := ""
var chip_color := 0
## Aparência da ficha (cabelo, barba, pele, cor do cabelo: Characters.sanitize_look).
var look := {}
var state := State.NORMAL
var health := Health.new()
var revive_progress := 0.0
var potion_cooldown := 0.0

var _facing := Vector3.FORWARD
var _move := Vector3.ZERO
var _knockback := Vector3.ZERO
var _state_timer := 0.0
var _dodge_dir := Vector3.ZERO
var _dodge_cooldown := 0.0
var _arrow_cooldown := 0.0
var _melee_cooldown := 0.0
var _combo_step := 0
var _combo_queued := false
var _hit_done := false
var _hitstop := 0.0
var _anim_lock := 0.0
## Quanto o herói está virando (rad/s, + para a esquerda): correndo numa curva, inclina o corpo.
var _turn_rate := 0.0
var _last_facing := Vector3.FORWARD
const LEAN_TURN_RATE := 2.2
var _shoot_pose := 0.0
var _aim_dir := Vector3.ZERO
var _coyote := 0.0
var _jump_buffer := 0.0
## Velocidade que o controle pede (antes da inércia), para o motion matching prever.
var _wish := Vector3.ZERO
## Travessia (escalada de borda, escada de alçapão): componente à parte.
const TraversalScript := preload("res://player/traversal.gd")
var _traversal := TraversalScript.new(self)
## Pulo: tempo mínimo entre pulos e depois de pousar (s).
const JUMP_COOLDOWN := 0.55
const JUMP_LAND_REST := 0.25
var _jump_rest := 0.0
var _was_airborne := false
## Pulo da captura: agacha um instante (JUMP_WINDUP) e o impulso sai no instante em que o pé
## deixa o chão no clipe (CharacterAnimator.takeoff_time). Correndo, usa o pulo de corrida.
const JUMP_WINDUP := 0.16
## O trecho no ar do clipe (decolagem até o pé voltar) é tocado no tempo exato do pulo físico
## (2·JUMP_VELOCITY/GRAVITY): a aterrissagem da captura bate com o chão de verdade, e a pose de
## queda só entra se o herói cair além do pulo (beirada). Velocidade do clipe limitada a esta faixa.
const JUMP_ANIM_RATE_MIN := 0.7
const JUMP_ANIM_RATE_MAX := 2.2
var _jump_air_time := 0.0
const JUMP_RUN_SPEED := 4.0
## Meia-volta: comando para trás do corpo (cosseno abaixo de TURN180_ALIGN) a partir de
## TURN180_MIN_SPEED toca a virada da captura; o corpo gira seguindo o giro gravado no clipe
## (CharacterAnimator.root_yaw), com o pé de apoio plantado, em vez de girar com as pernas correndo.
const TURN180_ALIGN := -0.55
const TURN180_MIN_SPEED := 1.6
## A virada de pé gravada é lenta (1,6 s); no jogo ela toca neste ritmo (giro de ~0,55 s).
const TURN180_STAND_RATE := 3.0
## Virada de pé: com esta fração do giro feita, o controle volta (o resto do giro acontece já
## andando, e o fim parado da captura não segura o herói).
const TURN180_STAND_RELEASE := 0.85
## Mistura curta na entrada: com mistura longa as pernas do trote e da virada se somam e o pé desliza.
const TURN180_BLEND := 0.04
## O comando para trás vale contra a direção do corpo em qualquer momento dos últimos
## TURN180_MEMORY segundos: um toquinho para o lado logo antes (que já gira o corpo uns 80°)
## não transforma a inversão num giro comum, que patina.
const TURN180_MEMORY := 0.3
## Caminho curto para o lado contrário ao do clipe (só há a virada para um lado): até este ângulo
## o giro do clipe é espelhado; acima, gira pelo lado do clipe.
const TURN180_MIRROR_MAX := deg_to_rad(150.0)
## Abaixo disto (rad) o corpo conta como ainda não virado (inversão seca, sem toquinho).
const TURN180_ALREADY_MIN := deg_to_rad(10.0)
var _turning := false
## Direções recentes do corpo: [[segundos atrás, direção], ...] (TURN180_MEMORY).
var _facing_trail: Array = []
var _turn_t := 0.0
var _turn_clip_rate := 1.0
var _turn_action := ""
var _turn_scale := 1.0
var _turn_from := Vector3.FORWARD
var _turn_to := Vector3.FORWARD
var _turn_speed_in := 0.0
## Aterrissagem: no ar por mais que isto (s) é queda forte; clipes tocados nesta velocidade.
const LAND_HARD_AIR_TIME := 1.1
const LAND_ANIM_RATE := 1.4
var _jump_windup := -1.0
var _jump_action := "jump"
var _animator: CharacterAnimator
var _model: Node3D
var _input: PlayerInput
var _net_pos := Vector3.ZERO
var _net_yaw := 0.0
var _net_synced := false
var _visual := []
var _air_time := 0.0
## Treino de habilidade ainda não mandado ao dono (vai junto a cada poucos segundos).
var _progress_dirty := false
var _progress_sync := 0.0

@onready var _ring: MeshInstance3D = $Ring
@onready var _tag: Label3D = $Tag


func setup(data: Dictionary) -> void:
	owner_peer = data.peer
	slot = data.slot
	index = data.index
	display_name = data.get("name", "")
	inventory = Inventory.from_dict(data.get("inventory", {}))
	# Cópia de herói de outro PC não recebe o inventário (privado): fica vazio aqui.
	if inventory.is_empty() and data.has("inventory"):
		inventory = Inventory.starter()
	# (Ainda fora da árvore: pergunta ao NetService quem é o host.)
	if NetService.multiplayer.is_server():
		inventory.upgrade_kit()
	progress = Progression.from_dict(data.get("progress", {}))
	character_id = str(data.get("character", ""))
	model_id = str(data.get("model", ""))
	chip_color = int(data.get("chip_color", index))
	look = data.get("look", {})
	_visual = data.get("visual", inventory.visual())
	# No host (só ele recebe o inventário): o visual vai junto para as outras máquinas, que
	# não veem o inventário.
	if data.has("inventory"):
		data["visual"] = inventory.visual()
		_visual = data.visual


func _ready() -> void:
	add_to_group("players")
	if multiplayer.is_server():
		if owner_peer == multiplayer.get_unique_id():
			_input = PlayerInput.local(slot)
		else:
			_input = NetService.remote_input(owner_peer, slot)
	collision_layer = GameConfig.LAYER_PLAYERS
	collision_mask = GameConfig.LAYER_SOLID | GameConfig.LAYER_STAIRS | GameConfig.LAYER_ENEMIES
	# Descendo um degrau (meio-fio, piso) o herói continua grudado no chão, andando, em vez de
	# "cair" 20 cm. Pulando (subindo) o encaixe não vale.
	floor_snap_length = STEP_HEIGHT + 0.06
	health.max_hp = GameConfig.PLAYER_MAX_HP
	add_child(health)
	health.died.connect(_on_died)

	var color := GameConfig.PLAYER_COLORS[index]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = material
	# Sem círculo no chão: o herói se distingue pelo próprio visual.
	_ring.visible = false
	# Anel discreto: fino, um pouco translúcido e sem sombra (é marcação, não objeto).
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color.a = 0.8
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tag.modulate = color

	var body: String = model_id if Characters.MODELS.has(model_id) else ["Adventurer", "Woman"][index % 2]
	_model = Characters.build_model({"model": body, "chip_color": chip_color, "look": look})
	$Model.add_child(_model)
	_animator = CharacterAnimator.new(_model, AnimSets.get_set("humanoid"))
	_animator.enable_feel(GameConfig.LAYER_SOLID)
	_animator.on_stair_step(func(at: Vector3) -> void: Sound.play("step", at))
	_animator.enable_matching()
	_setup_aim_arm()
	ItemVisuals.dress(_model, _visual)
	# Veste de novo logo depois de nascer: na entrada do mundo o esqueleto ainda não tinha a
	# pose da animação (as peças podiam ficar fora do lugar ou sem aparecer até trocar algo).
	get_tree().create_timer(0.25).timeout.connect(_redress)
	get_tree().create_timer(1.0).timeout.connect(_redress)
	if multiplayer.is_server():
		inventory.changed.connect(_on_inventory_changed)
		_apply_stats()
		# Missões que começam por item (o diário da mochila) e objetivos "pegar".
		Quests.check_items.call_deferred(self)
		# Depois de nascer em todo mundo, o dono recebe o inventário (e salva o kit inicial).
		_send_inventory.call_deferred()


## Veste o modelo com o que está equipado agora (e a arma certa na mão).
func _redress() -> void:
	if not is_instance_valid(_model):
		return
	ItemVisuals.dress(_model, _visual)
	WeaponCarry.set_drawn(_model, drawn_weapon)


## Braço da arma esticado por cima das corridas de costas e de lado (AimArm).
func _setup_aim_arm() -> void:
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var arm := AimArm.new()
	if arm.setup(_model.find_child("AnimationPlayer", true, false), skeletons[0]):
		skeletons[0].add_child(arm)
		_aim_arm_node = arm
	else:
		arm.free()


## Criaturas podem mirar neste herói (não está caído nem construindo).
func is_targetable() -> bool:
	return state != State.DOWNED and not building and not base_building and not BaseManager.safe_at(global_position) \
			and not editor_shield()


const EDITOR_SHIELD := "owner_editor_shield"


## Dono do jogo com um editor aberto (/missoes, /editar): as criaturas não miram e nada fere os
## heróis desta máquina (quem roda o editor é sempre o host).
static func set_editor_shield(reason: String, on: bool) -> void:
	var reasons: Dictionary = Engine.get_meta(EDITOR_SHIELD, {})
	if on:
		reasons[reason] = true
	else:
		reasons.erase(reason)
	Engine.set_meta(EDITOR_SHIELD, reasons)


static func editor_shield() -> bool:
	return not (Engine.get_meta(EDITOR_SHIELD, {}) as Dictionary).is_empty()


## Está caído esperando reviver (construindo não conta como caído).
func is_downed() -> bool:
	return state == State.DOWNED


func is_dodging() -> bool:
	return state == State.DODGING


func teleport_to(target: Vector3) -> void:
	global_position = target
	velocity = Vector3.ZERO
	_move = Vector3.ZERO
	reset_physics_interpolation()


func take_hit(amount: float, knockback := Vector3.ZERO, _ranged := false) -> void:
	# Zona segura da base, construindo a base (/construir) ou o dono com um editor aberto
	# (/editar, /missoes): nada fere e as criaturas não miram. Pausa e inventário não protegem.
	if BaseManager.safe_at(global_position) or base_building or editor_shield():
		return
	# A rolada dá invulnerabilidade, como no gênero (e esquivar treina Resiliência).
	if state == State.DODGING:
		train("resiliencia", 0.5)
		return
	if state == State.DOWNED:
		return
	# Armadura reduz o dano: 25 de armadura deixa passar 2/3.
	amount *= 100.0 / (100.0 + armor() * 2.0)
	if health.take_hit(amount):
		_knockback = Combat.flat(knockback)
		_fx("fx_hurt", [amount, _knockback])
		_fx("fx_shake", [0.25])
		# Parado ou andando devagar, sem estar no meio de um golpe: a animação de impacto pelo
		# lado do golpe. Correndo ou atacando, só o tranco (não tira o controle do jogador).
		if state == State.NORMAL and _anim_lock == 0.0 and Combat.flat(_move).length() < 2.0 and is_on_floor():
			var heavy := knockback.length() >= 6.0
			_animator.react(knockback, _facing, heavy, 0.55 if heavy else 0.35)
			_anim_lock = 0.45 if heavy else 0.25
		train("vigor", amount / 4.0)
		train("resiliencia", 1.0)


func revive(fraction: float) -> void:
	health.reset(fraction)
	_fx("fx_sound", ["revive"])
	revive_progress = 0.0
	state = State.NORMAL
	_animator.play("idle")
	revived.emit()


## Jogador desta máquina (a câmera e a HUD daqui cuidam dele).
## Segundos até poder rolar de novo (o host simula; no cliente fica 0).
func dodge_cooldown_left() -> float:
	return _dodge_cooldown


## No ar (pulo ou queda), pelo último quadro de física deste herói.
func is_airborne() -> bool:
	return _was_airborne


func is_local() -> bool:
	return owner_peer == multiplayer.get_unique_id()


func _process(delta: float) -> void:
	if is_local():
		InputService.set_aim_anchor(slot, global_position)
	_tag.text = "P%d" % (index + 1)
	# Câmera atrás do herói: a etiqueta do próprio herói só atrapalharia a vista.
	_tag.visible = not (InputService.behind_view and is_local())
	if state == State.DOWNED:
		_tag.text += "  ✚ %d%%" % int(revive_progress * 100.0)
	if not multiplayer.is_server() and _net_synced:
		if global_position.distance_to(_net_pos) > NET_SNAP_DISTANCE:
			global_position = _net_pos
		else:
			global_position = global_position.lerp(_net_pos, 1.0 - exp(-NET_SMOOTHING * delta))
		rotation.y = lerp_angle(rotation.y, _net_yaw, 1.0 - exp(-NET_SMOOTHING * delta))
	_footsteps()
	_blend_aim_arm(delta)


func _blend_aim_arm(delta: float) -> void:
	_animator.set_two_handed(holds_long_gun())
	if _aim_arm_node == null:
		return
	_aim_arm_node.long_gun = holds_long_gun()
	var wanted := 1.0 if _arm_aim and state == State.NORMAL and not ARM_POSES.has(_animator.current) else 0.0
	_aim_arm_node.influence = move_toward(_aim_arm_node.influence, wanted, delta * 8.0)


## Passos: um a cada passada andada no chão, em todas as máquinas, pelo quanto o herói se moveu
## (sem nada pela rede). Correndo, as passadas vêm mais rápido sozinhas.
func _footsteps() -> void:
	var now := global_position
	var moved := now - _step_last
	_step_last = now
	# Na escada o som sai de cada pé pisando no degrau (LocomotionFeel).
	if _animator.on_stairs():
		_step_distance = 0.0
		return
	var flat_moved := Vector2(moved.x, moved.z).length()
	var on_ground := absf(moved.y) < 0.03 and state in [State.NORMAL, State.ATTACKING]
	if not on_ground or flat_moved > 1.0 or flat_moved < 0.001:
		_step_distance = minf(_step_distance, STEP_STRIDE * 0.5)
		return
	_step_distance += flat_moved
	if _step_distance >= STEP_STRIDE:
		_step_distance -= STEP_STRIDE
		Sound.play("step", now)


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	# Sem chão carregado embaixo (bloco ainda chegando): espera parado em vez de cair.
	var streamer := WorldStreamer.of(self)
	if streamer and not streamer.is_ready_at(global_position):
		return
	_input.begin_tick()
	_progress_sync -= delta
	if _progress_dirty and _progress_sync <= 0.0:
		_send_inventory()
	_dodge_cooldown = maxf(_dodge_cooldown - delta, 0.0)
	_arrow_cooldown = maxf(_arrow_cooldown - delta, 0.0)
	_melee_cooldown = maxf(_melee_cooldown - delta, 0.0)
	potion_cooldown = maxf(potion_cooldown - delta, 0.0)
	grenade_cooldown = maxf(grenade_cooldown - delta, 0.0)
	_anim_lock = maxf(_anim_lock - delta, 0.0)
	if delta > 0.0:
		var turned := signf(_last_facing.cross(_facing).y) * _last_facing.angle_to(_facing)
		_turn_rate = lerpf(_turn_rate, turned / delta, 1.0 - exp(-10.0 * delta))
		_last_facing = _facing
	_shoot_pose = maxf(_shoot_pose - delta, 0.0)
	_coyote = GameConfig.COYOTE_TIME if is_on_floor() else maxf(_coyote - delta, 0.0)
	# Pousou depois de um tempo no ar (pulo, queda de um muro): baque no chão e, parado, amortece
	# dobrando os joelhos.
	# Movimento de travessia (subir, descer) não é queda: pousa pela própria captura.
	if state == State.CLIMBING:
		_air_time = 0.0
	elif is_on_floor():
		if _air_time > 0.35:
			_fx("fx_sound", ["land"])
			if _air_time > 0.5 and state == State.NORMAL and Combat.flat(_move).length() < 0.5:
				# Queda longa: aterrissagem forte (agacha e se levanta); senão, amortece dobrando os joelhos.
				# Os clipes começam no contato com o chão (ficha do clipe com root_motion "land").
				var hard := _air_time > LAND_HARD_AIR_TIME and _animator.has("land_hard")
				var action := "land_hard" if hard else "land"
				var duration := _animator.length(action) / LAND_ANIM_RATE
				_animator.play(action, duration, true, 0.06)
				_anim_lock = duration * (0.7 if hard else 0.45)
		_air_time = 0.0
	else:
		_air_time += delta
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if _input.just_pressed(InputService.Action.JUMP):
		_jump_buffer = GameConfig.JUMP_BUFFER

	# Hit-stop: congela o atacante um instante quando o golpe conecta, pra dar peso.
	if _hitstop > 0.0:
		_hitstop -= delta
		_input.defer()
		_animator.set_frozen(true)
		return
	_animator.set_frozen(false)

	var dir := _input_dir()
	_aim_dir = Vector3(_input.aim.x, 0.0, _input.aim.y).normalized() if _input.aim.length_squared() > 0.01 else Vector3.ZERO
	var desired := Vector3.ZERO
	# Golpe, esquiva, escalada ou queda interrompem a meia-volta.
	if state != State.NORMAL:
		_turning = false
		_facing_trail.clear()
	_traversal.settle(delta)
	if state == State.NORMAL:
		_traversal.unbury(delta)
	match state:
		State.NORMAL:
			desired = _update_normal(delta, dir)
		State.ATTACKING:
			desired = _update_attack(delta, dir)
		State.DODGING:
			desired = _update_dodge(delta)
		State.CLIMBING:
			_update_climb(delta)
			return
		State.LADDER:
			_update_ladder(delta)
			return
		State.DOWNED:
			_update_downed(delta)

	desired = _apply_leash(_stairs_pace(desired))
	_knockback = _knockback.move_toward(Vector3.ZERO, 30.0 * delta)
	velocity.x = desired.x + _knockback.x
	velocity.z = desired.z + _knockback.z
	if is_on_floor() and velocity.y <= 0.0:
		velocity.y = 0.0
	else:
		velocity.y -= GameConfig.GRAVITY * delta
	var was_on_floor := is_on_floor()
	var wanted_flat := Vector3(velocity.x, 0.0, velocity.z)
	# Na rampa da escada a velocidade é a do passo, subindo ou descendo.
	floor_constant_speed = _stairs != null
	move_and_slide()
	_stairs = _stairs_below()
	if was_on_floor and wanted_flat.length() > 0.5:
		_step_up(wanted_flat, delta)
	_push_props(wanted_flat)

	if state != State.DOWNED:
		var target_basis := Basis.looking_at(_facing)
		# Na meia-volta o giro já vem do clipe, quadro a quadro: sem suavizar (senão atrasa e o pé desliza).
		basis = target_basis if _turning else basis.slerp(target_basis, minf(GameConfig.PLAYER_TURN_SPEED * delta, 1.0)).orthonormalized()


## Degrau: andando contra uma bordinha baixa (piso, calçada, laje de até STEP_HEIGHT), o herói
## sobe nela em vez de travar. Confere se cabe lá em cima antes.
const STEP_HEIGHT := 0.36
## Caindo há mais que isto (s), agarra a borda que alcançar.
const GRAB_FALL_TIME := 0.25


## Escada em que ele está andando agora (host).
var _stairs: Stairs


func _stairs_below() -> Stairs:
	if is_on_floor():
		var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.4, global_position + Vector3.DOWN * 0.4, GameConfig.LAYER_STAIRS)
		return get_world_3d().direct_space_state.intersect_ray(query).get("collider") as Stairs
	return null


## Passo de escada: devagar o bastante para cada pé achar o degrau dele. As pernas continuam no ritmo
## da velocidade pedida, por isso `_move` não muda.
func _stairs_pace(desired: Vector3) -> Vector3:
	if _stairs == null or state == State.DODGING or desired.length_squared() < 0.01:
		return desired
	var along := desired.normalized().dot(_stairs.uphill())
	return desired * lerpf(1.0, GameConfig.STAIRS_UP_FACTOR if along > 0.0 else GameConfig.STAIRS_DOWN_FACTOR, absf(along)) \
			* lerpf(1.0, sqrt(1.0 + pow(_stairs.rise / _stairs.run, 2.0)), absf(along))


func _step_up(wanted: Vector3, delta: float) -> void:
	step_up(self, wanted, delta)


## Degrau para qualquer corpo que anda (herói e criaturas).
static func step_up(body: CharacterBody3D, wanted: Vector3, _delta: float) -> void:
	# Contato que barra: a quina do degrau bate na parte redonda da cápsula, então a normal sai
	# inclinada (não é chão, mas nem sempre é parede reta). Pega a que mais vai contra o passo.
	var dir := wanted.normalized()
	var best := 0.0
	var push := Vector3.ZERO
	var contact := Vector3.ZERO
	for i in body.get_slide_collision_count():
		var collision := body.get_slide_collision(i)
		var normal := collision.get_normal()
		if normal.y >= 0.7:
			continue
		var flat := Vector3(normal.x, 0.0, normal.z).normalized()
		var against := -flat.dot(dir)
		if against > 0.3 and against > best:
			best = against
			push = -flat
			contact = collision.get_position()
	if push == Vector3.ZERO:
		return
	var start := body.global_transform
	# Anda até o meio da cápsula ficar em cima do degrau (passa um pouco da quina).
	var to_edge := Vector3(contact.x - start.origin.x, 0.0, contact.z - start.origin.z).dot(push)
	var ahead := push * clampf(to_edge + 0.08, 0.08, 0.6)
	# Sobe, anda e procura o chão: só vale se nada bate lá em cima.
	if body.test_move(start, Vector3.UP * STEP_HEIGHT):
		return
	var raised := start.translated(Vector3.UP * STEP_HEIGHT)
	if body.test_move(raised, ahead):
		return
	var space := body.get_world_3d().direct_space_state
	var probe := raised.origin + ahead + Vector3.UP * 0.05
	var query := PhysicsRayQueryParameters3D.create(probe, probe + Vector3.DOWN * (STEP_HEIGHT + 0.1), GameConfig.LAYER_SOLID)
	query.exclude = [body.get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
		return
	var rise: float = (hit.position as Vector3).y - body.global_position.y
	if rise < 0.03 or rise > STEP_HEIGHT:
		return
	body.global_position = Vector3(body.global_position.x + ahead.x, (hit.position as Vector3).y + 0.01, body.global_position.z + ahead.z)


## Empurra peças físicas (cone, barril...) em que o herói esbarra andando. Só o host simula.
func _push_props(wanted: Vector3) -> void:
	if not multiplayer.is_server():
		return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var body := collision.get_collider() as RigidBody3D
		if body == null or body.freeze:
			continue
		var push := -collision.get_normal()
		push.y = 0.0
		if push.length_squared() < 0.01:
			continue
		push = push.normalized()
		# Esbarrão, não chute: a peça sai com no máximo PUSH_SHARE do passo do herói (a parte
		# que ainda falta ela ganha de uma vez, pela massa dela) e o empurrão bate no meio dela,
		# PUSH_HEIGHT acima da base: cone tomba ou escorrega, não voa nem rodopia.
		var walking := maxf(wanted.dot(push), 0.0) * GameConfig.PUSH_SHARE
		var missing := walking - body.linear_velocity.dot(push)
		if missing <= 0.0:
			continue
		body.apply_impulse(push * body.mass * missing, Vector3.UP * GameConfig.PUSH_HEIGHT)


func _input_dir() -> Vector3:
	# Já vem no chão do mundo (InputService.get_world_move conta a câmera da tela de quem joga).
	var move := _input.move
	return Vector3(move.x, 0.0, move.y)


func _update_normal(delta: float, dir: Vector3) -> Vector3:
	var moving := dir.length_squared() > 0.0001
	# Segurando o tiro, o braço fica esticado entre um disparo e outro (atira na cadência da arma).
	# Sem munição não: o gatilho só estala, a arma continua abaixada.
	var holding_fire := _input.is_pressed(InputService.Action.RANGED) and _drawing != InputService.Action.RANGED \
			and drawn_weapon == "ranged" and ranged_damage() > 0.0 and has_ammo() and not building and not base_building
	var aiming := _aim_dir != Vector3.ZERO or holding_fire
	if holding_fire:
		_shoot_pose = SHOOT_POSE_TIME
	if _drawing >= 0 and not _input.is_pressed(_drawing):
		_drawing = -1
	if _turning:
		return _update_turn(delta, dir)
	if _should_turn180(dir, aiming):
		_facing_trail.clear()
		return _start_turn180(dir)
	_remember_facing(delta)
	# Mirando, o herói olha para a mira; senão, para onde anda.
	if _aim_dir != Vector3.ZERO:
		_facing = _aim_dir
	elif moving and not _traversal.letting_go:
		# Sem mirar, o corpo vira com inércia: rápido andando, aberto correndo (faz curva).
		_facing = _turn_toward(_facing, dir.normalized(), _turn_speed() * delta)
	_jump_rest = maxf(_jump_rest - delta, 0.0)
	if _jump_buffer > 0.0 and _coyote > 0.0 and _jump_rest <= 0.0 and _jump_windup < 0.0:
		_jump_rest = JUMP_COOLDOWN
		_jump_buffer = 0.0
		# Pular de frente para uma borda escalável já escala (sem o pulo antes).
		if _try_mantle():
			return Vector3.ZERO
		_start_jump()
	if _jump_windup >= 0.0:
		_jump_windup -= delta
		if _jump_windup <= 0.0:
			_jump_windup = -1.0
			velocity.y = GameConfig.JUMP_VELOCITY
			_coyote = 0.0
			_fx("fx_sound", ["jump"])
	# No quadro do pulo o herói ainda conta como "no chão"; a subida já vale como ar.
	var grounded := is_on_floor() and velocity.y <= 0.0
	# Recém-pousado: espera um pouco para pular de novo (aterrissagem conta).
	if grounded and _was_airborne:
		_jump_rest = maxf(_jump_rest, JUMP_LAND_REST)
	_was_airborne = not grounded
	_animator.set_airborne(not grounded and state != State.CLIMBING)
	# No ar, empurrando contra uma borda alcançável: escala.
	# (Pulou ou está caindo de verdade: o tropeço de um degrau ao lado de uma grade não agarra nela.)
	if not grounded and moving and (velocity.y > 0.0 or _air_time > GRAB_FALL_TIME) and _try_mantle():
		return Vector3.ZERO
	if building or base_building:
		var walk := dir * move_speed() * _gait()
		_move = _move.move_toward(walk, GameConfig.PLAYER_ACCEL * delta)
		_play_locomotion(false)
		return _move
	# Andando para fora de uma borda alta: desce por ela (ficha de descida) em vez de cair.
	if grounded and moving and _jump_windup < 0.0 and not building and not base_building and _traversal.try_descend(dir):
		return Vector3.ZERO
	if grounded and _try_dodge():
		return _update_dodge(0.0)
	# Apertar ataca; segurar continua atacando (depois da pausa curta entre combos).
	var melee := _input.just_pressed(InputService.Action.MELEE) \
			or (_input.is_pressed(InputService.Action.MELEE) and _melee_cooldown == 0.0)
	if grounded and melee and _weapon_ready("melee", InputService.Action.MELEE):
		_start_attack(0, dir)
		return Vector3.ZERO
	if _input.is_pressed(InputService.Action.RANGED) and _arrow_cooldown == 0.0 and ranged_damage() > 0.0 \
			and _weapon_ready("ranged", InputService.Action.RANGED):
		_shoot_arrow()
	if _input.just_pressed(InputService.Action.POTION):
		_drink_potion()
	# RB com LB segurado é o atalho do modo de construção (segurar os dois), não granada.
	if _input.just_pressed(InputService.Action.ARTIFACT) and not building and not base_building \
			and not (_input.is_pressed(InputService.Action.SPRINT) and _input.on_gamepad()):
		_throw_grenade()
	if _input.just_pressed(InputService.Action.PICKUP):
		_pick_up()
	_update_gait()

	var target := dir * move_speed() * _strafe_factor(dir) * _gait()
	if grounded and moving:
		target = target.limit_length(_speed_before_wall(dir.normalized()))
	_wish = target
	if _aim_dir == Vector3.ZERO and moving:
		# Anda para onde o corpo aponta: virando, faz a curva; dando meia-volta, freia, gira e
		# arranca de novo (em vez de inverter a velocidade no mesmo quadro).
		# Na meia-volta não para de vez (nunca abaixo de 45%): faz o "U" sem piscar a pose de parado.
		var align := _facing.dot(dir.normalized())
		# Meia-volta: freia e gira quase no lugar (antes mantinha 45% e "derrapava" fazendo o U).
		target = _facing * target.length() * clampf(remap(align, 0.0, 1.0, 0.0, 1.0), 0.0, 1.0)
		if grounded:
			_move = _follow_body(_move, _turn_speed() * delta)
		var rate := MOVE_ACCEL if target.length() > Combat.flat(_move).length() else MOVE_DECEL
		_move = _move.move_toward(target, rate * delta)
	elif _aim_dir == Vector3.ZERO:
		# Soltou o direcional: freia com um passinho de inércia.
		_move = _move.move_toward(Vector3.ZERO, MOVE_DECEL * delta)
	else:
		_move = _move.move_toward(target, GameConfig.PLAYER_ACCEL * delta)
	# Arma descarregada não sobe para a mira: ele olha para lá com ela abaixada.
	var raised := aiming and (drawn_weapon != "ranged" or has_ammo())
	_arm_aim = (raised or _shoot_pose > 0.0) and drawn_weapon == "ranged"
	# Pose de queda só no ar de verdade (pulo, muro, buraco): um tropeço de degrau não conta.
	if not grounded:
		# Descendo, a pose de queda entra mesmo que o início do pulo não tenha acabado.
		var past_jump := not _animator.is_playing(_jump_action) or _air_time > _jump_air_time
		if past_jump and _air_time > FALL_POSE_DELAY:
			_animator.play("fall", 0.0, false, 0.2)
		elif not _animator.is_playing(_jump_action) and _anim_lock == 0.0:
			_play_locomotion(raised)
	elif _anim_lock == 0.0:
		_play_locomotion(raised)
	return _move


## Parede reta à frente (m): a partir daqui o herói já freia; e a folga em que ele para.
const WALL_AHEAD := 1.2
const WALL_GAP := 0.05
## Só conta como "de frente" se o passo vai contra ela (cosseno); de raspão, desliza por ela.
const WALL_HEAD_ON := 0.82


## Velocidade em que ainda dá para parar antes da parede à frente (INF sem parede): encosta e para,
## em vez de correr no lugar. Degrau, rampa, peça que se empurra e gente não contam.
func _speed_before_wall(dir: Vector3) -> float:
	var hit := KinematicCollision3D.new()
	# Na escada não ergue o corpo: descendo, a cabeça acharia a laje de cima.
	var lift := 0.05 if _stairs else STEP_HEIGHT + 0.02
	if not test_move(global_transform.translated(Vector3.UP * lift), dir * WALL_AHEAD, hit):
		return INF
	var normal := hit.get_normal()
	if hit.get_collider() is RigidBody3D or hit.get_collider() is CharacterBody3D or normal.dot(dir) > -WALL_HEAD_ON:
		return INF
	return sqrt(2.0 * MOVE_DECEL * maxf(hit.get_travel().length() - WALL_GAP, 0.0))


## No chão a velocidade gira junto com o corpo: vira no pé de apoio, sem continuar de lado para
## onde ele ia (a derrapada). De costas para o corpo não gira: freia e arranca.
func _follow_body(move: Vector3, max_angle: float) -> Vector3:
	var speed := move.length()
	if speed < 0.01 or move.dot(_facing) <= 0.0:
		return move
	return _turn_toward(move / speed, _facing, max_angle) * speed


func _should_turn180(dir: Vector3, aiming: bool) -> bool:
	if aiming or building or base_building or not is_on_floor() or dir.length_squared() < 0.25:
		return false
	var speed := Combat.flat(_move).length()
	# Parado ou quase (pausinha antes de voltar): gira no lugar com a virada de pé, em vez de o
	# passo começar antes do corpo virar (o "passo em falso"). Andando devagar sem virada de pé: não.
	if speed < TURN180_MIN_SPEED and not _turn_action_for(speed).begins_with("turn180_stand"):
		return false
	if _most_opposite(dir.normalized()) > TURN180_ALIGN:
		return false
	return _animator.root_yaw_total(_turn_action_for(speed)) != 0.0


## Guarda a direção do corpo deste quadro e esquece as mais velhas que TURN180_MEMORY.
func _remember_facing(delta: float) -> void:
	for sample: Array in _facing_trail:
		sample[0] = float(sample[0]) + delta
	_facing_trail = _facing_trail.filter(func(sample: Array) -> bool: return float(sample[0]) <= TURN180_MEMORY)
	_facing_trail.append([0.0, _facing])


## Cosseno entre `dir` e a direção do corpo mais oposta a ele (agora ou nos últimos instantes).
func _most_opposite(dir: Vector3) -> float:
	var lowest := dir.dot(_facing)
	for sample: Array in _facing_trail:
		lowest = minf(lowest, dir.dot(sample[1]))
	return lowest


func _turn_action_for(speed: float) -> String:
	# Abaixo de TURN180_MIN_SPEED (parado, ou freando na pausinha antes de voltar): a virada de pé.
	if speed < TURN180_MIN_SPEED and _animator.has("turn180_stand"):
		return "turn180_stand"
	return "turn180" if speed > CharacterAnimator.WALK_MAX_SPEED else "turn180_walk"


## Começa a meia-volta, com a virada que gira para o lado do caminho curto ("turn180" ou a
## espelhada "turn180_r"). Se o corpo já virou para esse lado (um toquinho para o lado antes), o
## clipe começa do ponto em que o giro gravado bate com o já virado e toca inteiro, sem encolher
## (o pé de apoio fica plantado). Sem virada para aquele lado, o giro do clipe é escalado
## (espelhado até TURN180_MIRROR_MAX) para terminar na direção pedida.
func _start_turn180(dir: Vector3) -> Vector3:
	var speed := Combat.flat(_move).length()
	_turn_to = dir.normalized()
	var already := (-_turn_to).signed_angle_to(_facing, Vector3.UP)
	var wanted := _facing.signed_angle_to(_turn_to, Vector3.UP)
	# Lado do giro: o do toquinho, se o corpo já virou; senão o do caminho curto.
	var side := signf(already) if absf(already) > TURN180_ALREADY_MIN else signf(wanted)
	_turn_action = _turn_action_toward(speed, side)
	var clip_turn := _animator.root_yaw_total(_turn_action)
	var start := 0.0
	if signf(already) == signf(clip_turn) and absf(already) > TURN180_ALREADY_MIN and absf(already) < absf(clip_turn):
		start = _yaw_time(_turn_action, already)
	if start > 0.0:
		# Começo virtual: de costas para o destino; o clipe já está `already` adiante.
		_turn_from = -_turn_to
		_turn_scale = 1.0
	else:
		_turn_from = _facing
		if signf(wanted) != signf(clip_turn) and absf(wanted) > TURN180_MIRROR_MAX:
			wanted += signf(clip_turn) * TAU
		_turn_scale = wanted / clip_turn
	_turn_speed_in = speed
	_turn_t = start
	_turning = true
	_turn_clip_rate = TURN180_STAND_RATE if _turn_action.begins_with("turn180_stand") else 1.0
	_animator.play_from(_turn_action, start, _turn_clip_rate, TURN180_BLEND)
	return _update_turn(0.0, dir)


## Virada (andando ou correndo) que gira para o lado `side` (sinal do ângulo); a de sempre se
## não houver uma para esse lado.
func _turn_action_toward(speed: float, side: float) -> String:
	var action := _turn_action_for(speed)
	for candidate: String in [action, action + "_r"]:
		var turn := _animator.root_yaw_total(candidate) if _animator.has(candidate) else 0.0
		if turn != 0.0 and signf(turn) == side:
			return candidate
	return action


## Instante do clipe de virada em que o giro gravado chega a `yaw` (rad, do mesmo lado do clipe).
func _yaw_time(action: String, yaw: float) -> float:
	var length := _animator.length(action)
	var steps := 60
	for i in steps + 1:
		var t := length * i / steps
		if absf(_animator.root_yaw(action, t)) >= absf(yaw):
			return t
	return length


## Durante a meia-volta o corpo gira e anda exatamente o que o clipe gravou (root_yaw e
## root_offset): o pé de apoio fica plantado no chão. Clipe sem caminho gravado: freia na direção
## antiga e arranca na nova.
func _update_turn(delta: float, dir: Vector3) -> Vector3:
	var before := _turn_t
	_turn_t += delta * _turn_clip_rate
	var length := _animator.length(_turn_action)
	var u := clampf(_turn_t / maxf(length, 0.01), 0.0, 1.0)
	_facing = _turn_from.rotated(Vector3.UP, _animator.root_yaw(_turn_action, _turn_t) * _turn_scale)
	var side := _turn_from.rotated(Vector3.UP, PI / 2.0)
	var step := _animator.root_offset(_turn_action, _turn_t) - _animator.root_offset(_turn_action, before)
	if delta > 0.0 and _animator.root_offset(_turn_action, length) != Vector2.ZERO:
		# Giro espelhado (escala negativa): o passo de lado do clipe também vai para o outro lado.
		_move = (side * step.x * signf(_turn_scale) + _turn_from * step.y) / delta
	elif delta > 0.0:
		var out_speed := dir.length() * move_speed() * _gait()
		_move = _turn_from * _turn_speed_in * (1.0 - smoothstep(0.0, 0.45, u)) + _turn_to * out_speed * smoothstep(0.55, 1.0, u)
	if u >= 1.0:
		_turning = false
		_facing = _turn_to
	elif _turn_action.begins_with("turn180_stand") and _turn_done() >= TURN180_STAND_RELEASE:
		# Quase virado: devolve o controle; o corpo termina de girar pela inércia normal.
		_turning = false
	return _move


## Quanto do giro da virada já foi feito (0..1).
func _turn_done() -> float:
	var total := _animator.root_yaw_total(_turn_action)
	return _animator.root_yaw(_turn_action, _turn_t) / total if absf(total) > 0.01 else 1.0


## Começa o pulo: parado/andando, agacha e empurra ("jump"); correndo, salta na passada
## ("jump_run"). O impulso só sai quando o pé deixa o chão no clipe (o agachamento acontece no chão).
func _start_jump() -> void:
	var running := Combat.flat(_move).length() >= JUMP_RUN_SPEED and _animator.has("jump_run")
	_jump_action = "jump_run" if running else "jump"
	var takeoff := _animator.takeoff_time(_jump_action)
	_jump_air_time = 2.0 * GameConfig.JUMP_VELOCITY / GameConfig.GRAVITY
	var rate := clampf((_animator.touchdown_time(_jump_action) - takeoff) / _jump_air_time, JUMP_ANIM_RATE_MIN, JUMP_ANIM_RATE_MAX)
	var from := maxf(takeoff - JUMP_WINDUP * rate, 0.0)
	if not _animator.play_from(_jump_action, from, rate, 0.08):
		_jump_action = "jump"
	_jump_windup = (takeoff - from) / rate
	# Enquanto agacha, a locomoção não troca o clipe.
	_anim_lock = maxf(_anim_lock, _jump_windup + 0.05)
	if _jump_windup <= 0.0:
		_jump_windup = 0.0


## Peso do corpo (sem mirar): arranque e freada em m/s², e giro (rad/s) por velocidade.
const MOVE_ACCEL := 16.0
const MOVE_DECEL := 22.0
const TURN_IDLE := 20.0
const TURN_WALK := 18.0
const TURN_JOG := 14.0
const TURN_SPRINT := 9.0


func _turn_speed() -> float:
	var speed := Combat.flat(_move).length()
	if speed < 0.5:
		return TURN_IDLE
	if speed <= GameConfig.PLAYER_WALK_SPEED:
		return TURN_WALK
	if speed <= GameConfig.PLAYER_SPEED:
		return lerpf(TURN_WALK, TURN_JOG, inverse_lerp(GameConfig.PLAYER_WALK_SPEED, GameConfig.PLAYER_SPEED, speed))
	return lerpf(TURN_JOG, TURN_SPRINT, clampf(inverse_lerp(GameConfig.PLAYER_SPEED, GameConfig.PLAYER_SPEED * GameConfig.SPRINT_FACTOR, speed), 0.0, 1.0))


static func _turn_toward(from: Vector3, to: Vector3, max_angle: float) -> Vector3:
	var angle := from.angle_to(to)
	if angle <= max_angle or from.length_squared() < 0.0001:
		return to
	var side := signf(from.cross(to).y)
	if side == 0.0:
		side = 1.0
	return from.rotated(Vector3.UP, side * max_angle).normalized()


## Andando de costas ou de lado (mirando) é mais devagar que de frente.
func _strafe_factor(dir: Vector3) -> float:
	if _aim_dir == Vector3.ZERO or dir.length_squared() < 0.0001:
		return 1.0
	var forward := dir.normalized().dot(_facing)
	return lerpf(GameConfig.BACKPEDAL_SPEED_FACTOR, 1.0, (forward + 1.0) / 2.0)


## Pernas: o clipe da velocidade e da direção, tocando na velocidade da passada (sem deslizar).
func _play_locomotion(aiming: bool) -> void:
	# Motion matching: o banco escolhe o quadro que continua a pose e vai para a velocidade pedida.
	# Atirando correndo fica no clipe próprio (braço esticado).
	if _shoot_pose == 0.0 and _animator.matching():
		var side := Vector3.UP.cross(_facing)
		var now := Vector2(_move.dot(side), _move.dot(_facing))
		var wish := Vector2(_wish.dot(side), _wish.dot(_facing))
		_animator.play_matched(get_physics_process_delta_time(), now, wish, _aim_dir == Vector3.ZERO,
				"_rifle" if holds_long_gun() else "")
		return
	var action := _locomotion_anim(aiming)
	if action.begins_with("move") or action.begins_with("walk") or action == "sprint":
		_animator.play_move(action, Vector2(_move.x, _move.z).length())
	else:
		_animator.play(action, 0.0, false, 0.25)


## Ação das pernas: parado, andando, trotando ou em sprint, nas 8 direções (mirando, o corpo olha
## para a mira e as pernas andam para onde o movimento vai).
func _locomotion_anim(aiming: bool) -> String:
	var action := CharacterAnimator.locomotion_action(_move, _facing, 0.5, is_sprinting())
	# Sem mirar, o corpo sempre vai para onde anda: só os clipes de frente. (Medir a direção
	# contra o corpo no meio de uma virada trocava para "de costas"/"de lado" por alguns quadros:
	# era o "flick" ao trocar de A para D.) De costas e de lado só mirando.
	if _aim_dir == Vector3.ZERO and _shoot_pose == 0.0 and action != "idle":
		var speed := Combat.flat(_move).length()
		if is_sprinting() and speed > GameConfig.PLAYER_SPEED * 1.05:
			action = "sprint"
		elif speed < CharacterAnimator.WALK_MAX_SPEED:
			action = "walk"
		else:
			action = "move"
	if action == "idle":
		return _gun_action("idle_aim") if aiming else _gun_action("idle")
	if action == "move" and _shoot_pose > 0.0:
		return _gun_action("move_shoot")
	# Arma comprida sem mirar: parado, andando e correndo com ela abaixada nas duas mãos
	# ("idle_rifle", "walk_rifle"...); só sobe para a frente ao mirar ou atirar.
	if holds_long_gun() and _animator.has(action + "_rifle"):
		return action + "_rifle"
	# Correndo numa curva: o corpo inclina para dentro (clipes de trote inclinado).
	if action == "move" and absf(_turn_rate) > LEAN_TURN_RATE:
		return "move_lean_l" if _turn_rate > 0.0 else "move_lean_r"
	return action


## Arma comprida na mão (rifle, escopeta, besta): segura com as duas mãos, coronha no ombro.
func holds_long_gun() -> bool:
	if drawn_weapon != "ranged":
		return false
	var weapon: Variant = equipped("ranged")
	return weapon is Dictionary and LONG_GUN_LOOKS.has(String(ItemDB.def(weapon).get("look", "")))


## A versão de arma comprida da ação (`base`_rifle), se o conjunto de animação tiver.
func _gun_action(base: String) -> String:
	var long := base + "_rifle"
	return long if holds_long_gun() and _animator.has(long) else base


## Sofá: quem divide a tela não se afasta mais que COUCH_LEASH dos outros da mesma tela
## (como uma parede invisível). Assim a região em volta do grupo cabe na tela e fica carregada.
## Jogadores online, em outras máquinas, não têm esse limite.
func _apply_leash(desired: Vector3) -> Vector3:
	for other: Player in get_tree().get_nodes_in_group("players"):
		if other == self or other.owner_peer != owner_peer or other.is_downed():
			continue
		var offset := Combat.flat(global_position - other.global_position)
		var distance := offset.length()
		if distance > GameConfig.COUCH_LEASH:
			var away := offset / distance
			var outward := desired.dot(away)
			if outward > 0.0:
				desired -= away * outward
	return desired


func _try_dodge() -> bool:
	if not _input.just_pressed(InputService.Action.DODGE) or _dodge_cooldown > 0.0:
		return false
	state = State.DODGING
	_dodge_dir = _facing
	_state_timer = GameConfig.DODGE_TIME
	_dodge_cooldown = GameConfig.DODGE_COOLDOWN * cooldown_factor()
	_animator.play("roll", GameConfig.DODGE_TIME, true)
	_fx("fx_sound", ["dodge"])
	return true


func _update_dodge(delta: float) -> Vector3:
	_state_timer -= delta
	if _state_timer <= 0.0:
		state = State.NORMAL
		_move = _dodge_dir * move_speed()
	return _dodge_dir * GameConfig.DODGE_SPEED


func _try_mantle() -> bool:
	return _traversal.try_mantle()


func _update_climb(delta: float) -> void:
	_traversal.update_climb(delta)


## Escada de alçapão / esgoto (ver PlayerTraversal.use_ladder).
func use_ladder(start: Vector3, down: bool, arrive: Vector3, out_of_hole: bool, arrive_column := Vector3.INF) -> void:
	_traversal.use_ladder(start, down, arrive, out_of_hole, arrive_column)


func _update_ladder(delta: float) -> void:
	_traversal.update_ladder(delta)


## Corpo a corpo

func _start_attack(step: int, dir: Vector3) -> void:
	draw_weapon("melee")
	state = State.ATTACKING
	_combo_step = step
	_combo_queued = false
	_hit_done = false
	_state_timer = 0.0
	_move = Vector3.ZERO
	var enemies := get_tree().get_nodes_in_group("enemies")
	if _aim_dir != Vector3.ZERO:
		_facing = _aim_dir
	else:
		var aim := Combat.nearest_in_cone(global_position, _facing, enemies, GameConfig.SOFT_AIM_RADIUS, 360.0)
		if aim:
			_facing = Combat.flat(aim.global_position - global_position).normalized()
		elif dir.length_squared() > 0.0001:
			_facing = dir.normalized()
	var hit: Dictionary = COMBO[step]
	# Um clipe por golpe, tocado inteiro: a velocidade só casa o impacto do clipe (o braço no ponto
	# mais rápido) com o acerto (fim do windup). Antes era um clipe de 1,5 s espremido 3,4x e cortado.
	var action: String = ["slash", "slash2", "slash3"][clampi(step, 0, 2)]
	if not _animator.has(action):
		action = "slash"
	var impact := _animator.impact_time(action)
	var clip_length := _animator.length(action)
	var duration: float = clip_length * hit.windup / impact if impact > 0.05 else hit.windup / SLASH_IMPACT
	_animator.play(action, duration, true, 0.07)


func _update_attack(delta: float, dir: Vector3) -> Vector3:
	if _try_dodge():
		return _update_dodge(0.0)
	var hit: Dictionary = COMBO[_combo_step]
	_state_timer += delta
	# Apertar de novo ou continuar segurando encadeia o próximo golpe.
	if _input.just_pressed(InputService.Action.MELEE) or _input.is_pressed(InputService.Action.MELEE):
		_combo_queued = true

	var desired := Vector3.ZERO
	if _state_timer < hit.windup:
		desired = _facing * hit.lunge
	elif not _hit_done:
		_hit_done = true
		_melee_hit(hit)

	if _state_timer >= hit.windup + hit.recovery:
		if _combo_queued and _combo_step < COMBO.size() - 1:
			_start_attack(_combo_step + 1, dir)
		else:
			state = State.NORMAL
			_melee_cooldown = GameConfig.MELEE_REPEAT_COOLDOWN
	return desired


func _melee_hit(hit: Dictionary) -> void:
	var finisher := _combo_step == COMBO.size() - 1
	var targets := Combat.query_arc(self, _facing, GameConfig.MELEE_RADIUS, GameConfig.MELEE_ARC_DEG, GameConfig.LAYER_ENEMIES)
	var dealt := 0.0
	for target in targets:
		var amount: float = hit.damage / 10.0 * melee_damage()
		target.take_hit(amount, _facing * hit.knockback)
		dealt += amount
	if not targets.is_empty():
		train(weapon_skill("melee"), targets.size())
	# Roubo de vida (encantamento Vampírico).
	if dealt > 0.0:
		var stolen := dealt * inventory.total("lifesteal_pct") / 100.0
		health.heal(stolen)
		train("vigor", stolen / 8.0)
	_fx("fx_slash", [finisher])
	if not targets.is_empty():
		_hitstop = GameConfig.HITSTOP_TIME
		_fx("fx_shake", [0.35 if finisher else 0.12])


## Efeitos visuais: rodam aqui e nas outras máquinas da sala.

func _fx(method: String, args: Array) -> void:
	var replicator := NetReplicator.of(self)
	if replicator:
		replicator.broadcast_fx(self, method, args)
	else:
		callv(method, args)


func fx_flash(color: Color, time: float) -> void:
	Combat.flash(_model, color, null, time)


func fx_shake(strength: float) -> void:
	Combat.shake_camera(self, strength)


## Som num ponto do herói, em todas as máquinas (pulo, rolada, poção...).
func fx_sound(event: String) -> void:
	Sound.play(event, global_position + Vector3.UP * 1.0)


func fx_hurt(amount: float, push := Vector3.ZERO) -> void:
	fx_flash(Color(1.0, 0.2, 0.2, 0.6), 0.1)
	_animator.kick(push if push.length() > 0.1 else -_facing, amount >= 15.0)
	HitFx.damage_number(self, global_position + Vector3.UP * 2.1, amount, "hurt")
	HitFx.sparks(self, global_position + Vector3.UP * 1.1, Color(1.0, 0.3, 0.25), 8, 3.5)
	Sound.play("player_hurt", global_position + Vector3.UP * 1.0)


func fx_heal(amount: float) -> void:
	fx_flash(Color(0.3, 1.0, 0.4, 0.5), 0.25)
	HitFx.damage_number(self, global_position + Vector3.UP * 2.1, amount, "heal")
	Sound.play("potion", global_position + Vector3.UP * 1.0)


func fx_slash(finisher: bool) -> void:
	Sound.play("swing_heavy" if finisher else "swing", global_position + Vector3.UP * 1.1)


## À distância, poção, cair

## Põe a arma da casa `slot` ("melee"/"ranged") na mão e guarda a outra (WeaponCarry).
func draw_weapon(slot: String) -> void:
	if slot == drawn_weapon:
		return
	drawn_weapon = slot
	WeaponCarry.set_drawn(_model, slot)


## A arma do ataque já está na mão? Se não, este aperto só puxa ela (guardando a outra), e o ataque
## fica para o próximo: segurar o mesmo aperto não ataca. Mãos vazias não têm o que puxar.
func _weapon_ready(slot: String, action: InputService.Action) -> bool:
	if drawn_weapon != slot:
		draw_weapon(slot)
		if equipped(slot) is Dictionary:
			_drawing = action
	return _drawing != action


## A arma de longe tem o que atirar (a que não usa munição sempre tem).
func has_ammo() -> bool:
	var weapon: Variant = equipped("ranged")
	var type := ItemDB.weapon_ammo(weapon) if weapon is Dictionary else ""
	return type.is_empty() or int(inventory.ammo.get(type, 0)) > 0


func _shoot_arrow() -> void:
	if ranged_damage() <= 0.0:
		return
	draw_weapon("ranged")
	var weapon: Dictionary = equipped("ranged") if equipped("ranged") is Dictionary else {}
	var spec := ItemDB.def(weapon)
	_arrow_cooldown = float(spec.get("fire_interval", GameConfig.ARROW_COOLDOWN)) * cooldown_factor()
	# Munição da arma: acabou = clique seco (e o aviso, sem repetir a cada clique).
	var ammo_type := ItemDB.weapon_ammo(weapon)
	if not ammo_type.is_empty() and not inventory.use_ammo(ammo_type):
		_arrow_cooldown = maxf(_arrow_cooldown, 0.35)
		_fx("fx_sound", ["dry_fire"])
		_empty_warning -= 1.0
		if _empty_warning <= 0.0:
			_empty_warning = 3.0
			_fx("fx_toast", [Txt.t("Sem %s") % ItemDB.ammo_name(ammo_type).to_lower(), Color(1.0, 0.55, 0.4), ""])
		return
	if not ammo_type.is_empty():
		_ammo_used()
	# Mirando de verdade (analógico/mouse) a correção é pequena; atirando "para a frente", maior.
	var aimed := _aim_dir != Vector3.ZERO
	var cone := GameConfig.ARROW_AIM_ASSIST_DEG if aimed else GameConfig.ARROW_AIM_CONE_DEG
	var enemies := get_tree().get_nodes_in_group("enemies")
	var aim := Combat.nearest_in_cone(global_position, _facing, enemies, GameConfig.ARROW_RANGE, cone)
	if aim and not aimed:
		_facing = Combat.flat(aim.global_position - global_position).normalized()
	# Sai do bico da arma (mão direita, braço esticado na altura do peito).
	var from := global_position + Vector3.UP * 1.3 + _facing * 0.7 + _facing.cross(Vector3.UP) * 0.12
	var dir := _facing
	# Isométrica: não dá para mirar para cima/baixo, então o tiro sai reto e acerta qualquer
	# criatura na mesma reta (rasteira, alta ou voando). Atrás do herói: vai para onde mira.
	var flat_aim := _input.aim_pitch == PlayerInput.AIM_FLAT
	if not flat_aim:
		dir = (_facing * cos(_input.aim_pitch) + Vector3.UP * sin(_input.aim_pitch)).normalized()
	if aim and not (aimed and not flat_aim):
		dir = Combat.flat(aim.global_position - from).normalized() if flat_aim \
				else (aim.global_position + Vector3.UP * 1.0 - from).normalized()
	var pellets := maxi(int(spec.get("pellets", 1)), 1)
	var spread := deg_to_rad(float(spec.get("spread_deg", 0.0)))
	var speed := float(spec.get("projectile_speed", 0.0))
	if speed <= 0.0:
		speed = GameConfig.ARROW_SPEED
	var style := String(spec.get("projectile", "prego"))
	var look: Array = PROJECTILE_LOOKS.get(style, PROJECTILE_LOOKS.prego)
	var extra := {"sound": String(spec.get("shot_sound", "shot"))}
	var reach := float(spec.get("range_m", 0.0))
	if reach <= 0.0:
		reach = float(PROJECTILE_RANGE.get(style, 20.0))
	extra["life"] = reach / speed
	if float(spec.get("projectile_life", 0.0)) > 0.0:
		extra["life"] = minf(extra["life"], float(spec.get("projectile_life")))
	# Escopeta: o dano se divide entre os chumbos (de perto, todos acertam).
	var damage := ranged_damage() / pellets * (1.25 if pellets > 1 else 1.0)
	for i in pellets:
		var shot_dir := dir
		if pellets > 1:
			var t := (float(i) / (pellets - 1) - 0.5) if pellets > 1 else 0.0
			shot_dir = dir.rotated(Vector3.UP, t * spread + randf_range(-0.15, 0.15) * spread / pellets)
			shot_dir = shot_dir.rotated(shot_dir.cross(Vector3.UP).normalized(), randf_range(-0.3, 0.3) * spread * 0.3)
			# Só o primeiro chumbo faz o som e o clarão (um tiro só).
			if i > 0:
				extra["sound"] = ""
				extra["quiet"] = true
		Projectile.fire(self, from, shot_dir, speed, damage, GameConfig.LAYER_ENEMIES, look[0], look[1], flat_aim, look[2], extra.duplicate())
	# Parado, o corpo todo atira; andando, as pernas continuam correndo (Run_Shoot e direções).
	_shoot_pose = SHOOT_POSE_TIME
	if Combat.flat(_move).length() < 0.5 and is_on_floor():
		_animator.play(_gun_action("shoot"), 0.3, true, 0.05)
		_anim_lock = 0.3


## Gastou munição: o dono recebe só o contador na hora (para o HUD); a mochila inteira (que salva)
## vai junto com a próxima sincronização.
func _ammo_used() -> void:
	_progress_dirty = true
	var replicator := NetReplicator.of(self)
	if replicator:
		replicator.send_to_peer(owner_peer, self, "net_ammo", [inventory.ammo.duplicate()])


## Dono: contador de munição novo (tiro, granada).
func net_ammo(ammo: Dictionary) -> void:
	if not multiplayer.is_server():
		inventory.ammo = ammo
	inventory_updated.emit()


## Arremessa uma granada em arco para onde o herói olha (mirando para cima, vai mais longe).
func _throw_grenade() -> void:
	if grenade_cooldown > 0.0:
		return
	if not inventory.use_ammo("granada"):
		_fx("fx_toast", ["Sem granadas", Color(1.0, 0.55, 0.4), "ui_error"])
		grenade_cooldown = 0.5
		return
	_ammo_used()
	grenade_cooldown = GRENADE_COOLDOWN
	var forward := _aim_dir if _aim_dir != Vector3.ZERO else _facing
	_facing = forward
	var lift := 5.5
	if _input.aim_pitch != PlayerInput.AIM_FLAT:
		lift = clampf(5.5 + _input.aim_pitch * 8.0, 2.5, 9.5)
	var from := global_position + Vector3.UP * 1.6 + forward * 0.35 + forward.cross(Vector3.UP) * 0.15
	Grenade.throw(self, from, forward * GRENADE_THROW_SPEED + Vector3.UP * lift + Combat.flat(velocity) * 0.5, GRENADE_DAMAGE * damage_factor())
	_fx("fx_sound", ["swing"])
	if is_on_floor():
		# Arremesso por cima do ombro (captura de movimento).
		_animator.play("throw", 0.55, true, 0.05)
		_anim_lock = 0.45


func _drink_potion() -> void:
	if potion_cooldown > 0.0 or health.hp >= health.max_hp:
		return
	var before := health.hp
	health.heal(health.max_hp * potion_heal_fraction())
	potion_cooldown = potion_cooldown_total()
	_fx("fx_heal", [health.hp - before])
	train("vigor", (health.hp - before) / 8.0)
	# Bebendo parado: o gesto inteiro; andando, só o efeito (não trava as pernas).
	if is_on_floor() and Combat.flat(_move).length() < 1.0:
		_animator.play("drink", 0.9, true, 0.1)
		_anim_lock = 0.75


func _on_died() -> void:
	_fx("fx_sound", ["player_down"])
	state = State.DOWNED
	revive_progress = 0.0
	_move = Vector3.ZERO
	_animator.play_death()
	downed.emit()


## Caído: um companheiro de pé por perto vai enchendo a barra de reviver.
func _update_downed(delta: float) -> void:
	for other: Player in get_tree().get_nodes_in_group("players"):
		if other != self and not other.is_downed() \
				and other.global_position.distance_to(global_position) <= GameConfig.REVIVE_RADIUS:
			revive_progress += delta / GameConfig.REVIVE_TIME
			break
	if revive_progress >= 1.0:
		revive(GameConfig.REVIVE_HP)


## Rede

func get_net_state() -> Array:
	return [global_position, rotation.y, _animator.net_state(),
			health.hp, state, revive_progress, potion_cooldown, health.max_hp, progress.level, progress.xp,
			1 if drawn_weapon == "ranged" else 0, grenade_cooldown, 1 if _arm_aim else 0]


func apply_net_state(s: Array) -> void:
	_net_pos = s[0]
	_net_yaw = s[1]
	if not _net_synced:
		_net_synced = true
		global_position = _net_pos
		rotation.y = _net_yaw
	_animator.apply_net_state(s[2])
	health.hp = s[3]
	state = s[4]
	revive_progress = s[5]
	potion_cooldown = s[6]
	health.max_hp = s[7]
	if progress.level != s[8] or progress.xp != s[9]:
		progress.level = s[8]
		progress.xp = s[9]
		progress.changed.emit()
	if s.size() > 10:
		draw_weapon("ranged" if int(s[10]) == 1 else "melee")
	if s.size() > 12:
		grenade_cooldown = s[11]
		_arm_aim = int(s[12]) == 1


## Inventário e atributos

func melee_damage() -> float:
	var weapon: Variant = inventory.equipment.get("melee")
	var base := ItemDB.stat(weapon, "damage") if weapon else UNARMED_DAMAGE
	return base * damage_factor() * (1.0 + progress.skill_bonus(weapon_skill("melee")) / 100.0)


func ranged_damage() -> float:
	var weapon: Variant = inventory.equipment.get("ranged")
	if weapon == null:
		return 0.0
	return ItemDB.stat(weapon, "damage") * damage_factor() * (1.0 + progress.skill_bonus(weapon_skill("ranged")) / 100.0)


## Item na casa `slot_name`: do inventário (host e dono) ou, para herói de outro PC, do visual
## (o que dá para ver nele), já que o inventário dos outros não vem para cá.
func equipped(slot_name: String) -> Variant:
	if multiplayer.is_server() or is_local():
		return inventory.equipment.get(slot_name)
	for entry: Dictionary in _visual:
		if ItemDB.slot_of(entry) == slot_name:
			return entry
	return null


## Habilidade da arma na casa (sem arma corpo a corpo: Desarmado).
func weapon_skill(slot_name: String) -> String:
	var weapon: Variant = inventory.equipment.get(slot_name)
	if weapon == null:
		return "desarmado" if slot_name == "melee" else "disparo"
	var def := ItemDB.def(weapon)
	return def.get("skill", Progression.WEAPON_SKILL.get(def.get("look", ""), "laminas" if slot_name == "melee" else "disparo"))


## Multiplicador de dano: mods dos itens, níveis e o chip Braço hidráulico.
func damage_factor() -> float:
	return 1.0 + (inventory.total("damage_pct") + progress.bonus("damage_pct")) / 100.0


## Multiplicador das recargas (rolar, tiro, poção) pelo chip Reflexo turbinado.
## Fração da vida máxima que a poção cura (chip Seringa turbinada, itens e mod Injetor).
func potion_heal_fraction() -> float:
	return GameConfig.POTION_HEAL * (1.0 + (inventory.total("potion_heal_pct") + progress.bonus("potion_heal_pct")) / 100.0)


## Recarga da poção (Reflexo turbinado, chip Bomba de adrenalina e itens; no máximo -60%).
func potion_cooldown_total() -> float:
	var cut := minf(inventory.total("potion_cd_pct") + progress.bonus("potion_cd_pct"), 60.0)
	return GameConfig.POTION_COOLDOWN * cooldown_factor() * (1.0 - cut / 100.0)


func cooldown_factor() -> float:
	return 1.0 - minf(progress.bonus("cooldown_pct"), 50.0) / 100.0


func armor() -> float:
	return inventory.total("armor") + progress.skill_bonus("resiliencia")


## Correndo: segurando Shift/LB, andando, sem mirar (atacar ou atirar corta a corrida).
## Três passos, estilo GTA: andar, trote (padrão) e corrida.
## Teclado: Ctrl alterna andar/trote; Shift segurado corre.
## Controle: analógico pouco inclinado anda, inteiro trota; L3 corre até soltar o analógico.
var walk_mode := false
var _sprint_latch := false


func is_sprinting() -> bool:
	if state != State.NORMAL or _input == null or _input.move.length_squared() < 0.04 \
			or _aim_dir != Vector3.ZERO or _input.is_pressed(InputService.Action.RANGED):
		return false
	return _sprint_latch if _input.on_gamepad() else _input.is_pressed(InputService.Action.RUN)


func _update_gait() -> void:
	if _input.just_pressed(InputService.Action.WALK):
		walk_mode = not walk_mode
	if _input.on_gamepad():
		if _input.just_pressed(InputService.Action.RUN):
			_sprint_latch = true
		elif _input.move.length() < 0.5:
			_sprint_latch = false


## Fator sobre a velocidade de trote.
func _gait() -> float:
	if is_sprinting():
		return GameConfig.SPRINT_FACTOR
	if walk_mode:
		return GameConfig.PLAYER_WALK_SPEED / GameConfig.PLAYER_SPEED
	return 1.0


func move_speed() -> float:
	return GameConfig.PLAYER_SPEED * (1.0 + (inventory.total("move_speed_pct") + progress.bonus("speed_pct")) / 100.0)


## Pedido vindo da tela de inventário do dono. Comandos: "move" [de, para],
## "equip" [casa], "drop" [casa], "use" [casa] (ler/usar item). Quem executa é sempre o host.
func request_inventory(command: String, args: Array) -> void:
	if multiplayer.is_server():
		apply_inventory_command(command, args)
	else:
		NetService.send_inventory_command(self, command, args)


func apply_inventory_command(command: String, args: Array) -> void:
	if command in Services.COMMANDS:
		var result := Services.run(self, command, args)
		var sound := "ui_error"
		if result[0]:
			sound = "refine_ok" if command in ["refine", "enchant"] else "ui_confirm"
		elif command == "refine" and String(result[1]).begins_with("O upgrade falhou"):
			sound = "refine_fail"
		_fx("fx_toast", [result[1], result[2], sound])
		return
	match command:
		"move":
			# O depósito do banco só se mexe perto do banco.
			if (args[0][0] == "depot" or args[1][0] == "depot") \
					and WorldNpc.nearest(get_tree(), global_position, Services.BANK, WorldNpc.TALK_RANGE + 0.6) == null:
				return
			inventory.move(args[0], args[1])
		"equip":
			inventory.equip(args[0])
		"use":
			# Ler (diário, carta) ou usar um item pelo inventário: conta para missões.
			if args.is_empty() or not args[0] is Array or (args[0] as Array).is_empty() or args[0][0] == "depot":
				return
			var used: Variant = inventory.get_item(args[0])
			if not ItemDB.is_usable(used):
				return
			var used_id := String(used.id)
			if bool(ItemDB.def(used).get("consume", false)):
				inventory.remove(args[0])
			Quests.item_used(used_id, ItemDB.document_of(used), self)
		"drop":
			var item: Variant = inventory.remove(args[0])
			if item != null:
				Loot.drop(self, item, Combat.flat(global_position) + _facing * 1.2)
		"base_mode":
			base_building = bool(args[0])
		"base_terminal", "base_build", "base_remove":
			var bases := BaseManager.of(get_tree())
			if bases == null:
				return
			var problem := ""
			match command:
				"base_terminal":
					problem = bases.place_terminal(self, args[0])
				"base_build":
					problem = bases.build_piece(self, String(args[0]), String(args[1]), args[2], float(args[3]))
				"base_remove":
					problem = bases.remove_piece(self, args[0])
			if problem.is_empty():
				_fx("fx_sound", ["build_place" if command != "base_remove" else "build_remove"])
				_send_inventory()
			else:
				_fx("fx_toast", [problem, Color(1.0, 0.55, 0.4), "ui_error"])
		"chip":
			var id := String(args[0])
			if progress.install(id):
				_apply_stats()
				_fx("fx_toast", ["%s %d" % [Txt.t(Progression.CHIPS[id].name), progress.chip_level(id)], Color(0.3, 0.95, 1.0), "chip_install"])
				_send_inventory()
			else:
				_fx("fx_toast", ["Sem pontos de chip", Color(1.0, 0.5, 0.4), "ui_error"])


## Pega do chão o item mais perto (qualquer um do time pode pegar; quem pegar primeiro leva).
func _pick_up() -> void:
	# Alçapão/esgoto aberto ou escada de saída: passa para o outro lado.
	var passage := Door.nearest_passage(get_tree(), global_position)
	if passage:
		passage.pass_through(self)
		return
	var loot := Loot.nearest(get_tree(), global_position)
	if loot:
		if give_item(loot.item):
			loot.queue_free()
			_pickup_gesture("pickup", 0.6)
		return
	# Sem loot perto: abre o baú/contêiner que estiver ao alcance.
	var container := LootContainer.nearest(get_tree(), global_position)
	if container and container.open_by(self):
		_pickup_gesture("pickup" if container is QuestItem else "open", 0.8)


## Abaixa para pegar / abre o baú (captura de movimento), virado para o que pegou; andando, não
## trava as pernas.
func _pickup_gesture(action: String, duration: float) -> void:
	if is_on_floor() and Combat.flat(_move).length() < 1.5 and state == State.NORMAL:
		_animator.play(action, duration, true, 0.08)
		_anim_lock = duration * 0.85


## Host: guarda o item na mochila. Retorna false se não couber.
func give_item(item: Dictionary) -> bool:
	if item.get("id") == "gold":
		inventory.add_gold(int(item.get("amount", 0)))
		_fx("fx_toast", ["+" + ItemDB.money(int(item.get("amount", 0))), ItemDB.GOLD.color, "coin"])
		return true
	# Munição vira contador (não ocupa a mochila); cheio, fica no chão.
	if ItemDB.is_ammo(item):
		var type := ItemDB.ammo_type(item)
		var added := inventory.add_ammo(type, ItemDB.ammo_amount(item))
		if added <= 0:
			_fx("fx_toast", [Txt.t("%s no máximo") % ItemDB.ammo_name(type), Color(1.0, 0.5, 0.4), "ui_error"])
			return false
		_fx("fx_toast", ["+%d %s" % [added, ItemDB.ammo_name(type)], ItemDB.AMMO_TYPES[type].color, "ammo_pickup"])
		return true
	var path := inventory.add_item(item)
	if path.is_empty():
		_fx("fx_toast", ["Mochila cheia" if inventory.has_bag() else "Sem mochila", Color(1.0, 0.5, 0.4), "ui_error"])
		return false
	if path[0] == "eq":
		_fx("fx_toast", [Txt.t("%s (equipado)") % ItemDB.display_name(item), ItemDB.rarity_color(item), "equip"])
	else:
		_fx("fx_toast", [ItemDB.display_name(item), ItemDB.rarity_color(item), "pickup"])
	return true


func _on_inventory_changed() -> void:
	_apply_stats()
	Quests.check_items(self)
	var visual := inventory.visual()
	if visual != _visual:
		_visual = visual
		var data: Dictionary = get_meta("net_data", {})
		data["visual"] = visual
		_fx("fx_dress", [visual])
	_send_inventory()


func _send_inventory() -> void:
	_progress_dirty = false
	_progress_sync = PROGRESS_SYNC_TIME
	var replicator := NetReplicator.of(self)
	if replicator:
		replicator.send_to_peer(owner_peer, self, "net_inventory", [inventory.to_dict(), progress.to_dict()])
	else:
		net_inventory(inventory.to_dict(), progress.to_dict())


func _apply_stats() -> void:
	var old_max := health.max_hp
	health.max_hp = (GameConfig.PLAYER_MAX_HP + inventory.total("hp") + progress.bonus("hp_flat")) \
			* (1.0 + (progress.bonus("hp_pct") + progress.skill_bonus("vigor")) / 100.0)
	if not health.is_dead():
		health.hp = clampf(health.hp + maxf(health.max_hp - old_max, 0.0), 0.0, health.max_hp)


## No dono: chegou a versão nova do inventário (no host o objeto já é o mesmo).
func net_inventory(data: Dictionary, progress_data := {}) -> void:
	if not multiplayer.is_server():
		inventory = Inventory.from_dict(data)
		# O inventário chegou depois do herói e o que ele veste não bate: veste agora.
		var visual := inventory.visual()
		if visual != _visual:
			_visual = visual
			_redress()
		if not progress_data.is_empty():
			progress = Progression.from_dict(progress_data)
	if is_local() and not character_id.is_empty():
		SaveService.save_character_progress(character_id, data, progress_data)
	inventory_updated.emit()


## Host: uso de uma habilidade (acerto com a arma, golpe recebido...). Subiu: aviso e atributos
## novos. O treino miúdo vai ao dono a cada poucos segundos (save), não a cada golpe.
func train(skill: String, amount: float) -> void:
	if not multiplayer.is_server():
		return
	var gained := progress.train(skill, amount)
	if gained <= 0:
		_progress_dirty = true
		return
	var level := progress.skill_level(skill)
	var name: String = Txt.t(Progression.SKILLS[skill].name)
	_apply_stats()
	_fx("fx_toast", ["%s %d" % [name, level], Color(0.55, 1.0, 0.7), "refine_ok"])
	Chat.system(Txt.t("%s avançou em %s (%d)") % [display_name, name, level])
	_send_inventory()


## Projétil deste herói acertou alguém (o tiro treina a habilidade da arma à distância).
func on_ranged_hit() -> void:
	train(weapon_skill("ranged"), 1.0)


## Host: experiência de uma criatura derrotada. Subiu de nível: vida cheia e festa.
func add_xp(amount: int) -> void:
	var gained := progress.add_xp(amount)
	if gained > 0:
		_apply_stats()
		health.heal(health.max_hp)
		_fx("fx_level_up", [progress.level])
		Chat.system(Txt.t("%s subiu para o nível %d") % [display_name, progress.level])
		for recipe: String in BaseCatalog.new_at(progress.level):
			_fx("fx_toast", [Txt.t("Nova receita: %s (/construir)") % BaseCatalog.recipe_name(recipe), Color(0.45, 1.0, 0.85), "quest_ready"])
	_send_inventory()


## Coluna de luz, brilho e o número do nível novo (em todas as máquinas).
func fx_level_up(new_level: int) -> void:
	Sound.play("level_up", global_position + Vector3.UP * 1.0)
	HitFx.level_up(self, global_position, new_level, GameConfig.PLAYER_COLORS[index])


func fx_dress(visual: Array) -> void:
	_visual = visual
	ItemVisuals.dress(_model, visual)


## Texto que sobe da cabeça (item pego, mochila cheia).
func fx_toast(text: String, color: Color, sound := "") -> void:
	if sound:
		Sound.play(sound, global_position + Vector3.UP * 1.0)
	var label := WorldText.make(text, 22, color, true)
	add_child(label)
	label.position = Vector3.UP * 2.9
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", 3.6, 1.2)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 1.2).set_delay(0.5)
	tween.tween_callback(label.queue_free)
