extends SceneTree
## A história principal até o laboratório, passo a passo: O caderno vermelho -> No fim da estrada.
## Confere que cada passo aponta um lugar no mapa (ninguém fica perdido), que o caminho a pé existe e
## que a última conversa fecha a missão.
## Rodar: godot --headless --fixed-fps 60 --path . -s tests/lab_quest_test.gd

var _frames := 0
var _failed := false
var _quests: Node


func _process(_delta: float) -> bool:
	_frames += 1
	match _frames:
		1:
			root.get_node("SaveService").use_test_storage("test_saves_lab_quest")
			Engine.set_meta("auto_pick_character", true)
			root.get_node("NetService").world = {"id": "teste_lab", "name": "Teste"}
			change_scene_to_file("res://world/world.tscn")
		10:
			root.get_node("InputService")._try_join(-1)
		60:
			_quests = root.get_node("Quests")
			var all: Dictionary = _quests.states()
			all["quem_sou_eu"] = {"state": "entregue", "count": [1]}
			all["quem_sucateia"] = {"state": "entregue", "count": [1, 5, 1]}
			_quests._store(all)
			_step("caderno_vermelho")
			_step("fim_da_estrada")
			_check(root.get_node("Lore").knows("lab4_revelado"), "a história do Lab 4 fecha com o Evaristo")
			print("MISSÃO DO LABORATÓRIO: " + ("FALHOU" if _failed else "OK"))
			quit(1 if _failed else 0)
	return false


func _step(id: String) -> void:
	var quest: Resource = _quests.def(id)
	_check(quest != null and _quests.available(quest), "%s: dá para pegar" % id)
	var player := get_first_node_in_group("players")
	var here := Vector3(32, 0, 38)
	_check(_quests.target_of(quest, here) is Vector3, "%s: o mapa aponta quem dá a missão" % id)
	_quests._accept(id, player)
	for i in quest.objectives.size():
		var objective: Resource = quest.objectives[i]
		var spot: Variant = _quests.target_of(quest, here)
		# O caderno é item de um baú: a área do passo anterior já levou até a casa.
		if objective.target != "diario_helena":
			_check(spot is Vector3, "%s, passo %d aponta no mapa: %s" % [id, i + 1, objective.text()])
		if spot is Vector3:
			print("       %s → %s (%.0f m)" % [here.round(), (spot as Vector3).round(), here.distance_to(spot)])
			here = spot
		if objective.kind == "falar":
			_quests.set_focus(id)
			_quests._marks = {objective.npc: "!"}
			_quests._marks_at = Time.get_ticks_msec() / 1000.0
			_check(_quests.npc_mark_of(objective.npc) == ["◆", _quests.FOCUS_COLOR], "%s: a marca azul vence o ! amarelo de outra missão" % objective.npc)
		match objective.kind:
			"falar":
				for word: String in objective.keywords:
					_quests._event("falar", objective.npc, root.get_node("Lore").normalize(word), player)
			_:
				_quests._event(objective.kind, objective.target, "", player)
		_check(_quests.objective_done(quest, i) or _quests.state_of(id) == "entregue", "passo %d cumprido" % (i + 1))
	_check(_quests.state_of(id) == "entregue", "%s: missão concluída" % id)


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	_failed = _failed or not ok
