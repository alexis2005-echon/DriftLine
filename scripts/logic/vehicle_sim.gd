class_name VehicleSim
extends RefCounted
## One car's simulation without any nodes: CarModel + drift scoring + boost + road/surface
## query + auto-brake. Used by CarController (visual) and by the headless AI soak test.
## The per-tick path allocates nothing (floats, ints, Vector2 values, cached dictionaries).

var model := CarModel.new()
var scorer := DriftScorer.new()
var boost := BoostMeter.new()
var track: Track

var main_idx := 0          # nearest sample on the main path (race progress)
var main_lat := 0.0
var road_i := 0            # nearest road (main or alley) and sample on it
var road_idx := 0
var surface_name := "asphalt"
var surface: Dictionary = {}
var steer := 0.0
var v_safe := INF
var brake_decel := 0.0
var braking := false       # brake lights: the handbrake, or a rival on the brakes
var handbrake := false
var last_points := 0.0

var wall_graze := false       # the last "hit" was a graze (slide along the wall): smaller shake
var wall_event := ""         # "hit" (wall) | "bump" (car) set by the last tick; consume_wall_event() clears it
var wall_hits := 0
var car_bumps := 0
var respawns := 0
var respawn_reason := ""     # set when the car should be put back on the road (the player waits for a fade)
var auto_respawn := false    # AI cars respawn at once
var racing := true           # false during the countdown / after the finish: no stuck timer

var road_lat := 0.0          # distance to the nearest road (m)
var _walls: Dictionary = {}
var _free_pos := Vector2.ZERO
var _since_hit := 99.0
var _graze_cd := 0.0
var _bump_cd := 0.0
var _slow_t := 0.0
var _hints := PackedInt32Array()
var _surfaces: Dictionary = {}
var _g := 9.81
var _look_s := 1.5
var _min_look := 12.0
var _allowance := 0.15
var _k_b := 3.0
var _max_brake := 18.0
var _straight_kappa := 0.002


func configure(car: CarStats, physics: Dictionary, surfaces: Dictionary) -> void:
	_surfaces = surfaces
	model.configure(car, physics)
	scorer.configure(physics.get("scoring", {}))
	boost.configure(physics.get("boost", {}))
	boost.points_for_full /= maxf(float(car.physics_values(physics).boost_fill), 0.1)
	boost.turbo_tier = car.turbo_tier
	_walls = physics.get("walls", {})
	var ab: Dictionary = physics.get("autobrake", {})
	_g = float(physics.get("accel", {}).get("g", 9.81))
	_look_s = float(ab.get("look_ahead_s", 1.5))
	_min_look = float(ab.get("min_look_m", 12.0))
	_allowance = float(ab.get("drift_allowance", 0.15))
	_k_b = float(ab.get("k_b", 3.0))
	_max_brake = float(ab.get("max_brake_mps2", 18.0))
	_straight_kappa = float(ab.get("straight_kappa", 0.002))
	if surface.is_empty():
		surface = Surface.lookup(_surfaces, "asphalt")


func attach(p_track: Track) -> void:
	track = p_track
	_hints.resize(track.roads.size())


func place(pos: Vector2, heading: float) -> void:
	model.reset(pos, heading)
	scorer.reset()
	boost.reset()
	for i in _hints.size():
		_hints[i] = -1
	steer = 0.0
	brake_decel = 0.0
	braking = false
	handbrake = false
	v_safe = INF
	wall_event = ""
	respawn_reason = ""
	_since_hit = 99.0
	_graze_cd = 0.0
	_bump_cd = 0.0
	_slow_t = 0.0
	update_roads()
	_free_pos = model.pos


## Finds the nearest road sample on every road near the car; sets surface and main progress index.
func update_roads() -> void:
	var p := model.pos
	var hw := track.road_width * 0.5
	var best_lat := INF
	for r in track.roads.size():
		var path: PathSamples = track.roads[r]
		if r > 0 and not path.near_bounds(p, hw + 30.0):
			_hints[r] = -1
			continue
		var idx := path.nearest_index(p, _hints[r])
		_hints[r] = idx
		var lat := path.lateral_distance(p, idx)
		if r == 0:
			main_idx = idx
			main_lat = lat
		if lat < best_lat:
			best_lat = lat
			road_i = r
			road_idx = idx
	if best_lat > hw:   # MAP-09: junction corners, side roads up to their barrier, parking lots and exit roads are road too
		best_lat = track.paved_lat(p, best_lat)
	road_lat = best_lat
	surface_name = track.road_surface if best_lat <= hw else "dirt"
	surface = Surface.lookup(_surfaces, surface_name)


## Player brain: auto-brake from look-ahead curvature on the nearest road (GDM-04).
func compute_auto_brake() -> void:
	var path: PathSamples = track.roads[road_i]
	var spd := model.speed()
	var look := maxf(spd * _look_s, _min_look)
	var dir := 1
	if spd > 2.0 and model.vel.dot(path.tangents[road_idx]) < 0.0:
		dir = -1
	var kappa := path.max_abs_curvature_ahead(road_idx, look, dir)
	v_safe = AutoBrake.v_safe(kappa, float(surface.get("mu", 1.0)), _allowance, _g, _straight_kappa)
	brake_decel = AutoBrake.brake_decel(spd, v_safe, _k_b, _max_brake, boost.is_active())
	braking = brake_decel > 0.0


func drive_player(p_steer: float, p_handbrake: bool, fire_boost: bool, dt: float) -> void:
	update_roads()
	compute_auto_brake()
	_step(p_steer, p_handbrake, 0.0 if braking else 1.0, brake_decel, fire_boost, dt)


