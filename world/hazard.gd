extends Area3D
## Lugar que machuca quem encosta (fogo, mar contaminado): dano leve de tempos em tempos, sem
## animação própria. Só quem manda no mundo dá o dano. As formas são filhas (CollisionShape3D).

## Vida tirada a cada `interval` segundos.
@export var damage := 3.0
@export var interval := 0.8
## Machuca também as criaturas (elas não desviam: deixe só onde faz sentido).
@export var hurts_enemies := false

var _wait := {}   # corpo -> segundos até o próximo dano


func _init() -> void:
	collision_layer = 0
	monitorable = false


func _ready() -> void:
	collision_mask = GameConfig.LAYER_PLAYERS | (GameConfig.LAYER_ENEMIES if hurts_enemies else 0)
	set_physics_process(false)
	body_entered.connect(func(body: Node3D) -> void:
		# Encostou: queima logo, mas sair e voltar não acumula.
		_wait[body] = minf(float(_wait.get(body, 0.15)), interval)
		set_physics_process(true))


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		return
	for body: Variant in _wait.keys():
		if not is_instance_valid(body):
			_wait.erase(body)
			continue
		_wait[body] -= delta
		if _wait[body] > 0.0:
			continue
		if not overlaps_body(body):
			_wait.erase(body)
			continue
		_wait[body] = interval
		if body.has_method("take_hit"):
			body.take_hit(damage, Vector3.ZERO)
	if _wait.is_empty():
		set_physics_process(false)
