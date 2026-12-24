class_name CameraOcclusion
extends Node
## Decide a cada quadro o que deve sumir para os jogadores desta tela não ficarem escondidos:
## com alguém dentro da casa, o telhado some e as paredes da frente ficam translúcidas; o que
## estiver entre a câmera e um jogador fica transparente, menos construção: ela continua inteira (de fora
## não se vê o que tem dentro) e só o corpo do jogador aparece através dela. Fica como filho da câmera.
## Paredes pintadas na grade (peças da biblioteca) usam outro jeito: o material delas abre um
## buraco em volta de cada jogador; aqui só passamos onde os jogadores estão na tela.
## Na câmera atrás do herói (estilo GTA) nada some: dá para girar a câmera, e ela já fica
## do lado de dentro de paredes e telhados.

## Quantas coisas o raio atravessa procurando o que tapa (paredes em sequência, árvore + telhado).
const MAX_HITS := 8
## Alturas (m) do corpo que, tapadas por algo sólido, fazem ele aparecer através.
const GHOST_FROM := 1.0
const GHOST_SHADER := preload("res://world/materials/atras_da_parede.gdshader")
## Aparece e some nesta rapidez (1/s); confere de novo as peças do corpo (trocou de roupa) a cada tanto (s).
const GHOST_SPEED := 6.0
const GHOST_REFRESH := 0.3
## Quem é escondido dentro de um prédio que precisou abrir sem ninguém nele.
const SECRETS := ["containers", "loot", "npcs", "enemies", "quest_items", "lore_notes", "physics_props"]
## Prédio aberto só por causa da câmera -> {malha: camadas de antes}.
var _secrets := {}
var _secrets_timer := 0.0
## Jogador -> {material, amount, refresh}.
var _ghosts := {}
## Alturas (m) do corpo que precisam aparecer: canela, peito e cabeça.
const BODY_POINTS := [0.5, 1.1, 1.6]
const TILES_DIR := "res://world/tiles"

var _wall_materials: Array[ShaderMaterial] = []

@onready var _camera: Camera3D = get_parent()


func _ready() -> void:
	for file in ResourceLoader.list_directory(TILES_DIR):
		if file.begins_with("wall_") and file.ends_with(".tres"):
			var material := load(TILES_DIR.path_join(file)) as ShaderMaterial
			if material:
				_wall_materials.append(material)


func _process(delta: float) -> void:
	var local_players: Array[Player] = []
	for player: Player in get_tree().get_nodes_in_group("players"):
		if player.is_local():
			local_players.append(player)
	if _camera.has_method("is_behind") and _camera.is_behind():
		local_players.clear()

	_update_wall_cutout(local_players)
	var blocking := {}
	var covered := {}
	for player in local_players:
		# Do herói para a câmera: ela às vezes fica dentro de um prédio alto, e de dentro o raio não bate nele.
		for height: float in BODY_POINTS:
			for piece: Node in _between(player.global_position + Vector3.UP * height, _camera.global_position):
				blocking[piece] = true
				if height >= GHOST_FROM and (not piece is FadeOccluder or ((piece as FadeOccluder).stays_solid() and not _anyone_in(piece, local_players) and not (piece as FadeOccluder).swallows(_camera.global_position))):
					covered[player] = true
	_update_ghosts(covered, delta)

	for occluder: FadeOccluder in get_tree().get_nodes_in_group("fade_occluders"):
		var fades := blocking.has(occluder) and not occluder.stays_solid()
		# Prédio oco só some se está mesmo na frente de quem entrou; casa com zona some com alguém dentro.
		if _anyone_in(occluder, local_players) and (occluder.has_zone() or blocking.has(occluder)):
			occluder.target = occluder.inside_fade
			_reveal(occluder)
		elif blocking.has(occluder) and occluder.swallows(_camera.global_position):
			# A câmera está dentro dele: abre, mas quem está de fora não vê o que tem lá.
			occluder.target = occluder.inside_fade
			if not _secrets.has(occluder):
				_secrets[occluder] = {}
				_secrets_timer = 0.0
		else:
			occluder.target = occluder.see_through if fades else 0.0
			if occluder.faded() == 0.0:
				_reveal(occluder)
	_keep_secrets(delta)


