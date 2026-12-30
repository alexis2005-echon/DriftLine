class_name PursuitBreakerRules
extends RefCounted
## Pure rules for collapsible roadside Pursuit Breakers (e.g., high-visibility scaffolding/gantries).
## Placed off the normal racing line on open straights; collapsing them immobilizes caught police
## and leaves solid debris that trailing units must stop for or steer around.

const TRIGGER_RADIUS_M := 2.8
const MIN_TRIGGER_SPEED_MPS := 10.0
const COLLAPSE_CATCH_M := 24.0
const COLLAPSE_WINDOW_S := 1.5
const DEBRIS_LIFE_S := 14.0
const DEBRIS_RADIUS_M := 2.4
const MIN_SPACING_M := 320.0
const MAX_PER_MAP := 5


## Selects 3-5 well-spaced roadside spots per map, strictly clear of the normal racing line.
static func place_spots(path: PathSamples, road_width: float, is_blocked: Callable = Callable()) -> Array[Dictionary]:
	var raw := PoliceRules.spots(path, is_blocked)
	var out: Array[Dictionary] = []
	var last_s := -INF
	var side_i := 0
	for s in raw:
		if out.size() >= MAX_PER_MAP:
			break
		if s - last_s < MIN_SPACING_M:
			continue
		last_s = s
		var side := 1 if side_i % 2 == 0 else -1
		side_i += 1
		var idx := path.index_at_s(s)
		var center := path.points[idx]
		var fwd := path.tangents[idx]
		var right := path.right_of(idx)
		var half := road_width * 0.5
		# Support leg sits on the outer shoulder, clear of the normal racing line
		var post_pos := center + right * (side * (half + 1.35))
		var collapse_center := center + right * (side * (half * 0.35))
		out.append({
			"s": s,
			"pos": post_pos,
			"center": center,
			"dir": fwd,
			"right": right,
			"side": side,
			"collapse_center": collapse_center,
			"collapse_radius": maxf(half * 0.65, 4.5),
			"clear_lat": -side * (half * 0.55),
			"triggered": false,
			"collapse_t": 0.0,
			"clear_t": 0.0,
		})
	return out


## True when a moving car hits the roadside trigger support leg fast enough to collapse it.
static func check_trigger(breaker: Dictionary, car_pos: Vector2, car_speed_mps: float) -> bool:
	if bool(breaker.get("triggered", false)) or car_speed_mps < MIN_TRIGGER_SPEED_MPS:
		return false
	var bp := breaker.pos as Vector2
	return car_pos.distance_squared_to(bp) <= TRIGGER_RADIUS_M * TRIGGER_RADIUS_M


## Returns indices of police cars caught in the collapsing structure footprint.
static func caught_police_indices(breaker: Dictionary, police_positions: Array, police_active: Array) -> Array[int]:
	var hits: Array[int] = []
	var c := breaker.center as Vector2
	var fwd := breaker.dir as Vector2
	for i in police_positions.size():
		if i < police_active.size() and not bool(police_active[i]):
			continue
		var p := police_positions[i] as Vector2
		var d := p - c
		var along := d.dot(fwd)
		# Catches units behind/under the collapsing scaffold span
		if along >= -COLLAPSE_CATCH_M and along <= 8.0 and absf(d.dot(breaker.right as Vector2)) <= float(breaker.collapse_radius) + 4.0:
			hits.append(i)
	return hits


## Distance/normal test against active collapsed debris pile. Returns empty {} when clear.
static func debris_hit(breaker: Dictionary, car_pos: Vector2, car_radius: float = 1.05) -> Dictionary:
	if not bool(breaker.get("triggered", false)) or float(breaker.get("clear_t", 0.0)) >= DEBRIS_LIFE_S:
		return {}
	var cc := breaker.collapse_center as Vector2
	var r := DEBRIS_RADIUS_M + car_radius
	var d := car_pos - cc
	var dist2 := d.length_squared()
	if dist2 >= r * r:
		return {}
	var dist := sqrt(maxf(dist2, 0.0001))
	return {"normal": d / dist, "push": r - dist + 0.05}
