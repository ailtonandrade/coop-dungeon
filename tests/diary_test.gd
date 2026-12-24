extends SceneTree
## Diário do jogador e missão de inventário: herói novo (e herói antigo, pelo upgrade do kit)
## começa com mochila e diário; ter o diário começa a primeira missão; ler pelo inventário
## (Y / E) abre a leitura com o nome do herói, conclui a missão e ensina o fato; a tela de
## missões mostra a concluída; Item de missão no mapa vai direto para a mochila, some e começa
## a missão de início "item" (objetivo "pegar").
## godot --headless --fixed-fps 60 --path coop-dungeon -s tests/diary_test.gd

const SECOND := 60

var _frames := 0
var _failed := false
var _piece: Node3D


func _process(_delta: float) -> bool:
	_frames += 1
	match _frames:
		1:
			root.get_node("SaveService").use_test_storage("test_saves_diario")
			Engine.set_meta("auto_pick_character", true)
			root.get_node("Settings").camera_mode = "iso"
			root.get_node("NetService").world = {"id": "teste_diario", "name": "Teste"}
			change_scene_to_file("res://world/world.tscn")
		10:
			root.get_node("InputService")._try_join(-1)
		SECOND:
			var p := _player()
			var quests: Node = root.get_node("Quests")
			_check(p.inventory.has_bag() and p.inventory.has_item_id("diario_pessoal"), "herói novo tem mochila e diário")
			_check(quests.state_of("quem_sou_eu") == "ativa", "ter o diário começa a primeira missão (%s)" % quests.state_of("quem_sou_eu"))
			_check(quests.target_of(quests.def("quem_sou_eu"), p.global_position) == null, "sem ponto no mapa (é no inventário)")
			# Herói antigo, sem mochila: ganha mochila e diário.
			var old: RefCounted = load("res://items/inventory.gd").from_dict({"equipment": {}})
			old.upgrade_kit()
			_check(old.has_bag() and old.has_item_id("diario_pessoal") and old.to_dict().kit == 1, "herói antigo ganha mochila e diário (uma vez)")
			# Abre o inventário e lê o diário (Y / E em cima dele).
			_hud()._toggle_inventory(p.slot)
			var panel: Node = _hud()._inventories.get(p.slot)
			var path: Array = []
			for entry: Array in p.inventory.all_items(["bag"]):
				if entry[1].id == "diario_pessoal":
					path = entry[0]
			_check(panel != null and not path.is_empty(), "o diário está na mochila (%s)" % [path])
			panel._section = "bag"
			panel._container_path = path.slice(0, path.size() - 1)
			panel._cursor = path[-1]
			_check(panel._describe().contains("ler"), "o inventário diz que dá para ler")
			# Missão principal que só aparece depois do diário (próximo passo da história).
			var next_quest := QuestDef.new()
			next_quest.id = "teste_proximo"
			next_quest.title = "Teste próximo"
			next_quest.category = "principal"
			next_quest.giver = "Alda Quiroga"
			var needs: Array[String] = ["sabe_quem_sou"]
			next_quest.requires = needs
			quests.defs()["teste_proximo"] = next_quest
			# Outra que vem DEPOIS da primeira missão (campo "Vem depois de"), com outro NPC.
			var other := QuestDef.new()
			other.id = "teste_outro"
			other.title = "Teste outro"
			other.category = "principal"
			other.giver = "Ramiro Salvatierra"
			var previous: Array[String] = ["quem_sou_eu"]
			other.after = previous
			quests.defs()["teste_outro"] = other
			_check(quests.next_steps().is_empty(), "antes do diário: sem próximo passo")
			var alda: Node = _npc("Alda Quiroga")
			_check(alda != null and not alda._title.contains("Sucateiro"), "antes de conversar, só o nome em cima (%s)" % (alda._title if alda else ""))
			panel._quick()
		SECOND + 10:
			var p := _player()
			var quests: Node = root.get_node("Quests")
			var reader: Node = _hud()._services.get(p.slot)
			_check(reader != null and reader.get_script().resource_path.ends_with("lore_reader.gd"), "Y / E no diário abre a leitura")
			if reader:
				var text: String = reader._text.text
				_check(text.contains(String(p.display_name)) and not text.contains("{nome}") and not text.contains("{companhia}"), "o diário fala o nome do herói")
				_check(text.contains("por conta própria"), "jogando só, o diário diz que veio por conta própria")
			_check(not _hud()._inventories.has(p.slot), "o inventário fechou para ler")
			_check(quests.state_of("quem_sou_eu") == "entregue", "ler o diário conclui a missão (%s)" % quests.state_of("quem_sou_eu"))
			_check(root.get_node("Lore").knows("sabe_quem_sou"), "e o grupo sabe quem é")
			_check(p.inventory.has_item_id("diario_pessoal"), "o diário continua na mochila")
			var banner: Node = _hud().find_children("*", "QuestBanner", true, false)[0]
			var shown: Array = banner._queue.map(func(entry: Array) -> String: return String(entry[0]) + " " + String(entry[1]))
			shown.append(banner._kicker.text + " " + banner._title.text)
			_check(shown.any(func(t: String) -> bool: return t.contains("MISSÃO CONCLUÍDA") and t.contains("Quem sou eu")), "aviso grande: missão concluída (%s)" % [shown])
			_check(shown.any(func(t: String) -> bool: return t.contains("PRÓXIMO") and t.contains("Teste próximo")), "e o próximo passo")
			_check(quests.next_steps().has(quests.def("teste_proximo")), "a próxima missão principal vira próximo passo")
			_check(quests.next_steps().has(quests.def("teste_outro")), "\"vem depois de\" a primeira: também vira próximo passo")
			_check(quests.def("quem_sucateia") == null or quests.next_steps().has(quests.def("quem_sucateia")), "a missão do Ramiro (quem_sucateia) vira próximo passo depois do diário")
			_check(shown.any(func(t: String) -> bool: return t.contains("PRÓXIMOS PASSOS") and t.contains("Teste outro")), "o aviso lista os dois próximos passos")
			# Escolher qual rastrear: o minimapa/mapa só apontam para a escolhida.
			quests.set_focus("teste_outro")
			_check(quests.pointed().size() == 1 and quests.pointed()[0].id == "teste_outro", "rastrear a outra: o minimapa aponta só para ela")
			var alda: Node = _npc("Alda Quiroga")
			var target: Variant = quests.target_of(quests.def("teste_proximo"), p.global_position)
			_check(target is Vector3 and (target as Vector3).distance_to(alda.global_position) < 1.0, "o minimapa aponta para quem dá a missão")
			var log_text := ""
			for label: Label in _hud().find_children("*", "Label", true, false):
				if label.is_visible_in_tree():
					log_text += label.text + "\n"
			_check(log_text.contains("PRÓXIMO PASSO") and log_text.contains("Fale com Alda") and log_text.contains("Fale com Ramiro"), "o questLog mostra os dois próximos passos")
			_hud()._close_service(p.slot)
			alda._process(1.0)
			_check(alda._quest_mark.text == "!", "\"!\" em cima de quem tem missão para dar")
			_check(quests.npc_marks().get("Alda Quiroga") == "!", "o mesmo \"!\" vai para o minimapa e o mapa")
			# Conversar uma vez: o ofício aparece.
			p.teleport_to(alda.global_position + Vector3(0, 0, 2.0))
			_hud()._try_open_service(p.slot)
			_check(alda._title.contains("Sucateiro"), "depois de conversar, o ofício aparece (%s)" % alda._title)
			_hud()._close_service(p.slot)
		SECOND + 20:
			var p := _player()
			# Tela de missões na roda do inventário (Inventário -> Chip -> Habilidades -> Conhecimento -> Missões).
			_hud()._toggle_inventory(p.slot)
			for i in 4:
				_hud()._switch_panel(p.slot)
			var panel: Node = _hud()._inventories.get(p.slot)
			_check(panel != null and panel.get_script().resource_path.ends_with("quests_panel.gd"), "a roda chega na tela de missões")
			_check(panel != null and panel._header.text.contains("1 principais"), "conta as principais feitas (%s)" % (panel._header.text if panel else ""))
			if panel:
				var ids: Array = panel._choices.map(func(c: Array) -> String: return c[0])
				_check(ids.has("teste_proximo") and ids.has("teste_outro"), "a tela de missões lista os próximos passos para rastrear (%s)" % [ids])
				panel._cursor = ids.find("teste_proximo")
				panel._track()
				_check(root.get_node("Quests").focus().id == "teste_proximo", "escolher na tela de missões muda a rastreada")
			_hud()._close_inventory(p.slot)
			# Item de missão no mapa + missão que começa ao pegar o item.
			var quest := QuestDef.new()
			quest.id = "teste_pegar"
			quest.title = "Teste pegar"
			quest.start = "item"
			quest.start_target = "dagger"
			quest.return_to_giver = false
			var objective := QuestObjective.new()
			objective.kind = "pegar"
			objective.target = "dagger"
			var objectives: Array[QuestObjective] = [objective]
			quest.objectives = objectives
			root.get_node("Quests").defs()["teste_pegar"] = quest
			_piece = load("res://world/prefabs/missoes/item_de_missao.tscn").instantiate()
			_piece.container_id = "teste_item_missao"
			var line := ContainerItem.new()
			line.item_id = "dagger"
			var lines: Array[ContainerItem] = [line]
			_piece.contents = lines
			current_scene.add_child(_piece)
			_piece.global_position = p.global_position + Vector3(0.8, 0, 0)
		SECOND + 30:
			var p := _player()
			_check(_piece.visible and _piece._visual != null and _piece._visual.get_child_count() > 0, "o item de missão aparece no chão com o modelo do item")
			p._pick_up()
		SECOND + 40:
			var p := _player()
			var quests: Node = root.get_node("Quests")
			_check(p.inventory.has_item_id("dagger"), "pegar põe o item direto na mochila")
			_check(not _piece.visible, "e o item some do mapa")
			_check(quests.state_of("teste_pegar") == "entregue", "início \"item\" + objetivo \"pegar\" (%s)" % quests.state_of("teste_pegar"))
			# Conversa antes da oferta (palavra "sucata") e objetivos em ordem.
			var ordered := QuestDef.new()
			ordered.id = "teste_ordem"
			ordered.title = "Teste ordem"
			ordered.giver = "Ramiro Salvatierra"
			ordered.offer_keywords = PackedStringArray(["ferragem"])
			ordered.offer_replies = PackedStringArray(["Sucata se vende, mas mostra serviço antes."])
			ordered.offer_text = "Limpa o pátio pra mim."
			var talk_goal := QuestObjective.new()
			talk_goal.kind = "falar"
			talk_goal.npc = "Ramiro Salvatierra"
			talk_goal.keywords = PackedStringArray(["patio"])
			talk_goal.replies = PackedStringArray(["Tá cheio de cano lá."])
			var kill_goal := QuestObjective.new()
			kill_goal.kind = "matar"
			kill_goal.target = "punk"
			kill_goal.amount = 1
			var goals: Array[QuestObjective] = [talk_goal, kill_goal]
			ordered.objectives = goals
			quests.defs()["teste_ordem"] = ordered
			var ze: Node = _npc("Ramiro Salvatierra")
			p.teleport_to(ze.global_position + Vector3(0, 0, 2.0))
			_hud()._try_open_service(p.slot)
		SECOND + 50:
			var p := _player()
			var quests: Node = root.get_node("Quests")
			var talk: Node = _hud()._services.get(p.slot)
			var labels: Array = talk._topics.get_children().map(func(b: Node) -> String: return String(b.get("text")))
			_check(labels.has("Ferragem") and not labels.any(func(t: String) -> bool: return t.contains("Teste ordem")), "antes da palavra, o Zé não oferece: botão da palavra (%s)" % [labels])
			talk.say("ferragem")
			_check(talk._pending_quest != null and talk._pending_quest.id == "teste_ordem", "dita a palavra, ele oferece (Aceito / Agora não)")
			talk._accept_quest(talk._pending_quest)
			_check(quests.state_of("teste_ordem") == "ativa", "aceitou")
			_check(quests.shown_objectives(quests.def("teste_ordem")) == [0], "em ordem: só o 1º objetivo aparece")
			quests.on_kill("punk")
			_check(quests.count_of("teste_ordem", 1) == 0, "matar antes da hora não conta")
			talk.say("patio")
			_check(quests.objective_done(quests.def("teste_ordem"), 0) and quests.shown_objectives(quests.def("teste_ordem")) == [0, 1], "falou: libera o próximo")
			quests.on_kill("punk")
			_check(quests.state_of("teste_ordem") == "pronta", "agora o objetivo conta e a missão fica pronta")
			_hud()._close_service(p.slot)
			print("DIÁRIO: " + ("FALHOU" if _failed else "OK"))
			quit(1 if _failed else 0)
	return false


func _npc(npc_name: String) -> Node:
	for npc: Node in get_nodes_in_group("npcs"):
		if npc.npc_name == npc_name:
			return npc
	return null


func _hud() -> Node:
	return get_first_node_in_group("hud")


func _player() -> Node:
	return get_nodes_in_group("players")[0]


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FALHOU ") + what)
	if not ok:
		_failed = true
