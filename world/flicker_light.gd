extends OmniLight3D
## Luz com defeito (pisca às vezes) ou de alarme (pulsa devagar). Só visual.

@export_enum("defeito", "alarme") var mode := "defeito"

var _full := 1.0
var _next := 0.0
var _clock := randf() * 10.0


func _ready() -> void:
	_full = light_energy


func _process(delta: float) -> void:
	_clock += delta
	if mode == "alarme":
		light_energy = _full * (0.15 + 0.85 * maxf(sin(_clock * 2.6), 0.0))
		return
	if _clock >= _next:
		var off := randf() < 0.35
		light_energy = _full * (randf_range(0.05, 0.4) if off else 1.0)
		_next = _clock + (randf_range(0.03, 0.12) if off else randf_range(0.1, 3.5))
