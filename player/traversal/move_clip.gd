extends RefCounted
## Medidas de uma captura de travessia para um corpo: a cada quadro, o caminho do corpo (root_path
## que o importador tirou do clipe) e onde ficam palmas e pés na pose parada no lugar, tudo no
## espaço do herói (joelhos, bacia e cabeça também, para não atravessarem a parede; x = lado, y = cima, z = frente; m; origem nos pés do herói no começo).
## Calculado uma vez por captura e corpo (cache); o MoveRunner usa para dobrar o caminho até a
## borda real. Carregada pelo caminho (sem class_name).

const ClipPose := preload("res://characters/clip_pose.gd")
const MoveClip := preload("res://player/traversal/move_clip.gd")

var fps := 30.0
var length := 0.0
## Deslocamento do corpo desde o quadro 0.
var path := PackedVector3Array()
## Pose parada no lugar (sem o caminho), relativa aos pés do herói.
var palm_l := PackedVector3Array()
var palm_r := PackedVector3Array()
var foot_l := PackedVector3Array()
var foot_r := PackedVector3Array()
var knee_l := PackedVector3Array()
var knee_r := PackedVector3Array()
var hips := PackedVector3Array()
var head := PackedVector3Array()

static var _cache := {}


## Medidas da captura `animation` no corpo `skeleton`; `to_hero` leva do espaço do esqueleto ao
## do herói (sem a posição dele). Captura sem root_path conta como parada no lugar.
static func of(animation: Animation, skeleton: Skeleton3D, to_hero: Transform3D) -> MoveClip:
	var key := "%d:%d" % [animation.get_instance_id(), skeleton.get_instance_id()]
	if _cache.has(key):
		return _cache[key]
	var made := MoveClip.new()
	made._measure(animation, skeleton, to_hero)
	_cache[key] = made
	return made


func _measure(animation: Animation, skeleton: Skeleton3D, to_hero: Transform3D) -> void:
	var raw: PackedVector3Array = animation.get_meta("root_path", PackedVector3Array())
	if raw.is_empty():
		# Captura já parada no lugar: o caminho quem dá é o movimento (mão presa na quina).
		raw.resize(int(animation.length * fps) + 1)
	fps = float(animation.get_meta("root_motion_fps", 30.0))
	length = animation.length
	for frame in raw.size():
		var t := minf(frame / fps, length)
		path.append(to_hero.basis * raw[frame])
		var pose := ClipPose.globals_at(skeleton, animation, t)
		palm_l.append(to_hero * ClipPose.palm(skeleton, pose, "L"))
		palm_r.append(to_hero * ClipPose.palm(skeleton, pose, "R"))
		foot_l.append(to_hero * ClipPose.bone(skeleton, pose, "Foot.L"))
		foot_r.append(to_hero * ClipPose.bone(skeleton, pose, "Foot.R"))
		knee_l.append(to_hero * ClipPose.bone(skeleton, pose, "LowerLeg.L"))
		knee_r.append(to_hero * ClipPose.bone(skeleton, pose, "LowerLeg.R"))
		hips.append(to_hero * ClipPose.bone(skeleton, pose, "Body"))
		head.append(to_hero * ClipPose.bone(skeleton, pose, "Head"))


func valid() -> bool:
	return length > 0.0


## Valor da série `series` no instante `time` (s do clipe), interpolado.
func at(series: PackedVector3Array, time: float) -> Vector3:
	var f := clampf(time, 0.0, length) * fps
	var i := mini(int(f), series.size() - 1)
	return series[i].lerp(series[mini(i + 1, series.size() - 1)], f - i)


## Meio das palmas, no espaço do herói com o caminho (onde a mão está no mundo da captura).
func hands(time: float) -> Vector3:
	return at(path, time) + (at(palm_l, time) + at(palm_r, time)) * 0.5


## Pé mais baixo, parado no lugar (relativo aos pés do herói): no fim de uma subida agachada ele
## fica acima dos pés do herói, e isso vira a folga que some quando ele levanta.
func low_foot(time: float) -> Vector3:
	var l := at(foot_l, time)
	var r := at(foot_r, time)
	return l if l.y < r.y else r
