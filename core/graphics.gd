class_name Graphics
extends RefCounted
## Qualidade gráfica desta máquina (Settings.graphics_quality): sombra do sol, antisserrilhado,
## resolução 3D, brilho do neon e até onde se enxerga objetos pequenos e criaturas.
## Na primeira vez a qualidade vem da placa (suggested_quality): integrada começa na baixa.
##
## O que mais pesa no mundo é a quantidade de coisas desenhadas (cada personagem tem ~13
## partes, e os 9 blocos carregados têm dezenas de criaturas). Objetos pequenos (até
## SMALL_SIZE metros) somem além do alcance de visão; chão e casas grandes ficam sempre.

##
## Baixa e Média desenham no modo de compatibilidade (OpenGL, roda em qualquer placa); Alta e
## Ultra no Forward+ (Vulkan/D3D12), que tem oclusão de ambiente, luz indireta, neblina com
## volume e sombras macias. O modo de desenho só muda abrindo o jogo de novo: fica gravado em
## RENDERER_FILE, que o Godot lê na partida (application/config/project_settings_override).

const LEVELS := ["baixa", "media", "alta", "ultra"]
const LABELS := {"baixa": "Baixa (PC fraco)", "media": "Média", "alta": "Alta (placa de vídeo dedicada)", "ultra": "Ultra"}
## Até onde se vê criaturas e objetos pequenos (metros da câmera).
const VIEW_RANGE := {"baixa": 45.0, "media": 65.0, "alta": 95.0, "ultra": 130.0}
## Resolução do 3D (a interface fica sempre nítida).
const RENDER_SCALE := {"baixa": 0.6, "media": 0.85, "alta": 1.0, "ultra": 1.0}
const RENDERER := {"baixa": "gl_compatibility", "media": "gl_compatibility", "alta": "forward_plus", "ultra": "forward_plus"}
const RENDERER_FILE := "user://renderer.cfg"


## Modo de desenho com que o jogo abriu agora.
static func current_renderer() -> String:
	return str(ProjectSettings.get_setting_with_override("rendering/renderer/rendering_method"))


static func is_forward_plus() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


## A qualidade pede outro modo de desenho (só vale reabrindo o jogo)?
static func needs_restart(quality: String) -> bool:
	return RenderingServer.get_current_rendering_method() != RENDERER[quality]


## Grava o modo de desenho da qualidade para a próxima vez que o jogo abrir.
static func write_renderer(quality: String) -> void:
	var config := ConfigFile.new()
	config.set_value("rendering", "renderer/rendering_method", RENDERER[quality])
	config.save(RENDERER_FILE)


## Reabre o jogo (para trocar o modo de desenho), com os mesmos argumentos.
static func restart(tree: SceneTree) -> void:
	OS.set_restart_on_exit(true, OS.get_cmdline_args())
	tree.quit()
const SMALL_SIZE := 12.0


## Qualidade sugerida na primeira vez, pela placa de vídeo: integrada (Intel HD/UHD/Iris,
## AMD Radeon de APU "Vega/Graphics", placa de software) começa na baixa; o resto na média.
static func suggested_quality() -> String:
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	var vendor := RenderingServer.get_video_adapter_vendor().to_lower()
	if adapter.is_empty():
		return "media"
	for weak: String in ["intel", "llvmpipe", "softpipe", "swiftshader", "microsoft basic", "radeon(tm) graphics", "vega 3", "vega 6", "vega 8", "radeon r5", "radeon r7", "mali", "adreno"]:
		if adapter.contains(weak) or vendor.contains(weak):
			return "baixa"
	return "media"


## Liga o alcance de visão num objeto recém-criado (chamado para cada nó que entra na árvore).
static func on_node_added(node: Node, quality: String) -> void:
	var geometry := node as GeometryInstance3D
	if geometry == null or geometry.visibility_range_end > 0.0 or not _in_game_world(geometry):
		return
	var size := geometry.get_aabb().size
	if maxf(size.x, maxf(size.y, size.z)) > SMALL_SIZE:
		return
	geometry.visibility_range_end = VIEW_RANGE[quality]
	geometry.visibility_range_end_margin = 4.0
	geometry.set_meta("graphics_range", true)


