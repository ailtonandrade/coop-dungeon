class_name GameConfig
extends RefCounted
## Escala e proporções de referência do jogo.
## Regra de ouro: 1 unidade = 1 metro = 1 tile. Todo asset é modelado nessa escala.

## Nome do jogo (menu, janela, exportação). Troque aqui.
const GAME_TITLE := "Corrumpted"

const MAX_PLAYERS := 4

## O mapa do mundo (único para todos; só o dono do jogo edita, no editor).
## A cena world/world.tscn aponta para o mesmo arquivo.
const WORLD_MAP := "res://world/test_world.tres"

# Personagem (altura ~1.8 tile, como herói de dungeon crawler isométrico)
const PLAYER_HEIGHT := 1.8
## Criatura parada em casa dorme (sem física nem animação) quando todo jogador está além de
## CREATURE_SLEEP_AT (m), e acorda quando algum chega a CREATURE_WAKE_AT: mais longe que o alcance de
## qualquer arma e que a visão de qualquer criatura.
const CREATURE_SLEEP_AT := 60.0
## Segundos sem chegar mais perto de casa até a criatura se acomodar onde está.
const CREATURE_HOME_PATIENCE := 2.0
const CREATURE_WAKE_AT := 52.0
## O ponto de criaturas só as cria quando algum jogador chega a isto (m): o mapa carregado tem dezenas
## que ninguém vê.
const CREATURE_SPAWN_AT := 78.0
const PLAYER_RADIUS := 0.35
const PLAYER_SPEED := 4.5
const PLAYER_ACCEL := 40.0
const PLAYER_TURN_SPEED := 18.0
const GRAVITY := 30.0

# Pulo e escalada
## Altura máxima do pulo ~1,2 m. A escalada agarra bordas até MANTLE_REACH acima do pé,
## então pulando dá para subir em coisas de até ~2,7 m (pilares, carro, contêiner).
const JUMP_VELOCITY := 8.5
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.12
const MANTLE_REACH := 1.6
const MANTLE_TIME := 0.4

# Rolada (esquiva)
const DODGE_SPEED := 8.0
## Peças físicas (cone, barril) empurradas pelo herói: no máximo esta fração do passo dele vira
## velocidade da peça (0..1), e o empurrão bate esta altura acima da base (m).
const PUSH_SHARE := 0.3
const PUSH_HEIGHT := 0.15
## Correr (segurando Shift/LB): multiplica a velocidade de andar.
const SPRINT_FACTOR := 1.6
## Andando (Ctrl alterna; no controle, analógico pouco inclinado). Trote = PLAYER_SPEED, corrida = × SPRINT_FACTOR.
const PLAYER_WALK_SPEED := 2.0
## Na escada: parte da velocidade que sobra subindo e descendo.
const STAIRS_UP_FACTOR := 0.42
const STAIRS_DOWN_FACTOR := 0.48
const DODGE_TIME := 0.4
const DODGE_COOLDOWN := 1.0

# Câmera: perspectiva com FOV baixo (quase ortográfica), pitch e yaw fixos
const CAMERA_YAW_DEG := 45.0
const CAMERA_PITCH_DEG := -50.0
const CAMERA_FOV := 30.0
const CAMERA_DIST_MIN := 17.0
const CAMERA_DIST_MAX := 28.0
const CAMERA_FOLLOW_SPEED := 6.0
const CAMERA_ZOOM_SPEED := 3.0
## Distância entre os jogadores mais afastados que leva ao zoom máximo.
const CAMERA_SPREAD_FOR_MAX := 14.0
## Câmera atrás do herói (estilo GTA, só com 1 jogador na tela).
const BEHIND_DISTANCE := 4.2
const BEHIND_HEIGHT := 1.55
## Para a direita do herói (câmera "de ombro"), para não tapar a mira.
const BEHIND_SHOULDER := 0.55
const BEHIND_FOV := 65.0
const BEHIND_PITCH_MIN := -1.15
const BEHIND_PITCH_MAX := 0.45
## Radianos por pixel do mouse e por segundo no analógico (vezes a sensibilidade).
const BEHIND_MOUSE_SPEED := 0.0035
const BEHIND_STICK_SPEED := 2.9
## Analógico: subir e descer é mais lento que girar; no fundo, acelera até LOOK_BOOST depois de um tempo;
## em cima de uma criatura, segura (LOOK_ON_ENEMY). LOOK_SMOOTH tira o tranco (1/s).
const LOOK_PITCH_SHARE := 0.62
const LOOK_BOOST := 1.45
const LOOK_BOOST_TIME := 0.5
const LOOK_ON_ENEMY := 0.6
const LOOK_SMOOTH := 22.0
## Sem mexer no analógico direito por este tempo (s), a câmera acompanha quem anda de lado (rad/s).
const LOOK_FOLLOW_AFTER := 0.9
const LOOK_FOLLOW_SPEED := 0.85
## R3: rapidez com que a câmera volta para trás do herói (1/s).
const LOOK_RESET_SPEED := 9.0

