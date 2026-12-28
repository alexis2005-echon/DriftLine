class_name CargoBed
extends RefCounted
## Big Rework page 10: boxes loose in a pickup bed, with their own simple physics (no rigid bodies). Bed coordinates:
## x to the right, y forward, from the middle of the bed. Pure; step() allocates nothing. Numbers: data/cargo.json.

var pos := PackedVector2Array()
var vel := PackedVector2Array()
var lost := PackedByteArray()
var danger := 0.0          # 0..1: how close the fastest box is to going over the side
var _grip := PackedFloat32Array()
var _half := Vector2.ONE
var _cfg: Dictionary = {}


static func config() -> Dictionary:
	return JsonData.load_file("res://data/cargo.json")


func setup(cfg: Dictionary = {}) -> void:
	_cfg = config() if cfg.is_empty() else cfg
	var n := int(_cfg.boxes)
	pos.resize(n)
	vel.resize(n)
	lost.resize(n)
	_grip.resize(n)
	for i in n:
		pos[i] = Vector2(_cfg.place[i][0], _cfg.place[i][1])
		vel[i] = Vector2.ZERO
		lost[i] = 0
		_grip[i] = 1.0 + float(_cfg.spread) * (float((i * 5) % n) / maxf(n - 1, 1) - 0.5)
	_half = (Vector2(_cfg.bed[0], _cfg.bed[1]) - Vector2.ONE * float(_cfg.box)) * 0.5


func count() -> int:
	return pos.size()


func on_board() -> int:
	return lost.count(0)


## accel: the pickup's own acceleration in bed coordinates (m/s2); grip: what its tyres can hold here (m/s2).
## Returns how many boxes went over the side in this step.
func step(accel: Vector2, grip: float, dt: float) -> int:
	if accel.y > 0.0 and accel.y < float(_cfg.throttle_mps2):
		accel.y = 0.0   # that is only the gas: turning, braking and bumps move boxes, pulling away does not
	var push := -accel
	var fall := float(_cfg.fall_mps)
	var fell := 0
	danger = 0.0
	for i in pos.size():
		if lost[i] != 0:
			continue
		var hold := float(_cfg.hold_share) * grip * _grip[i]
		var v := vel[i]
		if v == Vector2.ZERO and push.length() <= hold:
			continue
		v = (v + push * dt).move_toward(Vector2.ZERO, hold * float(_cfg.slide_share) * dt)
		var p := pos[i] + v * dt
		var hit := 0.0
		if absf(p.x) > _half.x:
			hit = absf(v.x)
			p.x = signf(p.x) * _half.x
			v.x = -v.x * float(_cfg.bounce)
		if absf(p.y) > _half.y:
			hit = maxf(hit, absf(v.y))
			p.y = signf(p.y) * _half.y
			v.y = -v.y * float(_cfg.bounce)
		if v.length() < 0.05 and push.length() <= hold:
			v = Vector2.ZERO
		pos[i] = p
		vel[i] = v
		if hit >= fall:
			lost[i] = 1
			fell += 1
			danger = 1.0
		else:
			danger = maxf(danger, clampf(maxf(hit, v.length()) / fall, 0.0, 1.0))
	return fell
