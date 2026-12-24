extends "res://tools/bench/bench.gd"
## A mochila nas costas do herói em jogo: parado, andando, correndo e mirando, com a câmera de trás e a
## de cima. Diz quanto o tronco e a mochila giram em relação ao herói (graus; + = para a esquerda dele)
## e quanto o meio dela sai do meio do corpo (cm). Foto em user://bench_<tag>.png.
## Opções: bolsa=backpack arma=rifle_de_caca roupa=leather_vest cam=behind|iso

const MOMENTS := [["parado", 90], ["andando", 60], ["correndo", 60], ["mirando", 50]]

var _sums := {}
var _index := 0
var _since := 0
var _aiming := false


func _ready() -> void:
	super()
	for slot_id: Array in [["bag", options.get("bolsa", "backpack")], ["chest", options.get("roupa", "")], ["head", options.get("chapeu", "")]]:
		if slot_id[1] != "":
			hero.inventory.equipment[slot_id[0]] = {"id": slot_id[1], "uid": 991 + slot_id[0].length(), "power": 1, "rarity": "common"}
	hero.inventory.changed.emit()


func step() -> void:
	if _index >= MOMENTS.size():
		for title: String in _sums:
			var s: Array = _sums[title]
			print("COSTAS %s: peito %.1f graus (de %.1f a %.1f), meio da mochila %.1f cm fora" % [title, s[0] / s[4], s[1], s[2], s[3] / s[4]])
		mouse(false)
		finish()
		return
	_since += 1
	var title: String = MOMENTS[_index][0]
	key(KEY_W, title in ["andando", "correndo"])
	key(KEY_SHIFT, title == "correndo")
	mouse(title == "mirando")
	if _since == int(MOMENTS[_index][1]) - 1:
		shoot()
	if _since >= int(MOMENTS[_index][1]):
		_since = 0
		_index += 1


func mouse(down: bool) -> void:
	if _aiming == down:
		return
	_aiming = down
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = down
	Input.parse_input_event(event)


func sample() -> void:
	if _index >= MOMENTS.size() or _since < 30:
		return
	var pack: Node3D = null
	for piece: Node3D in skeleton.find_children("Mochila*", "BoneAttachment3D", false, false):
		if not piece.is_queued_for_deletion():
			pack = piece
	if pack == null:
		return
	var facing: Basis = (skeleton.global_transform.basis).orthonormalized()
	var line := facing.inverse() * (bone("UpperArm.L").origin - bone("UpperArm.R").origin)
	var yaw := rad_to_deg(atan2(-line.z, line.x))
	var middle := facing.inverse() * ((pack.get_child(0) as Node3D).global_position - (bone("Hips").origin + bone("Neck").origin) / 2.0)
	var title: String = MOMENTS[_index][0]
	if not _sums.has(title):
		_sums[title] = [0.0, yaw, yaw, 0.0, 0]
	var s: Array = _sums[title]
	s[0] += yaw
	s[1] = minf(s[1], yaw)
	s[2] = maxf(s[2], yaw)
	s[3] += middle.x * 100.0
	s[4] += 1
