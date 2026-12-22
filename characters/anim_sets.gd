class_name AnimSets
extends RefCounted
## Mapas de animação por tipo de corpo. O jogo pede AÇÕES ("move", "attack", "hit"...)
## e cada tipo de criatura diz quais clipes do modelo dela fazem cada ação, com alternativas
## em ordem (usa a primeira que o modelo tiver). Um cachorro, um rato ou um dragão ganham
## o próprio mapa (e o próprio esqueleto), sem mexer no código do herói nem da IA.
##
## "rig" identifica o esqueleto. Só o esqueleto humano dos modelos atuais recebe as
## animações montadas por código (ProceduralAnims); outros usam só os clipes do modelo.
## "loop" lista as ações que repetem.

## Clipes "ual/...": captura de movimento (Universal Animation Library, CC0) transferida para o
## esqueleto dos personagens (assets/animations/ual_humanoid.res, tools/retarget_ual.gd). Os do
## pacote original (sem "ual/") ficam de reserva.
const HUMANOID := {
	"rig": "quaternius_humanoid",
	# "mixamo": animações baixadas da Mixamo (tools/importar_mixamo.gd); quando existe a mesma
	# animação nela, passa na frente da "ual/" (CharacterAnimator._clip_for).
	"libraries": {"ual": "res://assets/animations/ual_humanoid.res", "mixamo": "res://assets/animations/mixamo_humanoid.res"},
	"loop": ["idle", "idle_aim", "idle_alt", "talk", "sprint", "fall", "hang", "ladder",
		"move", "move_back", "move_left", "move_right", "move_fl", "move_fr", "move_bl", "move_br", "move_shoot",
		"move_lean_l", "move_lean_r",
		"walk", "walk_back", "walk_left", "walk_right", "walk_fl", "walk_fr", "walk_bl", "walk_br"],
	"actions": {
		"idle": ["ual/Idle_Loop", "Idle"],
		"idle_aim": ["ual/Pistol_Aim_Neutral", "Idle_Gun_Pointing", "Idle"],
		# Trote (velocidade normal) em 8 direções em relação a para onde o corpo olha.
		"move": ["ual/Jog_Fwd_Loop", "Run"],
		"move_back": ["ual/Jog_Bwd_Loop", "Run_Back", "Run"],
		"move_left": ["ual/Jog_Left_Loop", "Run_Left", "Run"],
		"move_right": ["ual/Jog_Right_Loop", "Run_Right", "Run"],
		"move_fl": ["ual/Jog_Fwd_L_Loop", "Run"],
		"move_fr": ["ual/Jog_Fwd_R_Loop", "Run"],
		"move_bl": ["ual/Jog_Bwd_L_Loop", "Run_Back", "Run"],
		"move_br": ["ual/Jog_Bwd_R_Loop", "Run_Back", "Run"],
		"move_shoot": ["ual/Jog_Fwd_Loop", "Run_Shoot", "Run"],
		"move_lean_l": ["ual/Jog_Fwd_LeanL_Loop", "Run"],
		"move_lean_r": ["ual/Jog_Fwd_LeanR_Loop", "Run"],
		# Andando (devagar).
		"walk": ["ual/Walk_Fwd_Loop", "Walk", "Run"],
		"walk_back": ["ual/Walk_Bwd_Loop", "Run_Back", "Run"],
		"walk_left": ["ual/Walk_L_Loop", "Run_Left", "Run"],
		"walk_right": ["ual/Walk_R_Loop", "Run_Right", "Run"],
		"walk_fl": ["ual/Walk_Fwd_L_Loop", "Walk", "Run"],
		"walk_fr": ["ual/Walk_Fwd_R_Loop", "Walk", "Run"],
		"walk_bl": ["ual/Walk_Bwd_L_Loop", "Run_Back", "Run"],
		"walk_br": ["ual/Walk_Bwd_R_Loop", "Run_Back", "Run"],
		"sprint": ["ual/Sprint_Loop", "Run"],
		# Pulo da Mixamo: "Jumping Up" (agacha, empurra e sobe), corrida com pulo, queda e aterrissagens.
		"jump": ["mixamo/Jump_Up", "ual/Jump_Start", "Jump"],
		"jump_run": ["mixamo/Jump_Run", "mixamo/Jump_Up", "ual/Jump_Start", "Jump"],
		"jump_down": ["mixamo/Jump_Down", "ual/Jump_Loop", "Jump"],
		"fall": ["ual/Jump_Loop", "Fall", "Jump"],
		"land": ["ual/Jump_Land", "Land"],
		"land_hard": ["mixamo/Land_Hard", "ual/Jump_Land", "Land"],
		# Arranque, parada e viradas (entram no motion matching com a velocidade de cada quadro).
		"start_walk": ["mixamo/Walk_Start"],
		"stop": ["mixamo/Walk_Stop"],
		"stop_run": ["ual/Sprint_Exit"],
		"turn180": ["ual/Turn180_L"],
		"turn180_walk": ["mixamo/Walk_Turn180", "ual/Turn180_L"],
		"turn_l": ["ual/Turn90_L"],
		"turn_r": ["ual/Turn90_R"],
		"climb": ["ual/ClimbUp_1m", "Climb", "Interact"],
		# Borda alta (acima do peito): agarra, pendura e puxa o corpo.
		"climb_high": ["ual/ClimbUp_2m", "ual/ClimbUp_1m", "Climb", "Interact"],
		# Escalada da Mixamo: pular e agarrar a quina, pendurado, subir agachando.
		"jump_to_hang": ["mixamo/Jump_To_Hang", "mixamo/Hang_Grab"],
		"hang_grab": ["mixamo/Hang_Grab"],
		"hang": ["mixamo/Hang_Idle_Loop"],
		"climb_hang": ["mixamo/Hang_ClimbUp", "ual/ClimbUp_2m"],
		"climb_wall": ["mixamo/Climb_Wall", "ual/ClimbUp_2m"],
		"ladder": ["mixamo/Ladder_Up_Loop"],
		"roll": ["ual/Roll", "Roll"],
		"roll_dive": ["mixamo/Roll_Dive", "ual/Roll"],
		# Golpes do bastão da Mixamo (inteiros: preparação, golpe e volta).
		"melee_h": ["mixamo/Melee_Horizontal"],
		"melee_down": ["mixamo/Melee_Downward"],
		"melee_back": ["mixamo/Melee_Backhand"],
		"melee_heavy": ["mixamo/Melee_Heavy"],
		# Combo do corpo a corpo: um clipe por golpe (o 3º é o mais pesado), cada um na velocidade
		# natural, casando o instante do impacto (CharacterAnimator.impact_time) com o acerto.
		"slash": ["ual/Sword_Regular_A", "ual/Sword_Attack", "Sword_Slash", "Punch_Right"],
		"slash2": ["ual/Sword_Regular_B", "ual/Sword_Attack", "Sword_Slash", "Punch_Right"],
		"slash3": ["ual/Sword_Light_C", "ual/Sword_Attack", "Sword_Slash", "Punch_Right"],
		"shoot": ["ual/Pistol_Shoot", "Gun_Shoot", "Interact"],
		"punch": ["ual/Punch_Cross", "Punch_Right"],
		"hit": ["ual/Hit_Chest", "HitRecieve", "HitRecieve_2"],
		"hit_stomach": ["ual/Hit_Stomach", "HitRecieve"],
		"hit_head": ["ual/Hit_Head", "HitRecieve_2", "HitRecieve"],
		"hit_left": ["ual/Hit_Shoulder_L", "HitRecieve"],
		"hit_right": ["ual/Hit_Shoulder_R", "HitRecieve"],
		"hit_heavy": ["ual/Hit_Knockback", "HitRecieve_2"],
		"death": ["ual/Death01", "Death"],
		"death_alt": ["ual/Death02", "Death"],
		# Pegar: inclinada leve do tronco (não ajoelha até o chão).
		"pickup": ["ual/PickUp_Table", "ual/PickUp_Kneeling", "Interact"],
		"throw": ["ual/OverhandThrow", "Punch_Right"],
		"drink": ["ual/Consume", "Interact"],
		"open": ["ual/Chest_Open", "Interact"],
		"talk": ["ual/Idle_Talking_Loop", "Idle"],
		# Gestos dos NPCs.
		"wave": ["Wave"],
		"fidget": ["ual/Interact", "Interact", "Idle_Neutral"],
		"idle_alt": ["ual/Idle_LookAround_Loop", "Idle_Neutral", "Idle"],
	},
}

