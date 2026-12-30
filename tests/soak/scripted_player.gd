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
const HB_MAX_S := 0.5          # the longest pull; the wheel and the throttle carry the slide on (CarModel hold_ok_s is 0.6)
const HB_REST_S := 0.15
const RELEASE_S := 0.45        # it lets go when the nose points where the road goes this long ahead
const RELEASE_DEG := 6.0
const BRAKE_SHARE := 0.8        # of the car's brake it counts on
const BRAKE_MARGIN_S := 0.3
const GRIP_SHARE := 0.85        # of the sideways grip the grip-only driver counts on

var show_off := false          # holds the handbrake and swings from side to side along the road, for points
var slow_to := 0.0             # m/s; drifts whenever it is faster than this (taxi pick-ups). 0 = never
var take_gutters := true      # off with loose cargo aboard: a careful driver leaves the gutter alone
var use_brake := false          # also uses the brake button (medal times): at real top speeds a long straight needs it
var grip_only := false          # never pulls the handbrake: brakes to what the tyres hold and steers round (needs use_brake)
var arrow := 0.0
var handbrake := false
var brake := false
var route: PathSamples
var idx := 0
var _wait := 0.0
var _side := 0.0
var _swing := 1.0
var _hb_held := 0.0     # seconds on the handbrake: a pull is cut short before the car oversteers
var _hb_rest := 0.0


func set_route(r: PathSamples, pos: Vector2, road_width: float, ai_cfg: Dictionary) -> void:
	route = r
	route.build_line(maxf(road_width * 0.5 - float(ai_cfg.line.line_margin_m), 0.0), int(ai_cfg.line.sweeps))
	idx = route.nearest_index(pos, -1)
	arrow = 0.0
	handbrake = false
	brake = false
	_wait = 0.0


## ENV-18: where across the road it holds for the gutter ahead; NAN = none, or too fast to take it.
func _gutter_lat(sim: VehicleSim) -> float:
	var set_ := sim.track.gutters
	if set_ == null or show_off or slow_to > 0.0 or not take_gutters:
		return NAN
	var g := GutterLine.next(route, set_, idx * route.ds, float(GutterFinder.config().ai.aim_m))
	if g.is_empty():
		return NAN
	var m := sim.model
	var hold := m.grip_lateral * float(sim.surface.get("mu", 1.0)) * m.grip_mult * m.steer_strength * m.handling
	return float(g.lat) if m.speed() * m.speed() * float(g.tight) <= hold else NAN


func drive(sim: VehicleSim, dt: float) -> void:
	idx = route.nearest_index(sim.model.pos, idx)
	if sim.gutter.active >= 0:   # hands off: the gutter steers
		arrow = 0.0
		handbrake = false
		brake = false
		sim.drive_player(arrow, handbrake, true, dt)
		return
	_wait -= dt
	if _wait <= 0.0:
		_wait += DECIDE_S
		_decide(sim.model, float(sim.surface.get("mu", 1.0)), _gutter_lat(sim))
		brake = use_brake and _too_fast(sim.model, float(sim.surface.get("mu", 1.0)))
	_hb_rest = maxf(_hb_rest - dt, 0.0)
	if handbrake and not show_off:
		_hb_held += dt
		if _hb_held > HB_MAX_S or _hb_rest > 0.0:
			handbrake = false
			_hb_rest = HB_REST_S if _hb_held > HB_MAX_S else _hb_rest
	else:
		_hb_held = 0.0
	sim.drive_player(arrow, handbrake, not brake, dt, brake)


## True when a bend ahead is inside the distance it takes to brake down to what a full slide can hold there.
func _too_fast(m: CarModel, mu: float) -> bool:
	var v := m.speed()
	var decel := maxf(m.brake_power * BRAKE_SHARE, 1.0)
	for j in ceili((v * v / (2.0 * decel) + v * BRAKE_MARGIN_S) / route.ds):
		var k := absf(route.line_kappas[route.wrap_i(idx + j)])
		if k < 0.0001:
			continue
		var most := m.drift_rate(mu) / k
		if grip_only:
			most = sqrt(m.grip_lateral * mu * m.grip_mult * m.steer_strength * m.handling * GRIP_SHARE / k)
		if v > most and (v * v - most * most) / (2.0 * decel) > j * route.ds - v * BRAKE_MARGIN_S:
			return true
	return false


func _decide(m: CarModel, mu: float, gutter: float = NAN) -> void:
	var v := m.speed()
	var travel := atan2(m.vel.x, -m.vel.y) if v > 2.0 else m.heading
	var ti := route.wrap_i(idx + ceili(maxf(v * LOOK_S, LOOK_MIN_M) / route.ds))
	var to := route.points[ti] + route.right_of(ti) * (route.line_offsets[ti] if is_nan(gutter) else gutter) - m.pos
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
	if not is_nan(gutter):   # the handbrake would take it out
		handbrake = false
	elif handbrake:
		var ahead := route.heading_of(route.wrap_i(idx + ceili(v * RELEASE_S / route.ds)))
		if _side == 0.0 or wrapf(ahead - m.heading, -PI, PI) * _side < deg_to_rad(RELEASE_DEG):
			handbrake = false
	if not handbrake and is_nan(gutter) and not grip_only:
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