## AI brain: target speed from the AI driver; same brake law and same CarModel as the player.
func drive_ai(ai: AIDriver, other_gap_m: float, dt: float) -> void:
	update_roads()
	ai.drive(model, float(surface.get("mu", 1.0)), _g, other_gap_m, dt)
	var spd := model.speed()
	if _wall_ahead(spd):
		ai.target_speed = minf(ai.target_speed, spd * float(_walls.ai_lookahead.speed_mult))   # brake before a cliff / guardrail
	v_safe = ai.target_speed
	brake_decel = AutoBrake.brake_decel(spd, ai.target_speed, _k_b, _max_brake, false)
	braking = brake_decel > 0.0
	var fire := false
	if ai.want_boost:
		if ai.free_boost:   # Pursuit suspects carry a granted turbo
			boost.turbo_tier = maxi(boost.turbo_tier, 1)
			boost.meter = 1.0
		fire = true
	_step(ai.steer, false, 0.0 if braking or ai.coast else 1.0, brake_decel, fire, dt)


## True when the car, going straight on for ai_lookahead.seconds, would end up inside a wall.
func _wall_ahead(spd: float) -> bool:
	if _walls.is_empty() or track.terrain == null or spd < 8.0:
		return false
	var p := model.pos + model.vel * float(_walls.ai_lookahead.seconds)
	var path: PathSamples = track.roads[road_i]
	var idx := path.nearest_index(p, road_idx)
	var edge_ok := path.closed or (idx > 0 and idx < path.count - 1)
	return track.wall_at(p, path.lateral_distance(p, idx), edge_ok)


func _step(p_steer: float, p_handbrake: bool, throttle: float, brake: float, fire_boost: bool, dt: float) -> void:
	handbrake = p_handbrake
	braking = p_handbrake or brake > 0.0
	_since_hit += dt
	_graze_cd -= dt
	_bump_cd -= dt
	if not _walls.is_empty():
		throttle *= Walls.throttle_ramp(_since_hit, _walls)   # GDM-02: 0 -> 100% over 0.4 s after a wall hit
	if fire_boost:
		boost.try_fire()
	model.step(p_steer, p_handbrake, throttle, brake, boost.is_active(), surface, dt)
	steer = model.steer
	_wall_pass()
	_respawn_check(dt)
	last_points = scorer.tick(rad_to_deg(absf(model.beta)), model.speed(), model.drifting, dt)
	boost.add_points(last_points)
	boost.tick(dt)


func consume_wall_event() -> String:
	var e := wall_event
	wall_event = ""
	return e


## Wall contact (cliff, shore, building, guardrail). Every contact is a slowdown penalty: a graze slides along the wall
## and loses graze.speed_loss once per graze.cooldown_s, a head-on hit bounces and loses speed_loss. Both break the
## drift chain and cut the throttle for throttle_ramp_s.
func _wall_pass() -> void:
	if _walls.is_empty() or track.terrain == null:
		_free_pos = model.pos
		return
	var path: PathSamples = track.roads[road_i]
	var edge_ok := path.closed or (road_idx > 0 and road_idx < path.count - 1)
	if not track.wall_at(model.pos, road_lat, edge_ok):
		_free_pos = model.pos
		return
	var road_pt := path.points[road_idx]
	var n := track.wall_normal(model.pos, road_pt, road_lat, edge_ok)
	var r := Walls.resolve(model.vel, n, model.drifting, _walls)
	# road_lat was measured before this tick's move, so a fast car can leave its "free" spot just past a guardrail (and
	# one grid slot touches a wall). Such a spot would pin it for good: walk the spot back towards the road instead.
	if track.wall_at(_free_pos, road_lat, edge_ok):
		_free_pos += n * 0.1
	model.pos = _free_pos + n * 0.1          # back out of the wall
	if r.kind == "none":
		return
	if r.graze and _graze_cd > 0.0:
		model.vel -= minf(model.vel.dot(n), 0.0) * n   # still scraping: keep sliding, no second penalty yet
		return
	model.vel = r.vel
	if r.graze:
		_graze_cd = float(_walls.graze.get("cooldown_s", 0.6))
	_since_hit = 0.0
	wall_hits += 1
	wall_event = "hit"
	wall_graze = r.graze
	scorer.on_wall_hit()


## Car-to-car contact (CarCollision). `impulse` = velocity change for this car, `speed_loss` = fraction of speed lost.
func apply_bump(impulse: Vector2, speed_loss: float, cooldown_s: float) -> void:
	if _bump_cd > 0.0:
		return
	_bump_cd = cooldown_s
	model.vel = model.vel * (1.0 - speed_loss) + impulse
	car_bumps += 1
	wall_event = "bump"
	scorer.on_wall_hit()


func _respawn_check(dt: float) -> void:
	if _walls.is_empty() or not racing:
		_slow_t = 0.0
		return
	var rc: Dictionary = _walls.respawn
	_slow_t = _slow_t + dt if model.speed() < float(rc.slow_speed_mps) else 0.0
	var in_water := track.terrain != null and not track.on_deck(model.pos) and track.terrain.is_water(model.pos.x, model.pos.y) and road_lat > track.road_width * 0.5 + 1.0
	var why := Respawn.reason(road_lat, in_water, false, _slow_t, rc)
	if why == "":
		return
	respawn_reason = why
	if auto_respawn:
		respawn_to_road()


## Puts the car on the nearest road point facing forward and counts the respawn.
func respawn_to_road() -> void:
	var path: PathSamples = track.roads[road_i]
	var pose := Respawn.pose_on_path(path, road_idx, model.heading, road_i == 0)
	model.reset(pose.pos, pose.heading)
	scorer.break_chain()
	respawns += 1
	respawn_reason = ""
	_slow_t = 0.0
	_since_hit = 0.0
	_free_pos = model.pos
	update_roads()