## Esconde (só da tela) baú, item, gente e criatura que estão dentro dos prédios abertos pela câmera.
func _keep_secrets(delta: float) -> void:
	for occluder: Variant in _secrets.keys():
		if not is_instance_valid(occluder):
			_show(_secrets[occluder])
			_secrets.erase(occluder)
	_secrets_timer -= delta
	if _secrets.is_empty() or _secrets_timer > 0.0:
		return
	_secrets_timer = GHOST_REFRESH
	for occluder: FadeOccluder in _secrets:
		var hidden: Dictionary = _secrets[occluder]
		_show(hidden)
		hidden.clear()
		for group: String in SECRETS:
			for node: Node in get_tree().get_nodes_in_group(group):
				if node is Node3D and occluder.encloses((node as Node3D).global_position):
					for mesh: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
						if mesh.layers != 0:
							hidden[mesh] = mesh.layers
							mesh.layers = 0


func _reveal(occluder: FadeOccluder) -> void:
	if _secrets.has(occluder):
		_show(_secrets[occluder])
		_secrets.erase(occluder)


func _show(hidden: Dictionary) -> void:
	for mesh: Variant in hidden:
		if is_instance_valid(mesh):
			(mesh as GeometryInstance3D).layers = hidden[mesh]


func _anyone_in(occluder: FadeOccluder, players: Array[Player]) -> bool:
	return players.any(func(player: Player) -> bool: return occluder.encloses(player.global_position))


## Corpo de cada jogador tapado aparece através do que está na frente, na cor dele.
func _update_ghosts(covered: Dictionary, delta: float) -> void:
	for player: Player in covered:
		if not _ghosts.has(player):
			var material := ShaderMaterial.new()
			material.shader = GHOST_SHADER
			material.render_priority = 20
			material.set_shader_parameter("cor", GameConfig.PLAYER_COLORS[player.index % GameConfig.PLAYER_COLORS.size()])
			_ghosts[player] = {"material": material, "amount": 0.0, "refresh": 0.0}
	for player: Variant in _ghosts.keys():
		if not is_instance_valid(player):
			_ghosts.erase(player)
			continue
		var ghost: Dictionary = _ghosts[player]
		ghost.amount = move_toward(ghost.amount, 1.0 if covered.has(player) else 0.0, delta * GHOST_SPEED)
		ghost.refresh -= delta
		var material: ShaderMaterial = ghost.material
		material.set_shader_parameter("forca", ghost.amount)
		if ghost.amount == 0.0:
			_ghost_meshes(player, null, material)
			_ghosts.erase(player)
		elif ghost.refresh <= 0.0:
			ghost.refresh = GHOST_REFRESH
			_ghost_meshes(player, material, null)


func _ghost_meshes(player: Player, overlay: Material, only: Material) -> void:
	for mesh: MeshInstance3D in player.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		if only == null or mesh.material_overlay == only:
			mesh.material_overlay = overlay


## Passa para as paredes pintadas onde está cada jogador desta tela (tela 0..1 e distância).
func _update_wall_cutout(local_players: Array[Player]) -> void:
	if _wall_materials.is_empty():
		return
	var view := _camera.get_viewport().get_visible_rect().size
	var to_camera := _camera.global_transform.affine_inverse()
	var players: Array[Vector4] = []
	for i in 4:
		var data := Vector4.ZERO
		if i < local_players.size():
			var chest := local_players[i].global_position + Vector3.UP * 1.0
			var screen := _camera.unproject_position(chest) / view
			data = Vector4(screen.x, screen.y, -(to_camera * chest).z, 1.0)
		players.append(data)
	for material in _wall_materials:
		material.set_shader_parameter("occlusion_players", players)
		material.set_shader_parameter("aspect", view.x / view.y)


## Tudo o que tapa a linha: a peça que some (FadeOccluder) ou, sem ela, o corpo em que o raio bateu.
func _between(from: Vector3, to: Vector3) -> Array[Node]:
	var found: Array[Node] = []
	var space := _camera.get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	for i in MAX_HITS:
		var query := PhysicsRayQueryParameters3D.create(from, to, GameConfig.LAYER_WORLD | GameConfig.LAYER_OCCLUDER, exclude)
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		exclude.append(hit.rid)
		var node: Node = hit.collider
		while node and not node is FadeOccluder:
			node = node.get_parent()
		found.append(node if node else hit.collider as Node)
	return found
