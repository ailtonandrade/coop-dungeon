class_name AnimSets
extends RefCounted
## Mapas de animação por tipo de corpo. O jogo pede AÇÕES ("move", "attack", "hit"...) e cada
## tipo de corpo diz quais clipes do modelo dele fazem cada ação, com alternativas em ordem (usa a
## primeira que o modelo tiver). Um cachorro, um rato ou um dragão ganham o próprio conjunto (e o
## próprio esqueleto), sem mexer no código do herói nem da IA.
##
## Os conjuntos são fichas (characters/anim_set_def.gd), uma por arquivo em SETS_DIR, editadas no
## painel "Animações" do editor: "humanoid" (herói, NPCs, criaturas humanas), "zombie" (o humano
## com andar e ataque de zumbi), "quadruped" (exemplo para quando entrar um modelo de bicho).
##
## Clipes "ual/...": captura de movimento (Universal Animation Library, CC0) transferida para o
## esqueleto dos personagens (tools/retarget_ual.gd). "mixamo/...": baixados da Mixamo
## (tools/importar_mixamo.gd, uma ficha por clipe em assets/animations/clips/); quando existe a
## mesma animação nela, passa na frente da "ual/" (CharacterAnimator._clip_for). Sem prefixo: os
## do pacote original do modelo (reserva).

const SETS_DIR := "res://characters/anims"

static var _cache := {}


## Conjunto pronto para o CharacterAnimator ({"rig", "libraries", "loop", "actions"}).
## Sem ficha com esse id: devolve o "humanoid".
static func get_set(id: String) -> Dictionary:
	if not _cache.has(id):
		var path := SETS_DIR.path_join(id + ".tres")
		if not ResourceLoader.exists(path):
			push_warning("Conjunto de animação '%s' não existe em %s; usando humanoid." % [id, SETS_DIR])
			return get_set("humanoid") if id != "humanoid" else {}
		_cache[id] = (load(path) as Resource).to_dict()
	return _cache[id]


## Esquece o que já foi lido (o painel chama depois de salvar uma ficha).
static func reload() -> void:
	_cache.clear()
