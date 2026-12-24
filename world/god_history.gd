extends RefCounted
## Desfazer e refazer do modo construtor (/editar): colocar, mudar de lugar, girar, apagar e mudar o
## conteúdo, das peças do construtor e das que já vieram no mapa. Cada passo guarda o antes e o depois.
## Ferramenta do dono do jogo, como o god_mode.gd: fica fora do jogo exportado, sem class_name.

const MapWriter := preload("res://world/map_writer.gd")
const MAX_STEPS := 200

## O god_mode (sabe o arquivo de cada bloco e mexe nas peças do mundo).
var god: Node

## Passos, do mais antigo ao mais novo:
##   {"type": "piece", "id", "name", "before": registro ou {}, "after": registro ou {}}
##   {"type": "map_move", "key", "path", "name", "before": Transform3D, "after": Transform3D}
##   {"type": "map_remove", "key", "path", "name", "file": guardado, "live": guardado}
var _done: Array[Dictionary] = []
var _undone: Array[Dictionary] = []


func _init(p_god: Node) -> void:
	god = p_god


func push(step: Dictionary) -> void:
	_done.append(step)
	_drop(_undone)
	if _done.size() > MAX_STEPS:
		_free_held(_done.pop_front())


## Desfaz o último passo. Devolve o nome da peça ("" se não tinha nada para desfazer).
func undo() -> String:
	return _walk(_done, _undone, false)


func redo() -> String:
	return _walk(_undone, _done, true)


func clear() -> void:
	_drop(_done)
	_drop(_undone)


func _walk(from: Array[Dictionary], to: Array[Dictionary], forward: bool) -> String:
	if from.is_empty():
		return ""
	var step := from[-1]
	if not _apply(step, forward):
		return ""
	from.pop_back()
	to.append(step)
	return String(step.name)


func _apply(step: Dictionary, forward: bool) -> bool:
	match String(step.type):
		"piece":
			var wanted: Dictionary = step.after if forward else step.before
			var now: Dictionary = step.before if forward else step.after
			return god.set_piece(String(step.id), wanted, now)
		"map_move":
			return god.move_map_piece(String(step.key), step.path, step.after if forward else step.before)
		"map_remove":
			if forward:
				var again: Dictionary = god.take_map_piece(String(step.key), step.path)
				step.merge(again, true)
				return not again.is_empty()
			if not god.return_map_piece(String(step.key), step.file, step.live):
				return false
			step.file = {}
			step.live = {}
			return true
	return false


func _drop(steps: Array[Dictionary]) -> void:
	for step in steps:
		_free_held(step)
	steps.clear()


## Peça apagada que ninguém mais vai trazer de volta: solta a memória.
static func _free_held(step: Dictionary) -> void:
	for part: String in ["file", "live"]:
		var held: Dictionary = step.get(part, {})
		if held.has("node") and is_instance_valid(held.node) and not (held.node as Node).is_inside_tree():
			(held.node as Node).free()