# Co-op
## Sofá: distância máxima entre jogadores da mesma tela (parede invisível).
## Mantém o grupo na tela e a região em volta dele carregada.
const COUCH_LEASH := 13.0
## Reserva: quem passar disso do companheiro da mesma tela (queda, empurrão) é teleportado.
const TETHER_DISTANCE := 16.0
const KILL_Y := -14.0
## Vida perdida a cada HAZARD_INTERVAL segundos encostado no fogo ou dentro do mar contaminado.
const FIRE_DAMAGE := 2.0
const SEA_DAMAGE := 2.0
const HAZARD_INTERVAL := 0.8
const STICK_DEADZONE := 0.24
## Analógico: já andando, só para abaixo disto; daqui para cima vale tudo (muito controle não chega a 1).
const STICK_STOP := 0.18
const STICK_FULL := 0.9
## Andar vira trote acima do primeiro e volta a andar abaixo do segundo.
const STICK_TROT_AT := 0.62
const STICK_WALK_AT := 0.5
## Soltando o analógico de uma vez, a mola passa do meio por este tempo (s): não conta como virada.
const STICK_BOUNCE_TIME := 0.09
## Câmera no analógico direito: zona morta e curva (maior = mais fino perto do centro).
const LOOK_DEADZONE := 0.14
const LOOK_CURVE := 1.7
## Mouse: o herói olha para o cursor enquanto o mouse foi mexido há menos que isso
## (ou com um botão do mouse apertado). Só no teclado, ele olha para onde anda.
const MOUSE_AIM_TIMEOUT := 3.0
## Analógico direito abaixo disso não mira.
const AIM_DEADZONE := 0.35
## Andando de costas mirando, a velocidade cai para esta fração (de lado fica no meio).
const BACKPEDAL_SPEED_FACTOR := 0.65

# Camadas de física (valor do bit)
const LAYER_WORLD := 1
const LAYER_PLAYERS := 2
const LAYER_ENEMIES := 4
## Só para a câmera achar o que tapa o herói (telhados, copas de árvore). Ninguém colide nela.
const LAYER_OCCLUDER := 8
## Telhados: sólidos para heróis, criaturas, tiros e a câmera atrás do herói, mas fora da
## navegação das criaturas (que só assa LAYER_WORLD) para ninguém achar caminho lá em cima.
const LAYER_ROOF := 16
## Tudo em que se esbarra: mundo + telhados.
const LAYER_SOLID := LAYER_WORLD | LAYER_ROOF
## Rampa invisível por cima dos degraus de uma escada (world/stairs.gd): só o corpo de quem anda encosta.
const LAYER_STAIRS := 32

# Combate do herói
const PLAYER_MAX_HP := 100.0
const MELEE_RADIUS := 2.0
const MELEE_ARC_DEG := 120.0
## Raio em que o golpe vira sozinho para o inimigo mais próximo (mira assistida).
const SOFT_AIM_RADIUS := 4.0
const ARROW_SPEED := 22.0
const ARROW_DAMAGE := 8.0
const ARROW_COOLDOWN := 0.45
const ARROW_RANGE := 20.0
const ARROW_AIM_CONE_DEG := 30.0
## Correção de mira quando o jogador está mirando de verdade (analógico direito / mouse).
const ARROW_AIM_ASSIST_DEG := 12.0
const HITSTOP_TIME := 0.06
## Segurando o ataque, o combo se repete sozinho; entre um combo completo e o próximo há esta pausa.
const MELEE_REPEAT_COOLDOWN := 0.25
const POTION_HEAL := 0.4
const POTION_COOLDOWN := 15.0

# Cair e reviver
const REVIVE_RADIUS := 1.8
const REVIVE_TIME := 2.0
const REVIVE_HP := 0.5
const WIPE_RESTART_TIME := 3.0

## Distância em que o time ganha a XP de uma criatura derrotada (todos ganham o mesmo).
const XP_SHARE_RADIUS := 35.0

## Criaturas (id -> nome no editor), para as regras de loot das fichas de item.
## O id é o "id" da criatura em Enemy.STATS.
const CREATURES := {
	"punk": "Saqueador",
	"atirador": "Pistoleiro",
	"atirador_rifle": "Atirador de rifle",
	"corrompido": "Corrompido",
	"androide": "Androide de segurança",
}

const PLAYER_COLORS: Array[Color] = [
	Color(0.25, 0.55, 1.0),
	Color(1.0, 0.35, 0.3),
	Color(0.35, 0.85, 0.4),
	Color(1.0, 0.8, 0.25),
]
