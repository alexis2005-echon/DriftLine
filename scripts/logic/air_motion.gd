class_name AirMotion
extends RefCounted
## The height of one car: on the ground it follows the road, and it takes off when the ground falls away faster than
## the car would fall. Used by VehicleSim (player, rivals, police) and, fed with recorded positions, by ghosts and
## replays, which store no height. Pure. Numbers: data/physics.json -> air.

const FOLLOW_MAX := 10.0   # m/s: a steeper step of the ground is not a climb rate to carry on with

var y := 0.0
var vz := 0.0
var airborne := false
var air_t := 0.0
var landed_s := 0.0        # > 0 only on the step that ends a flight: how long it was
var took_off := false      # true only on the step that starts one
var takeoff_pos := Vector2.ZERO
var rise := 0.0            # how much the ground went up in the last step (a wall face when large)

var _have := false
var _last := Vector2.ZERO

static var _cfg: Dictionary = {}


static func config() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JsonData.load_file("res://data/physics.json").air
	return _cfg


func reset() -> void:
	_have = false
	airborne = false
	vz = 0.0
	air_t = 0.0
	landed_s = 0.0
	took_off = false
	rise = 0.0


## `can_fly`: false on natural ground, where the car only ever follows (RaisedRoads.launches).
func step(ground: Callable, pos: Vector2, vel: Vector2, dt: float, can_fly := true) -> void:
	landed_s = 0.0
	took_off = false
	var cfg := config()
	var g := float(cfg.gravity_mps2)
	var h := float(ground.call(pos))
	_last = pos
	if not _have or dt <= 0.0:
		_have = true
		y = h
		vz = 0.0
		airborne = false
		rise = 0.0
		return
	if not airborne:
		rise = h - y
		if can_fly and h < y + vz * dt - 0.5 * g * dt * dt - 0.005:
			# the ground falls away; only a real gap a moment ahead counts, so bumps never do
			var t := float(cfg.lookahead_s)
			if y + vz * t - 0.5 * g * t * t > float(ground.call(pos + vel * t)) + float(cfg.gap_m):
				airborne = true
				took_off = true
				air_t = 0.0
				takeoff_pos = pos
		if not airborne:
			vz = clampf((h - y) / dt, -FOLLOW_MAX, FOLLOW_MAX)
			y = h
			return
	rise = 0.0
	air_t += dt
	y += vz * dt - 0.5 * g * dt * dt
	vz -= g * dt
	if y <= h:
		airborne = false
		landed_s = air_t
		y = h
		vz = clampf((float(ground.call(pos + vel * 0.05)) - h) / 0.05, -FOLLOW_MAX, FOLLOW_MAX)


## For a ghost or a recording: positions only. A jump of the position (a respawn, a seek) starts over.
func follow(ground: Callable, pos: Vector2, dt: float, raised: RaisedRoads = null) -> void:
	if not _have or dt <= 0.0 or pos.distance_to(_last) > maxf(200.0 * dt, 8.0):
		reset()
		step(ground, pos, Vector2.ZERO, 0.0)
		return
	var vel := (pos - _last) / dt
	step(ground, pos, vel, dt, raised != null and raised.launches(pos, vel))
