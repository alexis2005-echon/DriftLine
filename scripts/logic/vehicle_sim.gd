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
var braking := false
var last_points := 0.0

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
	v_safe = INF
	update_roads()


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


func drive_player(p_steer: float, fire_boost: bool, dt: float) -> void:
	update_roads()
	compute_auto_brake()
	_step(p_steer, 0.0 if braking else 1.0, brake_decel, fire_boost, dt)


## AI brain: target speed from the AI driver; same brake law and same CarModel as the player.
func drive_ai(ai: AIDriver, other_gap_m: float, dt: float) -> void:
	update_roads()
	ai.drive(model, float(surface.get("mu", 1.0)), _g, other_gap_m, dt)
	var spd := model.speed()
	v_safe = ai.target_speed
	brake_decel = AutoBrake.brake_decel(spd, ai.target_speed, _k_b, _max_brake, false)
	braking = brake_decel > 0.0
	var fire := false
	if ai.want_boost:
		if ai.free_boost:
			boost.meter = 1.0
		fire = true
	_step(ai.steer, 0.0 if braking else 1.0, brake_decel, fire, dt)


func _step(p_steer: float, throttle: float, brake: float, fire_boost: bool, dt: float) -> void:
	steer = p_steer
	if fire_boost:
		boost.try_fire()
	model.step(steer, throttle, brake, boost.is_active(), surface, dt)
	last_points = scorer.tick(rad_to_deg(absf(model.beta)), model.speed(), model.drifting, dt)
	boost.add_points(last_points)
	boost.tick(dt)
