class_name CreatureSpawner
extends Marker3D
## Ponto de criaturas no mapa (acampamento, toca). Fica dentro de um bloco: quando o bloco
## carrega, as criaturas nascem em volta; quando descarrega, somem. Quem morre volta depois
## de `respawn_time`. Roda só no host; as criaturas vão pela rede pelo NetReplicator.

## Tipos (Enemy.Kind) sorteados para cada criatura.
@export var kinds: PackedInt32Array = PackedInt32Array([0])
@export var count := 3
@export var respawn_time := 30.0
## Raio em volta do ponto onde as criaturas nascem.
@export var spread := 3.0
## A criatura persegue quem chega até aqui...
@export var aggro_radius := 10.0
## ...e desiste se o alvo a levar para mais longe que isso do ponto.
@export var leash_radius := 20.0
## Poder do loot (perigo da região).
@export var power := 1

## De quanto em quanto tempo (s) confere quem dorme e quem acorda.
const NAP_CHECK_TIME := 0.5
## Procura de lugar livre para nascer: tentativas, corpo de teste e altura de onde olha para baixo
## (acima de um caminhão, abaixo do teto das masmorras).
const SPOT_TRIES := 16
const BODY_RADIUS := 0.5
const BODY_HEIGHT := 1.8
const LOOK_FROM := 3.2

var _alive: Array[Enemy] = []
var _respawns: Array[float] = []
## De quantos em quantos quadros nasce uma, no mundo todo (várias de uma vez engasgam o jogo).
const BIRTH_GAP := 3
## Quantas ainda faltam nascer.
var _owed := -1
var _born := false
static var _last_birth := -BIRTH_GAP
var _nap_check := randf() * NAP_CHECK_TIME


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	_alive = _alive.filter(func(e: Enemy) -> bool: return is_instance_valid(e) and e.is_targetable())
	if _owed < 0:
		_owed = count
	if _owed > 0:
		if not _born and not _player_near(GameConfig.CREATURE_SPAWN_AT):
			return
		_born = true
		if DisplayServer.get_name() != "headless" and Engine.get_process_frames() < _last_birth + BIRTH_GAP:
			return
		_last_birth = Engine.get_process_frames()
		_owed -= 1
		_spawn()
		return
	_nap_check -= delta
	if _nap_check <= 0.0:
		_nap_check = NAP_CHECK_TIME
		_update_naps()
	for i in range(_respawns.size() - 1, -1, -1):
		_respawns[i] -= delta
		if _respawns[i] <= 0.0:
			_respawns.remove_at(i)
			_spawn()


func _player_near(reach: float) -> bool:
	return get_tree().get_nodes_in_group("players").any(func(player: Node3D) -> bool:
		return player.global_position.distance_to(global_position) < reach)


## Longe de todo jogador, a criatura quieta dorme: com dezenas no mapa, é o maior custo do quadro.
func _update_naps() -> void:
	var players := get_tree().get_nodes_in_group("players")
	for enemy in _alive:
		var nearest := INF
		for player: Node3D in players:
			nearest = minf(nearest, player.global_position.distance_to(enemy.global_position))
		if enemy.asleep:
			if nearest < GameConfig.CREATURE_WAKE_AT:
				enemy.set_asleep(false)
		elif nearest > GameConfig.CREATURE_SLEEP_AT and enemy.is_quiet():
			enemy.set_asleep(true)


func _exit_tree() -> void:
	if not multiplayer.is_server():
		return
	for enemy in _alive:
		if is_instance_valid(enemy):
			enemy.queue_free()
	_alive.clear()


func _spawn() -> void:
	var replicator := NetReplicator.of(self)
	if replicator == null:
		return
	var enemy: Enemy = replicator.spawn("enemy", {
		"kind": Enemy.roll_kind(kinds[randi() % kinds.size()]), "pos": _free_spot(), "home": global_position,
		"aggro": aggro_radius, "leash": leash_radius, "power": power,
	})
	enemy.died.connect(func(_e: Enemy) -> void: _respawns.append(respawn_time))
	_alive.append(enemy)
	if not _player_near(GameConfig.CREATURE_WAKE_AT):
		enemy.set_asleep(true)


## Lugar em volta do ponto que não fica dentro de carro, parede ou entulho. Se nada servir, abre
## o raio até o dobro; em último caso, o próprio ponto.
func _free_spot() -> Vector3:
	var space := get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = BODY_RADIUS
	body.height = BODY_HEIGHT
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = body
	room.collision_mask = GameConfig.LAYER_SOLID
	for i in SPOT_TRIES:
		var reach := spread * (1.0 + float(i) / SPOT_TRIES)
		var spot := global_position + Vector3(randf_range(-reach, reach), 0.0, randf_range(-reach, reach))
		# De cima para baixo tem que achar o chão, não o teto de um caminhão (que é oco por dentro).
		var down := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * LOOK_FROM, spot + Vector3.DOWN * LOOK_FROM, GameConfig.LAYER_SOLID)
		var ground := space.intersect_ray(down)
		if ground.is_empty() or (ground.position as Vector3).y > global_position.y + 0.6:
			continue
		room.transform.origin = ground.position + Vector3.UP * (BODY_HEIGHT * 0.5 + 0.25)
		if space.intersect_shape(room, 1).is_empty():
			return Vector3(spot.x, maxf(spot.y, (ground.position as Vector3).y), spot.z)
	return global_position
