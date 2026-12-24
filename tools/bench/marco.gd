extends Node
## Marca a passagem do quadro para o banco de travada: um no começo e um no fim dos scripts de física.

var mark: Callable
var title := ""


func _physics_process(_delta: float) -> void:
	mark.call(title)
