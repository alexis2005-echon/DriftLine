extends RefCounted
## SYS-03 a player with two thumbs for the soak test: only an arrow (-1, 0, 1) and the handbrake, decided ten times a
## second like a person would. No throttle, no brake. It follows the racing line, taps the arrows to hold a turn, and pulls
## the handbrake where a corner turns tighter than steering alone can.

const DECIDE_S := 0.1          # time between two decisions
const LOOK_S := 0.5            # how far ahead it aims
const LOOK_MIN_M := 9.0
const SCAN_M := 70.0           # how far ahead it reads the corners
const BAND := 0.15             # how far the wheel may be off before the thumb moves
const LEAD_S := 0.3            # the slide is started this long before the corner needs it
const SHED_MPS2 := 7.0         # speed a held handbrake is expected to take off
const RELEASE_S := 0.45        # it lets go when the nose points where the road goes this long ahead
const RELEASE_DEG := 6.0

var show_off := false          # holds the handbrake and swings from side to side along the road, for points
var slow_to := 0.0             # m/s; drifts whenever it is faster than this (taxi pick-ups). 0 = never
var arrow := 0.0
var handbrake := false
var route: PathSamples
var idx := 0
var _wait := 0.0
var _side := 0.0
var _swing := 1.0


func set_route(r: PathSamples, pos: Vector2, road_width: float, ai_cfg: Dictionary) -> void:
	route = r
	route.build_line(maxf(road_width * 0.5 - float(ai_cfg.line.line_margin_m), 0.0), int(ai_cfg.line.sweeps))
	idx = route.nearest_index(pos, -1)
	arrow = 0.0
	handbrake = false
	_wait = 0.0


func drive(sim: VehicleSim, dt: float) -> void:
	idx = route.nearest_index(sim.model.pos, idx)
	_wait -= dt
	if _wait <= 0.0:
		_wait += DECIDE_S
		_decide(sim.model, float(sim.surface.get("mu", 1.0)))
	sim.drive_player(arrow, handbrake, true, dt)


func _decide(m: CarModel, mu: float) -> void:
	var v := m.speed()
	var travel := atan2(m.vel.x, -m.vel.y) if v > 2.0 else m.heading
	var ti := route.wrap_i(idx + ceili(maxf(v * LOOK_S, LOOK_MIN_M) / route.ds))
	var to := route.points[ti] + route.right_of(ti) * route.line_offsets[ti] - m.pos
	var err := clampf(wrapf(atan2(to.x, -to.y) - travel, -PI, PI), -PI * 0.5, PI * 0.5)
	var turn := 2.0 * sin(err) / maxf(to.length(), 1.0) * maxf(v, 3.0)
	var grip := maxf(m.grip_rate(v, mu), 0.01)
	if (show_off or slow_to > 0.0 and v > slow_to) and v > m.handbrake_min + 2.0:
		handbrake = true
		_side = 0.0
		arrow = signf(err + deg_to_rad(4.0) * _swing)   # swings back once the road is a little to the other side
		if arrow != 0.0:
			_swing = arrow
		return
	var straight := false
	if handbrake:
		var ahead := route.heading_of(route.wrap_i(idx + ceili(v * RELEASE_S / route.ds)))
		if _side == 0.0 or wrapf(ahead - m.heading, -PI, PI) * _side < deg_to_rad(RELEASE_DEG):
			handbrake = false
	if not handbrake:
		for j in ceili(SCAN_M / route.ds):
			var k := route.line_kappas[route.wrap_i(idx + j)]
			var d := j * route.ds
			if absf(k) * v <= grip:
				continue
			var most := m.drift_rate(mu) / absf(k)   # the fastest a full slide can take this bend
			if d < v * LEAD_S and turn * k > 0.0:
				handbrake = true
				_side = signf(k)
				break
			if v > most and (v * v - most * most) / (2.0 * SHED_MPS2) > d:
				handbrake = true
				straight = true
				_side = 0.0
				break
	if straight:
		arrow = 0.0
		return
	var want := clampf(turn / grip, -1.0, 1.0)
	if handbrake:   # the slip that gives this turn, never to the other side
		want = _side * asin(clampf(turn * _side / m.drift_rate(mu), 0.0, 1.0) * sin(m.drift_rad)) / m.drift_rad
	if want > m.steer + BAND:
		arrow = 1.0 if want > 0.0 else 0.0
	elif want < m.steer - BAND:
		arrow = -1.0 if want < 0.0 else 0.0
	elif absf(want) < BAND:
		arrow = 0.0
