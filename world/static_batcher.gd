class_name StaticBatcher
extends RefCounted
## Junta a decoração parada de um bloco em poucas malhas, para desenhar em poucas chamadas.
##
## O mapa tem centenas de pecinhas (caixotes, mesas de bar, letreiros, paredes e enfeites feitos
## de caixas), cada uma com o próprio material: cada uma é uma chamada de desenho, e é isso que
## mais pesa nos gráficos integrados (Intel HD). Ao carregar o bloco, as malhas paradas que usam
## o mesmo material (mesmo visual, mesmo se forem cópias) viram UMA malha por pedaço de
## CELL metros; as originais ficam invisíveis (a colisão delas continua valendo).
##
## Fica de fora o que muda ou se mexe: peças com comportamento próprio (portas, baús, NPCs,
## criaturas, loot, peças físicas), o que some com a câmera (FadeOccluder: telhado, paredes
## da frente), personagens com esqueleto, transparências e o que as missões fazem sumir/aparecer.
## No editor de mapa do dono (/editar) tudo volta ao normal (unbatch) para mexer nas peças.
##
## Distância de visão: cada lote junta só peças da mesma faixa de tamanho (Graphics.tier_of) e
## some com o alcance dela, mais o raio do lote. Lotes grandes ganham versões simplificadas
## para longe (LOD). A conta toda roda em outras threads (batch_job.gd): não trava o jogo.

const CELL := 32.0
const META := "static_batch"
## Meta de uma malha que muda sozinha (o ícone aceso do letreiro): nunca entra no lote.
const ALONE_META := "never_batch"
## Scripts cujas partes paradas podem ser juntadas: só as que não brilham (o letreiro muda o
## brilho dos tubos com a hora e pisca; a moldura e a placa ficam iguais).
const STATIC_SCRIPTS := ["neon_sign.gd"]
## Lotes com menos triângulos que isto não ganham LOD (não compensa).
const LOD_MIN_TRIANGLES := 1500
## Ângulos (graus) da simplificação: juntar normais até / separar a partir de.
const LOD_NORMAL_MERGE := 25.0
const LOD_NORMAL_SPLIT := 60.0

## Contas rodando em outras threads (o mundo espera por elas ao sair: wait_lods).
static var _tasks: Array[int] = []


## Junta o bloco `chunk` (já na árvore) na hora. Retorna quantas malhas viraram quantas.
static func batch(chunk: Node3D, skip_names := {}) -> Vector2i:
	if chunk.has_meta(META):
		return Vector2i.ZERO
	return job(chunk, skip_names).run_now()


## O mesmo, em fatias (ver batch_job.gd): quem chama roda `work` a cada quadro até devolver true.
static func job(chunk: Node3D, skip_names := {}) -> RefCounted:
	return load("res://world/batch_job.gd").new(chunk, skip_names)


## Anota uma tarefa que o mundo espera antes de sair.
static func track(task: int) -> void:
	_forget_finished()
	_tasks.append(task)


static func wait_task(task: int) -> void:
	if _tasks.has(task):
		_tasks.erase(task)
		WorkerThreadPool.wait_for_task_completion(task)


## Espera as contas em andamento (ao sair do mundo: a thread não pode ficar trabalhando com o jogo
## fechando).
static func wait_lods() -> void:
	for task in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()


## Simplificação (LODs) a partir dos arrays de uma superfície (só os canais padrão). Roda na
## thread: só faz conta, não cria a malha (isso fala com o servidor de desenho).
static func with_lods(arrays: Array) -> ImporterMesh:
	var clean := []
	clean.resize(Mesh.ARRAY_MAX)
	for channel in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX]:
		clean[channel] = arrays[channel]
	if clean[Mesh.ARRAY_INDEX] == null:
		# Sem índices a simplificação não acha os vértices vizinhos: junta os repetidos antes.
		var tool := SurfaceTool.new()
		tool.create_from_arrays(clean)
		tool.index()
		clean = tool.commit_to_arrays()
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, clean)
	importer.generate_lods(LOD_NORMAL_MERGE, LOD_NORMAL_SPLIT, [])
	if importer.get_surface_lod_count(0) == 0:
		return null
	return importer


## Fecha as tarefas que já terminaram (o Godot pede que toda tarefa seja esperada uma vez).
static func _forget_finished() -> void:
	var running: Array[int] = []
	for task in _tasks:
		if WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
		else:
			running.append(task)
	_tasks = running


## Desfaz (editor de mapa): mostra as originais e apaga as juntadas.
static func unbatch(chunk: Node) -> void:
	if not chunk.has_meta(META):
		return
	var data: Array = chunk.get_meta(META)
	chunk.remove_meta(META)
	if data.size() < 2:
		return
	for mesh: Variant in data[0]:
		if is_instance_valid(mesh):
			(mesh as MeshInstance3D).visible = true
	for merged: Variant in data[1]:
		if is_instance_valid(merged):
			(merged as Node).queue_free()


static func can_batch(mesh: MeshInstance3D, chunk: Node, skip_names: Dictionary) -> bool:
	if mesh.mesh == null or not mesh.is_visible_in_tree() or mesh.skin != null or mesh.get_parent() is Skeleton3D \
			or mesh.has_meta(ALONE_META):
		return false
	var node: Node = mesh
	while node and node != chunk:
		if skip_names.has(String(node.name)):
			return false
		if node is FadeOccluder or node is RigidBody3D or node is CharacterBody3D or node is Area3D \
				or node is AnimationPlayer or node is BoneAttachment3D or node is GPUParticles3D:
			return false
		# Modelo importado com animação (ventilador, placa balançando): fica de fora.
		if not node.scene_file_path.is_empty() and node != chunk and _animated(node):
			return false
		var script := node.get_script() as Script
		if script and node != mesh:
			var file := script.resource_path.get_file()
			if not STATIC_SCRIPTS.has(file):
				return false
		elif script and node == mesh:
			return false
		node = node.get_parent()
	return true


static func _animated(instance: Node) -> bool:
	if instance.has_meta("batch_animated"):
		return instance.get_meta("batch_animated")
	var animated := not instance.find_children("*", "AnimationPlayer", true, false).is_empty()
	instance.set_meta("batch_animated", animated)
	return animated


## Peça que brilha (emissão): o brilho pode mudar (letreiro), fica de fora.
static func glows(mesh: MeshInstance3D) -> bool:
	for surface in mesh.mesh.get_surface_count():
		var material := mesh.get_active_material(surface)
		if material is BaseMaterial3D and (material as BaseMaterial3D).emission_enabled:
			return true
	return false


static func opaque(material: Material) -> bool:
	if material is BaseMaterial3D:
		var base := material as BaseMaterial3D
		return base.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and base.next_pass == null
	return material is ShaderMaterial and (material as ShaderMaterial).next_pass == null


## Materiais iguais por dentro (cópias feitas por código) contam como o mesmo.
static func material_key(material: Material) -> String:
	if material is StandardMaterial3D:
		var m := material as StandardMaterial3D
		return "std:%s:%s:%s:%s:%s:%.2f:%.2f:%s:%s:%s:%s:%s:%s" % [
			m.albedo_color.to_html(), m.albedo_texture.get_rid() if m.albedo_texture else "",
			m.emission_enabled, m.emission.to_html() if m.emission_enabled else "", m.emission_energy_multiplier if m.emission_enabled else 0.0,
			m.metallic, m.roughness, m.shading_mode, m.uv1_triplanar, m.uv1_world_triplanar, m.uv1_scale, m.cull_mode,
			m.vertex_color_use_as_albedo]
	return "rid:%s" % material.get_rid()
