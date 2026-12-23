extends Node
## O jogo fica mais pesado com o tempo? Uma linha a cada 5 s, em tempo real (SEM --fixed-fps).
## Opções: x= z= briga=<n> matar=1 (mata a criatura mais perto a cada segundo) tempo=<s>
## cai=1: aos 10 s o aparelho do jogador desconecta (como o controle caindo); aos 20 s ele volta.

var options := {}
var _hero: Player
var _clock := 0.0
var _line := 0.0
var _kill := 0.0
var _frames := 0
var _worst := 0.0
var _steps := 0


func _ready() -> void:
	_hero = get_tree().get_first_node_in_group("players")
	_hero.teleport_to(Vector3(float(options.get("x", 18.77)), 0.2, float(options.get("z", 41.99))))
	if options.has("briga"):
		# As primeiras <briga> criaturas aparecem em volta e vêm para cima.
		var around := 0
		seed(7)
		for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
			if around < int(options.briga):
				around += 1
				enemy.global_position = _hero.global_position + Vector3(8, 0, 0).rotated(Vector3.UP, around * 0.7)
				enemy.aggro_radius = 60.0
				enemy.leash_radius = 200.0


func _process(delta: float) -> void:
	_clock += delta
	_line += delta
	_kill += delta
	_frames += 1
	_worst = maxf(_worst, delta)
	if options.has("cai"):
		_drop_pad()
	if is_instance_valid(_hero):
		_hero.health.hp = _hero.health.max_hp
	if options.has("matar") and _kill > 1.0:
		_kill = 0.0
		var best: Enemy = null
		for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
			if best == null or enemy.global_position.distance_squared_to(_hero.global_position) < best.global_position.distance_squared_to(_hero.global_position):
				best = enemy
		if best:
			best.take_hit(9999.0, Vector3(3, 0, 0))
	if _line >= 5.0:
		var state := {}
		for enemy: Enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy._target:
				state["alvo"] = state.get("alvo", 0) + 1
			if enemy._animator.current == "matched":
				state["matching"] = state.get("matching", 0) + 1
		print("DESGASTE %3d s | %5.1f ms (pior %4.0f), %2.0f passos/s | proc %5.1f fis %5.1f nav %4.1f | nós %d objetos %d recursos %d órfãos %d pares %d | inimigos %d %s | herói %s %s" % [
				_clock, _line * 1000.0 / _frames, _worst * 1000.0, (Engine.get_physics_frames() - _steps) / _line,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),
				get_tree().get_nodes_in_group("enemies").size(), state, Player.State.keys()[_hero.state] if is_instance_valid(_hero) else "FORA", _hero.global_position.snapped(Vector3.ONE) if is_instance_valid(_hero) else Vector3.ZERO])
		_steps = Engine.get_physics_frames()
		_line = 0.0
		_frames = 0
		_worst = 0.0
	if _clock > float(options.get("tempo", 40)):
		get_tree().quit()


var _dropped := 0


func _drop_pad() -> void:
	if _dropped == 0 and _clock > 10.0:
		_dropped = 1
		InputService._on_joy_connection_changed(InputService.device_of(0), false)
	elif _dropped == 1 and _clock > 20.0:
		_dropped = 2
		InputService._try_join(InputService.KEYBOARD)
	elif _dropped == 2 and get_tree().get_first_node_in_group("players"):
		_hero = get_tree().get_first_node_in_group("players")
