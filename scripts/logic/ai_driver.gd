class_name AIDriver
extends RefCounted
## SYS-03 AI driver. Follows a route (racing line), takes a target speed from look-ahead
## curvature, scaled by tier skill; occasional mistakes; optional rubber-banding; flee mode
## for Pursuit suspects (shortcut routes, one boost per cooldown). Steering output is fed to
## the same CarModel as the player, so slides/drifts use the player's physics.

var route: PathSamples
var routes: Array[PathSamples] = []   # variants a flee driver may pick at each lap start
var idx := 0
var steer := 0.0
var target_speed := 0.0
var want_boost := false
var free_boost := false               # suspects: boost is granted, not earned

# skill (tier)
var speed_scale := 0.85
var mistake_per_s := 0.03
var mistake_len_s := 0.5
var mistake_speed_mult := 1.25
# driving
var steer_gain := 1.2
var look_min := 10.0
var look_max := 30.0
var look_speed_s := 0.6
var brake_look_s := 1.5
var min_brake_look := 12.0
var allowance := 0.25
var straight_kappa := 0.002
var drift_kappa := 0.03
var drift_push := 0.5
var drift_min_speed := 16.0
var top_speed := 27.0
# rubber band
var rubber_enabled := true
var rubber_range := 80.0
var rubber_effect := 0.08
# flee
var flee := false
var shortcut_chance := 0.6
var boost_cooldown_s := 45.0
var boost_trigger_m := 35.0
var flee_speed_bonus := 0.0

# racing (rivals only; suspects, traffic and the bot stay on the centreline)
var racer := false
var lat_limit := 5.5             # furthest a racer's target may be from the centre
var line_sweeps := 40

# personality (racers); the defaults change nothing
var archetype := ""
var lane_bias := 0.0             # preferred place beside the racing line (m, + = right)
var corner_speed := 1.0
var aggression := 0.5
var consistency := 0.75
var kick_lead := 14.0
var kick_s := 0.35

var rng := RandomNumberGenerator.new()
var laps := 0
var _mistake_left := 0.0
var _boost_cd := 0.0
var _prev_idx := 0
var _edge_margin := 1.5
var _racer_cfg: Dictionary = {}
var _personality: Dictionary = {}
var _kick_left := 0.0
var _kick_cd := 0.0
var _kick_dir := 0.0


func configure(ai_cfg: Dictionary, tier: String, seed_value: int, p_top_speed: float) -> void:
	var skill: Dictionary = ai_cfg.get("tiers", {}).get(tier, {})
	var variance := float(ai_cfg.get("skill_variance", 0.0))
	rng.seed = seed_value
	speed_scale = float(skill.get("speed_scale", speed_scale)) + rng.randf_range(-variance, variance)
	mistake_per_s = float(skill.get("mistake_per_s", mistake_per_s))
	mistake_len_s = float(skill.get("mistake_len_s", mistake_len_s))
	mistake_speed_mult = float(skill.get("mistake_speed_mult", mistake_speed_mult))
	var d: Dictionary = ai_cfg.get("driving", {})
	steer_gain = float(d.get("steer_gain", steer_gain))
	look_min = float(d.get("look_min_m", look_min))
	look_max = float(d.get("look_max_m", look_max))
	look_speed_s = float(d.get("look_speed_s", look_speed_s))
	brake_look_s = float(d.get("brake_look_s", brake_look_s))
	min_brake_look = float(d.get("min_brake_look_m", min_brake_look))
	allowance = float(d.get("allowance", allowance))
	straight_kappa = float(d.get("straight_kappa", straight_kappa))
	drift_kappa = float(d.get("drift_kappa", drift_kappa))
	drift_push = float(d.get("drift_push", drift_push))
	drift_min_speed = float(d.get("drift_min_speed", drift_min_speed))
	var rb: Dictionary = ai_cfg.get("rubber_band", {})
	rubber_enabled = bool(rb.get("enabled", rubber_enabled))
	rubber_range = float(rb.get("range_m", rubber_range))
	rubber_effect = float(rb.get("max_effect", rubber_effect))
	var f: Dictionary = ai_cfg.get("flee", {})
	shortcut_chance = float(f.get("shortcut_chance", shortcut_chance))
	boost_cooldown_s = float(f.get("boost_cooldown_s", boost_cooldown_s))
	boost_trigger_m = float(f.get("boost_trigger_m", boost_trigger_m))
	flee_speed_bonus = float(f.get("speed_bonus", flee_speed_bonus))
	var ln: Dictionary = ai_cfg.get("line", {})
	_edge_margin = float(ln.get("edge_margin_m", _edge_margin))
	line_sweeps = int(ln.get("sweeps", line_sweeps))
	_racer_cfg = ai_cfg.get("racer", {})
	_personality = ai_cfg.get("personality", {})
	top_speed = p_top_speed


## Turns this driver into a racing rival on a road of this width: it follows the racing line. Call before set_route.
func race_on(road_width: float) -> void:
	racer = true
	lat_limit = maxf(road_width * 0.5 - _edge_margin, 0.0)
	steer_gain = float(_racer_cfg.get("steer_gain", steer_gain))   # a tighter hold on the line than the centre follower
	look_speed_s = float(_racer_cfg.get("look_speed_s", look_speed_s))
	drift_kappa = float(_racer_cfg.get("drift_kappa", drift_kappa))
	drift_push = float(_racer_cfg.get("drift_push", drift_push))


