class_name StepDown
extends RefCounted
## Automatic step-down of a race (REWORK Part 2). Pure logic: feed it real frame times, apply what it says.
## Twice a second it looks at the frame rate. Late: one step more. Smooth for restore_s: one step back.
## Order: 1 lower the 3D scale (several small steps), 2 halve effects, 3 shorter far scenery (several small steps, so
## nothing jumps), 4 grass, glow and extra lights off and the mirror at half rate. It never touches anything solid and never changes handling. Numbers: data/settings.json "step_down".

const EFFECTS := 2
const SCENERY := 3
const EXTRAS := 4

var level := 0         # 0 = the preset as it is
var scale := 1.0       # 3D resolution scale to apply
var far := 1.0         # share of the preset's scenery distance to apply
var preset := 1.0
var cap := 60

var _c := {}
var _t := 0.0
var _frames := 0
var _good_s := 0.0
var _stuck_s := 0.0
var _offered := false


func _init(rules: Dictionary, preset_scale: float, fps_cap: int) -> void:
	_c = rules
	preset = preset_scale
	scale = preset_scale
	cap = fps_cap


## Loading, pause, photo mode, cutscenes: what was measured so far does not count.
func rest() -> void:
	_t = 0.0
	_frames = 0
	_good_s = 0.0
	_stuck_s = 0.0


## One drawn frame of dt real seconds. True when `level` or `scale` changed.
func tick(dt: float) -> bool:
	_t += dt
	_frames += 1
	if _t < float(_c.window_s):
		return false
	var fps := _frames / _t
	var span := _t
	_t = 0.0
	_frames = 0
	if fps < cap * float(_c.late):
		_good_s = 0.0
		if _down():
			_stuck_s = 0.0
			return true
		_stuck_s += span
		return false
	_stuck_s = 0.0
	_good_s = _good_s + span if fps >= cap * float(_c.smooth) else 0.0
	if _good_s < float(_c.restore_s):
		return false
	_good_s = 0.0
	return _up()


## True once: every step is applied and the game still cannot hold near 60. The player is asked, never switched.
func wants_30() -> bool:
	if _offered or cap <= 30 or _stuck_s < float(_c.offer_s):
		return false
	_offered = true
	return true


func _floor() -> float:
	return minf(float(_c.min_scale), preset)


func _down() -> bool:
	if level <= 1 and scale > _floor() + 0.001:
		level = 1
		scale = maxf(scale - float(_c.scale_step), _floor())
		return true
	if level < EFFECTS:
		level = EFFECTS
		return true
	var shortest := float(_c.get("far_mult", 0.7))
	if level < EXTRAS and far > shortest + 0.001:
		level = SCENERY
		far = maxf(far - float(_c.get("far_step", 0.05)), shortest)
		return true
	if level < EXTRAS:
		level = EXTRAS
		return true
	return false


func _up() -> bool:
	if level == SCENERY:
		far = minf(far + float(_c.get("far_step", 0.05)), 1.0)
		if far >= 0.999:
			far = 1.0
			level = EFFECTS
		return true
	if level >= EFFECTS:
		level -= 1
		if level == 1 and scale >= preset - 0.001:
			level = 0
		return true
	if scale < preset - 0.001:
		scale = minf(scale + float(_c.scale_step), preset)
		level = 0 if scale >= preset - 0.001 else 1
		return true
	level = 0
	return false