## Pré-visualizações (cartões de personagem, editor de itens) ficam de fora: só o mundo do jogo.
static func _in_game_world(node: Node) -> bool:
	var viewport := node.get_viewport()
	return viewport != null and viewport == node.get_tree().root


## Aplica a qualidade em tudo que já existe (trocou na tela de configurações).
static func apply(tree: SceneTree, quality: String) -> void:
	var root := tree.root
	root.scaling_3d_scale = RENDER_SCALE[quality]
	# FSR só existe no Forward+; no de compatibilidade (padrão, PC fraco) a escala é bilinear.
	var fsr: bool = float(RENDER_SCALE[quality]) < 1.0 and is_forward_plus()
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if fsr else Viewport.SCALING_3D_MODE_BILINEAR
	root.msaa_3d = Viewport.MSAA_4X if quality == "ultra" else Viewport.MSAA_2X if quality == "alta" else Viewport.MSAA_DISABLED
	# Forward+: serrilhado fino (folhas, grades, fios) some com o TAA leve + FXAA nas altas.
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if is_forward_plus() else Viewport.SCREEN_SPACE_AA_DISABLED
	if is_forward_plus():
		var soft := RenderingServer.SHADOW_QUALITY_SOFT_HIGH if quality == "ultra" else RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM
		RenderingServer.directional_soft_shadow_filter_set_quality(soft)
		RenderingServer.positional_soft_shadow_filter_set_quality(soft)
	for sun: Node in tree.get_nodes_in_group("sun"):
		apply_sun(sun as DirectionalLight3D, quality)
	for world_env: Node in root.find_children("*", "WorldEnvironment", true, false):
		var env := (world_env as WorldEnvironment).environment
		if env:
			apply_environment(env, quality)
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		if node.has_meta("graphics_range"):
			(node as GeometryInstance3D).visibility_range_end = VIEW_RANGE[quality]


## Pós-processamento pela qualidade. Baixa: sem o brilho do neon (pesa na placa integrada).
## Forward+ (Alta/Ultra): oclusão de ambiente nos cantos (SSAO), luz rebatida entre superfícies
## próximas (SSIL, só Ultra) e neblina com volume, que pega a luz dos postes e do neon.
static func apply_environment(env: Environment, quality: String) -> void:
	env.glow_enabled = quality != "baixa"
	var high := is_forward_plus() and (quality == "alta" or quality == "ultra")
	env.ssao_enabled = high
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssil_enabled = high and quality == "ultra"
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	env.volumetric_fog_enabled = high
	env.volumetric_fog_density = 0.005
	env.volumetric_fog_albedo = Color(0.75, 0.72, 0.65)
	env.volumetric_fog_emission = Color(0, 0, 0)
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_length = 48.0 if quality == "ultra" else 32.0
	env.volumetric_fog_ambient_inject = 0.1
	env.volumetric_fog_sky_affect = 0.0
	# Neblina de volume já faz parte do serviço: a exponencial afina para não dobrar.
	env.set_meta("fog_factor", 0.75 if high else 1.0)
	env.tonemap_exposure = 1.0
	env.adjustment_saturation = 1.12
	# Brilho mais caprichado no Forward+ (mais camadas de bloom, neon espalhando mais).
	if high:
		# O Forward+ calcula a luz em espaço linear e sai mais escuro que o leve: exposição compensa.
		env.tonemap_exposure = 1.3
		env.adjustment_saturation = 1.25
		env.glow_normalized = true
		var levels: Array[float] = [0.0, 0.0, 0.6, 1.0, 0.8, 0.5, 0.2]
		for level in levels.size():
			env.set_glow_level(level, levels[level])


static func apply_sun(sun: DirectionalLight3D, quality: String) -> void:
	if sun == null:
		return
	sun.shadow_enabled = quality != "baixa"
	var high := quality == "alta" or quality == "ultra"
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if high \
			else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 90.0 if quality == "ultra" else 60.0 if high else 40.0
	sun.shadow_blur = 1.5 if high and is_forward_plus() else 1.0
	sun.light_volumetric_fog_energy = 1.0