## The archetype names in the order this race deals them: grid slot i gets deck[i % size], so two rivals never share
## one while there are fewer rivals than archetypes.
static func deck(names: Array, race_seed: int) -> Array:
	var out := names.duplicate()
	out.sort()
	var shuffle := RandomNumberGenerator.new()
	shuffle.seed = race_seed
	for i in range(out.size() - 1, 0, -1):
		var j := shuffle.randi() % (i + 1)
		var keep: Variant = out[i]
		out[i] = out[j]
		out[j] = keep
	return out


## Seeded traits for the rival in this grid slot (0..). Call after configure and race_on.
func set_personality(race_seed: int, slot: int) -> void:
	var types: Dictionary = _personality.get("archetypes", {})
	if types.is_empty():
		return
	var names := deck(types.keys(), race_seed)
	archetype = str(names[slot % names.size()])
	var a: Dictionary = types[archetype]
	var jitter := float(_personality.get("jitter", 0.1))
	var vary := func() -> float: return 1.0 + rng.randf_range(-jitter, jitter)
	lane_bias = float(a.lane_bias_m) * rng.randf_range(0.4, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	brake_look_s *= float(a.brake_look) * vary.call()
	corner_speed = lerpf(1.0, float(a.corner_speed), vary.call())
	aggression = clampf(float(a.aggression) * vary.call(), 0.0, 1.0)
	consistency = clampf(float(a.consistency) * vary.call(), 0.0, 1.0)
	mistake_per_s *= lerpf(2.0, 0.6, consistency)
	drift_kappa *= float(a.drift_kappa) * vary.call()
	kick_lead = float(a.kick_lead_m) * vary.call()
	kick_s = float(a.kick_s) * vary.call()


func set_route(r: PathSamples, pos: Vector2) -> void:
	route = r
	if racer:
		route.build_line(lat_limit, line_sweeps)
	idx = route.nearest_index(pos, -1)
	_prev_idx = idx


## Pure helper: min(v_safe, top) * skill scale.
static func target_speed_for(kappa: float, mu: float, allowance_v: float, top: float, scale: float, g: float = 9.81, straight_k: float = 0.002) -> float:
	return minf(AutoBrake.v_safe(kappa, mu, allowance_v, g, straight_k), top) * scale


## Pure helper: speed multiplier from the gap to the player (+ = this car is ahead).
static func rubber_mult(gap_m: float, range_m: float, effect: float) -> float:
	return 1.0 - clampf(gap_m / maxf(range_m, 1.0), -1.0, 1.0) * effect


## other_gap_m: for rivals, own progress minus player progress; for suspects, distance to the police.
func drive(model: CarModel, mu: float, g: float, other_gap_m: float, dt: float) -> void:
	idx = route.nearest_index(model.pos, idx)
	# Suspects pick a (possibly shortcut) route variant each time they pass the start.
	if flee and routes.size() > 1 and _prev_idx > route.count * 0.9 and idx < route.count * 0.1:
		laps += 1
		var pick := 0
		if rng.randf() < shortcut_chance:
			pick = 1 + rng.randi() % (routes.size() - 1)
		route = routes[pick]
		idx = route.nearest_index(model.pos, -1)
	_prev_idx = idx

	var spd := model.speed()
	var ld := clampf(spd * look_speed_s, look_min, look_max)
	var ti := route.wrap_i(idx + ceili(ld / route.ds))
	var goal := route.points[ti]
	var ks := PackedFloat32Array()   # empty = the centreline's curvature
	if racer:
		goal += route.right_of(ti) * clampf(route.line_offsets[ti] + lane_bias, -lat_limit, lat_limit)
		ks = route.line_kappas
	var to := goal - model.pos
	var err := wrapf(atan2(to.x, -to.y) - model.heading, -PI, PI)
	var look := maxf(spd * brake_look_s, min_brake_look)
	var peak := route.peak_curvature_ahead(idx, look, 1, ks)
	var kappa := absf(peak)
	if racer:   # off the line the radius changes: tighter on the inside of a corner, wider outside
		var extra := clampf(route.line_offsets[idx] + lane_bias, -lat_limit, lat_limit) - route.line_offsets[idx]
		kappa = absf(peak / clampf(1.0 - peak * extra, 0.7, 1.3))
	# Drift behaviour: a short full-lock kick into tight corners (same physics as the player);
	# afterwards the pursuit error counter-steers the slide.
	_kick_cd -= dt
	if _kick_left <= 0.0 and _kick_cd <= 0.0 and spd > drift_min_speed and not model.drifting:
		var near := route.peak_curvature_ahead(idx, kick_lead, 1, ks)
		if absf(near) > drift_kappa:
			_kick_left = kick_s
			_kick_cd = 3.0
			_kick_dir = signf(near)
	if _kick_left > 0.0:
		_kick_left -= dt
		steer = _kick_dir * drift_push
	else:
		steer = clampf(err * steer_gain, -1.0, 1.0)
	var scale := speed_scale + (flee_speed_bonus if flee else 0.0)
	var mult := 1.0
	if rubber_enabled and not flee:
		mult = rubber_mult(other_gap_m, rubber_range, rubber_effect)
	if _mistake_left > 0.0:
		_mistake_left -= dt
		mult *= mistake_speed_mult
	elif rng.randf() < mistake_per_s * dt:
		_mistake_left = mistake_len_s
	target_speed = target_speed_for(kappa, mu, allowance, top_speed, scale * mult * corner_speed, g, straight_kappa)

	# Boost: rivals fire a full meter on a straight; suspects fire when the police close in.
	want_boost = false
	if flee:
		free_boost = true
		_boost_cd -= dt
		if _boost_cd <= 0.0 and other_gap_m < boost_trigger_m and kappa < 0.01:
			want_boost = true
			_boost_cd = boost_cooldown_s
	elif kappa < 0.005:
		want_boost = true   # VehicleSim only fires if the meter is actually full (try_fire)
