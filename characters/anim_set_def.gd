@tool
extends Resource
## Ficha de um conjunto de animações (um tipo de corpo): para cada AÇÃO que o jogo pede ("move",
## "jump", "slash"...), os clipes em ordem de preferência (usa o primeiro que o modelo tiver).
## Um arquivo por conjunto em characters/anims/<id>.tres; editada no painel "Animações".
## Conjunto com `base` herda tudo dela e só troca o que listar (ex.: zumbi = humano com o andar
## e o ataque de zumbi). O jogo pede o Dictionary pronto por AnimSets.get_set(id).
## Carregada pelo caminho (sem class_name).

## Identificador (nome do arquivo).
@export var id := ""
## Esqueleto: "quaternius_humanoid" ganha as animações montadas por código e o tranco do golpe.
@export var rig := ""
## Bibliotecas de clipes: prefixo -> arquivo (ex.: "mixamo" -> res://assets/animations/mixamo_humanoid.res).
## O clipe "ual/X" é trocado sozinho pelo "mixamo/X" quando ele existe.
@export var libraries: Dictionary = {}
## Ações que repetem.
@export var loop := PackedStringArray()
## Ação -> clipes em ordem de preferência.
@export var actions: Dictionary = {}
## Conjunto do qual herda (opcional).
@export var base: Resource


## Dicionário que o CharacterAnimator usa: {"rig", "libraries", "loop", "actions"}, com a base
## aplicada por baixo.
func to_dict() -> Dictionary:
	var result := {"rig": rig, "libraries": libraries.duplicate(), "loop": Array(loop), "actions": {}}
	if base and base.has_method("to_dict"):
		result = base.to_dict()
		if not rig.is_empty():
			result.rig = rig
		for prefix: String in libraries:
			result.libraries[prefix] = libraries[prefix]
		for action: String in loop:
			if action not in result.loop:
				result.loop.append(action)
	for action: String in actions:
		result.actions[action] = Array(actions[action])
	return result