## Corrompidos: o mesmo corpo humano, com o andar e o ataque de zumbi.
static func zombie() -> Dictionary:
	var anims: Dictionary = HUMANOID.duplicate(true)
	var actions: Dictionary = anims.actions
	actions["idle"] = ["ual/Zombie_Idle_Loop", "Idle"]
	for action: String in ["move", "move_fl", "move_fr", "move_shoot", "sprint"]:
		actions[action] = ["ual/Zombie_Run_Fwd_Loop", "Run"]
	for action: String in ["walk", "walk_fl", "walk_fr"]:
		actions[action] = ["ual/Zombie_Walk_Fwd_Loop", "Walk", "Run"]
	actions["punch"] = ["ual/Zombie_Scratch", "ual/Zombie_Bite", "Punch_Right"]
	return anims


## Exemplo de como fica um quadrúpede (cachorro, lobo, rato) quando entrar um modelo dele:
## os nomes dos clipes dependem do pacote; ajuste para o que o modelo trouxer.
const QUADRUPED := {
	"rig": "quadruped",
	"loop": ["idle", "move"],
	"actions": {
		"idle": ["Idle"],
		"move": ["Gallop", "Run", "Walk"],
		"punch": ["Attack", "Bite", "Headbutt"],
		"hit": ["HitReact", "Hit"],
		"death": ["Death"],
	},
}
