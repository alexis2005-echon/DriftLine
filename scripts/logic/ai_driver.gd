class_name AIDriver
extends RefCounted
## SYS-03 AI driver. Follows a route (racing line), takes a target speed from look-ahead
## curvature, scaled by tier skill; occasional mistakes; optional rubber-banding; flee mode
## for Pursuit suspects (shortcut routes, one boost per cooldown). Steering and handbrake go to
## the same CarModel as the player's, so rivals drift by the player's physics.

var route: PathSamples
var routes: Array[PathSamples] = []   # variants a flee driver may pick at each lap start
var idx := 0
var steer := 0.0
var handbrake := false
var target_speed := 0.0
var want_boost := false
var free_boost := false               # suspects: they carry their own Nitrous part
var lent_nitrous := 3                 # its tier (flee.nitrous_tier)
var race_frac := -1.0                 # share of the race driven, set by the director; -1 = unknown
var shots := 0                        # the car's Nitrous, set by VehicleSim before each drive()
var shots_left := 0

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
var handling_use := 0.0          # racers: how much of their car's handling they trust in a corner (0 none, 1 all)
var drift_need := 0.95           # handbrake once a corner needs more than this share of the grip turn rate
var drift_min_speed := 12.0
var drift_release_deg := 6.0     # let go when the nose is this close to the road direction ahead
var drift_release_s := 0.5       # how far ahead that direction is read
var top_speed := 27.0
# rubber band
var rubber_enabled := true
var rubber_range := 80.0
var rubber_effect := 0.08
# catch-up (racers): hold a personal gap to the player
var gap_target := 0.0
var catch_dead := 12.0
var catch_range := 60.0
var catch_effect := 0.0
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
var drift_lead := 14.0           # how far before the corner the handbrake may come on
# GDM-27, off unless the archetype has them
var pressure := 0.0              # Nervous: 0..1, a mistake at 1
var feels_pressure := false
var wide_exit_s := 0.0           # Late braker: runs wide this long after a hard stop
var exit_mult := 1.0             # Show-off: target speed for exit_s after a slide
var exit_s := 0.0

# awareness (racers in a race)
var field: AiField               # null: drives as if alone
var me := 0                      # this car's place in the field
var craft := AiRacecraft.new()
var coast := false               # no throttle yet (launch reaction)
var lane_rate := 4.0
var forced_lat := NAN            # GDM-31: a place across the road that has to be taken (the gap of a roadblock, a ram)
var speed_limit := INF           # and a speed that must not be passed

# ENV-18: gutters. Chosen once per gutter, from their own random stream.
var gutter_set: GutterSet           # null: takes none
var gutter_share := 0.0             # share of the gutters it goes for (data/gutters.json ai_share)
var gutter_lat := NAN               # where across the road it holds for the gutter it goes for; NAN = none
var _gutter_cap := INF              # and the speed it must not come in above
var _gutter_id := -1
var _gutter_take := false
var _gutter_rng := RandomNumberGenerator.new()

var rng := RandomNumberGenerator.new()
var laps := 0
var think_every := 1             # physics ticks between two decisions (1 = every tick: the bot)
var think_phase := 0             # which of those ticks, so that the cars do not all decide at once
var gutter_ready := true         # false for the tick or so before the lines of a new route are worked out
var _think_tick := -1
var _think_dt := 0.0
var _mistake_left := 0.0
var _boost_cd := 0.0
var shot_from := 0.12            # ai.json "nitrous": the shots are spread over this stretch of the race
var shot_to := 0.8
var shot_last := 0.8             # past this share whatever is left may go
var shot_gap_s := 8.0            # never two shots closer than this
var shot_look_m := 80.0          # and only with this much straight road ahead
var _prev_idx := 0
var _edge_margin := 1.5
var _line_margin := 2.5        # the line itself keeps further in than a pass may go
var _line_limit := 4.5
var _racer_cfg: Dictionary = {}
var _racer_scale := 0.0
var _plan_share := 0.0          # ai.json "racer": 0 = corner speed of grip only, 1 = all that a slide can hold
var _plan_brake := 0.55         # share of the brake button's power a rival counts on
var _plan_drift := 0.85         # share of the slide's turn rate it counts on
var _gutter_keep := 0.85        # a gutter whose safe speed is under this share of the speed now is left alone
var _personality: Dictionary = {}
var _racecraft: Dictionary = {}
var _tier := "F"
var _extra := 0.0             # sideways offset from the racing line, moved at lane_rate
var _start_lat := 0.0
var _start_hold := 0.0
var _start_blend := 40.0
var _travel := 0.0
var _react := 0.0
var _wide_left := 0.0
var _wide_m := 2.5
var _slide_left := 0.0           # mistake: handbrake held although the corner does not need it
var _hb_held := 0.0             # seconds the handbrake has been on: a pull is cut short before the car oversteers
var _hb_rest := 0.0             # no new pull until this is up
var hb_max_s := 0.5
var hb_rest_s := 0.15
var hb_gate := 1.0e9              # the handbrake only up to this share of the sweet speed (off: the brakes and the slide plan already keep it there)
var _drift_side := 0.0
var _calm_left := 0.0
var _crack_left := 0.0
var _hard_stop := false
var _exit_left := 0.0


func configure(ai_cfg: Dictionary, tier: String, seed_value: int, p_top_speed: float) -> void:
	var skill: Dictionary = ai_cfg.get("tiers", {}).get(tier, {})
	var variance := float(ai_cfg.get("skill_variance", 0.0))
	rng.seed = seed_value
	_gutter_rng.seed = seed_value * 31 + 17
	gutter_share = float(GutterFinder.config().ai_share.get(tier, 0.0))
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
	drift_need = float(d.get("drift_need", drift_need))
	drift_release_deg = float(d.get("drift_release_deg", drift_release_deg))
	drift_release_s = float(d.get("drift_release_s", drift_release_s))
	drift_min_speed = float(d.get("drift_min_speed", drift_min_speed))
	hb_max_s = float(d.get("hb_max_s", hb_max_s))
	hb_rest_s = float(d.get("hb_rest_s", hb_rest_s))
	hb_gate = float(d.get("hb_gate", hb_gate))
	var rb: Dictionary = ai_cfg.get("rubber_band", {})
	rubber_enabled = bool(rb.get("enabled", rubber_enabled))
	rubber_range = float(rb.get("range_m", rubber_range))
	rubber_effect = float(rb.get("max_effect", rubber_effect))
	var cu: Dictionary = ai_cfg.get("catch_up", {})
	catch_dead = float(cu.get("dead_zone_m", catch_dead))
	catch_range = float(cu.get("range_m", catch_range))
	catch_effect = float(cu.get("max_effect", {}).get(tier, catch_effect))
	var f: Dictionary = ai_cfg.get("flee", {})
	shortcut_chance = float(f.get("shortcut_chance", shortcut_chance))
	boost_cooldown_s = float(f.get("boost_cooldown_s", boost_cooldown_s))
	lent_nitrous = int(f.get("nitrous_tier", lent_nitrous))
	var nc: Dictionary = ai_cfg.get("nitrous", {})
	shot_from = float(nc.get("from", shot_from))
	shot_to = float(nc.get("to", shot_to))
	shot_last = float(nc.get("last", shot_last))
	shot_gap_s = float(nc.get("gap_s", shot_gap_s))
	shot_look_m = float(nc.get("straight_m", shot_look_m))
	boost_trigger_m = float(f.get("boost_trigger_m", boost_trigger_m))
	flee_speed_bonus = float(f.get("speed_bonus", flee_speed_bonus))
	var ln: Dictionary = ai_cfg.get("line", {})
	_edge_margin = float(ln.get("edge_margin_m", _edge_margin))
	_line_margin = maxf(float(ln.get("line_margin_m", _line_margin)), _edge_margin)
	line_sweeps = int(ln.get("sweeps", line_sweeps))
	_racer_cfg = ai_cfg.get("racer", {})
	# a better line is faster, so rivals have their own speed table; suspects, traffic and the bot keep `tiers`
	_racer_scale = float(_racer_cfg.get("speed_scale", {}).get(tier, skill.get("speed_scale", 0.0))) - float(skill.get("speed_scale", 0.0))
	_plan_share = float(_racer_cfg.get("plan_share", {}).get(tier, _plan_share))
	_plan_brake = float(_racer_cfg.get("plan_brake", _plan_brake))
	_plan_drift = float(_racer_cfg.get("plan_drift", _plan_drift))
	_gutter_keep = float(_racer_cfg.get("gutter_keep", _gutter_keep))
	_personality = ai_cfg.get("personality", {})
	_racecraft = ai_cfg.get("racecraft", {})
	_tier = tier
	craft.configure(_racecraft)
	craft.configure_night(ai_cfg.get("night", {}), tier)
	lane_rate = float(_racecraft.get("lane_rate", lane_rate))
	_wide_m = float(_racecraft.get("wide_m", _wide_m))
	top_speed = p_top_speed


## Decide `hz` times a second instead of on every tick; slot staggers the cars.
func think_at(hz: float, slot: int) -> void:
	think_every = maxi(roundi(Engine.physics_ticks_per_second / maxf(hz, 1.0)), 1)
	think_phase = slot % think_every


## The seconds to hand drive() on this tick, 0 = keep the last decision. The first tick after a route is set decides.
func due(dt: float) -> float:
	_think_dt += dt
	_think_tick += 1
	if _think_tick > 0 and _think_tick % think_every != think_phase:
		return 0.0
	var out := _think_dt
	_think_dt = 0.0
	return out


## Turns this driver into a racing rival on a road of this width: it follows the racing line. Call before set_route.
func race_on(road_width: float) -> void:
	racer = true
	lat_limit = maxf(road_width * 0.5 - _edge_margin, 0.0)
	_line_limit = maxf(road_width * 0.5 - _line_margin, 0.0)
	speed_scale += _racer_scale   # keeps the skill spread and a boss bonus already applied
	steer_gain = float(_racer_cfg.get("steer_gain", steer_gain))   # a tighter hold on the line than the centre follower
	look_speed_s = float(_racer_cfg.get("look_speed_s", look_speed_s))
	drift_need = float(_racer_cfg.get("drift_need", drift_need))
	allowance = float(_racer_cfg.get("allowance", allowance))
	handling_use = float(_racer_cfg.get("handling_use", handling_use))
	brake_look_s = float(_racer_cfg.get("brake_look_s", brake_look_s))
	mistake_speed_mult = minf(mistake_speed_mult, float(_racer_cfg.get("mistake_speed_mult", mistake_speed_mult)))


## Speed multiplier that draws a rival towards its own gap: none inside the dead zone, `effect` once range_m past it.
static func catch_up_mult(gap_m: float, target_m: float, dead_m: float, range_m: float, effect: float) -> float:
	var off := gap_m - target_m
	var past := signf(off) * maxf(absf(off) - dead_m, 0.0)
	return 1.0 - clampf(past / maxf(range_m, 1.0), -1.0, 1.0) * effect


## One wanted gap to the player per rival, spread evenly from ahead_m to behind_m and dealt by the race seed.
static func gap_targets(cfg: Dictionary, n: int, race_seed: int) -> Array:
	var cu: Dictionary = cfg.get("catch_up", {})
	var ahead := float(cu.get("ahead_m", 40.0))
	var behind := float(cu.get("behind_m", -50.0))
	var out := []
	for i in n:
		out.append(lerpf(ahead, behind, float(i) / (n - 1)) if n > 1 else 0.0)
	return deck(out, race_seed + 1)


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
	drift_need *= float(a.drift_need) * vary.call()
	drift_lead = float(a.drift_lead_m) * vary.call()
	craft.aggression = aggression
	craft.may_defend = bool(a.get("defend", _racecraft.get("defend_tiers", []).has(_tier) and aggression >= 0.5))
	craft.defend_range_m = float(a.get("defend_range_m", craft.defend_range_m))
	feels_pressure = bool(a.get("pressure", false))
	wide_exit_s = float(a.get("wide_exit_s", 0.0))
	exit_mult = float(a.get("exit_mult", 1.0))
	exit_s = float(a.get("exit_s", 0.0))
	var hold: Array = _racecraft.get("start_hold_m", [60.0, 80.0])
	_start_hold = rng.randf_range(float(hold[0]), float(hold[1]))
	_start_blend = float(_racecraft.get("start_blend_m", _start_blend))
	_react = rng.randf() * float(_racecraft.get("reaction_s", 0.35)) * (1.3 - consistency)


func set_route(r: PathSamples, pos: Vector2) -> void:
	route = r
	_think_tick = -1
	_think_dt = 0.0
	if racer:
		route.build_line(_line_limit, line_sweeps)
	idx = route.nearest_index(pos, -1)
	_prev_idx = idx
	if racer:   # the grid lane, held for the first metres
		_start_lat = clampf((pos - route.points[idx]).dot(route.right_of(idx)), -lat_limit, lat_limit)
		_extra = _start_lat - route.line_offsets[idx] if _start_hold > 0.0 else lane_bias
		_travel = 0.0


## Pure helper: min(v_safe, top) * skill scale.
static func target_speed_for(kappa: float, mu: float, allowance_v: float, top: float, scale: float, g: float = 9.81, straight_k: float = 0.002) -> float:
	return minf(CornerSpeed.v_safe(kappa, mu, allowance_v, g, straight_k), top) * scale


## Pure helper: speed multiplier from the gap to the player (+ = this car is ahead).
static func rubber_mult(gap_m: float, range_m: float, effect: float) -> float:
	return 1.0 - clampf(gap_m / maxf(range_m, 1.0), -1.0, 1.0) * effect


## The next gutter of the route within reach: sets gutter_lat when this driver goes for it.
func _aim_gutter(model: CarModel, mu: float) -> void:
	gutter_lat = NAN
	_gutter_cap = INF
	if gutter_set == null or gutter_share <= 0.0 or not gutter_ready or not is_nan(forced_lat):
		return
	var best := GutterLine.next(route, gutter_set, idx * route.ds, float(GutterFinder.config().ai.aim_m))
	if best.is_empty():
		_gutter_id = -1
		return
	if int(best.id) != _gutter_id:
		_gutter_id = int(best.id)
		_gutter_take = _gutter_rng.randf() < gutter_share
	if not _gutter_take:
		return
	gutter_lat = float(best.lat)
	_gutter_cap = sqrt(model.grip_lateral * mu * model.steer_strength * model.handling / maxf(float(best.tight), 0.001))
	if racer and _gutter_cap < model.speed() * _gutter_keep:   # braking that hard costs more than the boost pays
		gutter_lat = NAN
		_gutter_cap = INF
		_gutter_take = false


## Where to sit across the road at sample ti: the racing line plus this car's preference, the start lane, the cars
## around it and a run-wide mistake, moved no faster than lane_rate and never past lat_limit.
func _racer_lat(ti: int, spd: float, dt: float) -> float:
	var line := route.line_offsets[ti]
	var wide := route.limit_at(ti, lat_limit)   # narrower between steel edges
	var want := clampf(line + lane_bias, -wide, wide)
	var wi := route.wrap_i(idx + ceili(spd * 0.35 / route.ds))   # road wear is read just ahead of the car, not at the goal
	if not route.soft_lo.is_empty():   # round a pothole, unless the race around it says otherwise
		want = clampf(want, route.soft_lo[wi], route.soft_hi[wi])
	_travel += spd * dt
	if _travel < _start_hold + _start_blend:
		want = lerpf(_start_lat, want, clampf((_travel - _start_hold) / maxf(_start_blend, 1.0), 0.0, 1.0))
	craft.speed_cap = INF
	if field != null:
		want = craft.plan(field, me, want, route.peak_curvature_ahead(idx, maxf(spd * brake_look_s, min_brake_look), 1, route.line_kappas), wide, dt)
	if _travel < _start_hold:
		want = _start_lat   # the grid lane: only the speed cap of the plan applies yet
	if not is_nan(forced_lat):
		want = forced_lat
	elif _wide_left > 0.0:
		_wide_left -= dt
		var bend := route.peak_curvature_ahead(idx, 30.0, 1, route.line_kappas)
		want -= signf(bend) * _wide_m   # away from the apex
	var limit := wide
	var rate := lane_rate
	if not is_nan(gutter_lat):   # ENV-18: as far over as the gutter needs
		want = gutter_lat
		limit = maxf(wide, absf(gutter_lat))
		rate *= float(GutterFinder.config().ai.lane_rate_mult)
	_extra = move_toward(_extra, clampf(want, -limit, limit) - line, rate * dt)
	var lat := clampf(line + _extra, -limit, limit)
	if not route.lo.is_empty():   # road works are not driven through, and a pass does not lead into a pothole
		lat = clampf(clampf(lat, route.soft_lo[wi], route.soft_hi[wi]), route.lo[wi], route.hi[wi])
	return lat


## GDM-27: the player close behind makes a Nervous rival crack: true on the tick it does. gap_m: how far the player is behind.
func tick_pressure(gap_m: float, dt: float) -> bool:
	if not feels_pressure:
		return false
	var c: Dictionary = _personality.get("pressure", {})
	if _calm_left > 0.0:
		_calm_left -= dt
		pressure = maxf(pressure - dt / float(c.empty_s), 0.0)
		return false
	if gap_m > 0.0 and gap_m <= float(c.near_m):
		pressure = minf(pressure + dt / float(c.fill_s), 1.0)
	else:
		pressure = maxf(pressure - dt / float(c.empty_s), 0.0)
	if pressure < 1.0:
		return false
	_calm_left = float(c.calm_s)
	return true


## A mistake the player can see: run wide, brake late or slide too much.
func _mistake(bend: float, spd: float) -> void:
	match rng.randi() % 3:
		0:
			_wide_left = mistake_len_s * 3.0
		1:
			_mistake_left = mistake_len_s
		2:
			if spd > drift_min_speed and absf(bend) > straight_kappa:
				_slide_left = float(_racer_cfg.get("slide_s", 0.4))
				_drift_side = signf(bend)
			else:
				_mistake_left = mistake_len_s


## Steering along the arc to the goal, and the handbrake where that arc turns tighter than the tyres can.
## Shot number u (0 = first) waits for its share of the race; in the last part whatever is left may go.
func _shot_due() -> bool:
	if race_frac < 0.0 or race_frac >= shot_last:
		return true
	return race_frac >= shot_from + (shot_to - shot_from) * float(shots - shots_left) / maxi(shots, 1)


## err: angle from the direction of travel to the goal. near: the sharpest curvature just ahead.
func _steer_to(model: CarModel, err: float, dist: float, near: float, mu: float, dt: float) -> void:
	var spd := model.speed()
	var grip := maxf(model.grip_rate(spd, mu, model.nose_load), 0.01)
	var turn := 2.0 * sin(clampf(err, -PI * 0.5, PI * 0.5)) / dist * maxf(spd, 3.0)
	var at_edge := racer and absf((model.pos - route.points[idx]).dot(route.right_of(idx))) > lat_limit
	if at_edge:
		_wide_left = 0.0
	_slide_left -= dt
	if not is_nan(gutter_lat):   # ENV-18: the handbrake would take it out of the gutter
		handbrake = false
		steer = clampf(turn / grip * steer_gain, -1.0, 1.0)
		return
	if handbrake:
		var ahead := route.heading_of(route.wrap_i(idx + ceili(spd * drift_release_s / route.ds)))
		var left := wrapf(ahead - model.heading, -PI, PI) * _drift_side
		handbrake = spd > model.handbrake_min + 1.0 and (_slide_left > 0.0 or left > deg_to_rad(drift_release_deg))
	elif _hb_rest > 0.0:
		pass
	elif _slide_left > 0.0 and not at_edge:
		handbrake = true
	elif spd > drift_min_speed and spd <= model.sweet_speed(model.nose_load) * hb_gate and absf(near) * spd > grip * drift_need and near * turn > 0.0:
		handbrake = true   # only from the speed the handbrake turns a car crisply: faster it washes wide, so the brakes go first
		_drift_side = signf(near)
	_hb_rest = maxf(_hb_rest - dt, 0.0)
	if handbrake:   # a pull is cut short before the car oversteers; the throttle and the wheel carry the slide on
		_hb_held += dt
		if _hb_held > hb_max_s:
			handbrake = false
			_hb_rest = hb_rest_s
	else:
		_hb_held = 0.0
	if handbrake:   # the slip that gives this turn, never to the other side
		var slip := asin(clampf(turn * _drift_side / model.drift_rate(mu, spd, model.nose_load), 0.0, 1.0) * sin(model.drift_rad))
		steer = _drift_side * maxf(slip / model.drift_rad, 0.05)
	else:
		steer = clampf(turn / grip * steer_gain, -1.0, 1.0)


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
	var cap := INF
	coast = false
	_aim_gutter(model, mu)
	if racer:
		ks = route.line_kappas
		goal += route.right_of(ti) * _racer_lat(ti, spd, dt)
		cap = craft.speed_cap
		if _react > 0.0:
			_react -= dt
			coast = true
	elif not is_nan(forced_lat):
		_extra = move_toward(_extra, forced_lat, lane_rate * 1.4 * dt)
		goal += route.right_of(ti) * _extra
	elif not is_nan(gutter_lat):
		_extra = move_toward(_extra, gutter_lat, lane_rate * float(GutterFinder.config().ai.lane_rate_mult) * dt)
		goal += route.right_of(ti) * _extra
	elif _extra != 0.0:
		_extra = move_toward(_extra, 0.0, lane_rate * dt)
		goal += route.right_of(ti) * _extra
	elif not route.lo.is_empty():   # suspects also drive round what is wrong with the road
		var wi := route.wrap_i(idx + ceili(spd * 0.35 / route.ds))
		goal += route.right_of(ti) * clampf(clampf(0.0, route.soft_lo[wi], route.soft_hi[wi]), route.lo[wi], route.hi[wi])
	var to := goal - model.pos
	var travel := atan2(model.vel.x, -model.vel.y) if spd > 2.0 else model.heading
	var err := wrapf(atan2(to.x, -to.y) - travel, -PI, PI)
	var wet := minf(model.grip_mult, 1.0)   # GDM-25: 1 on a dry road, which changes nothing below
	# far enough to stop in: at high speed that is well past brake_look_s of road
	var look := maxf(maxf(spd * brake_look_s, spd * spd / (2.0 * model.brake_power * model.brake_grip(mu))), min_brake_look) / wet / (1.0 + minf(model.hill, 0.0))   # downhill: look further
	var peak := route.peak_curvature_ahead(idx, look, 1, ks)
	var kappa := absf(peak)
	if racer and is_nan(gutter_lat):   # off the line the radius changes: tighter on the inside of a corner, wider outside
		var extra := clampf(route.line_offsets[idx] + _extra, -lat_limit, lat_limit) - route.line_offsets[idx]
		kappa = absf(peak / clampf(1.0 - peak * extra, 0.7, 1.3))
	if wet < 0.75:   # off its line on a wet road: slow enough to turn back to it
		kappa = maxf(kappa, 2.0 * absf(sin(clampf(err, -PI * 0.5, PI * 0.5))) / maxf(to.length(), 1.0))
	_steer_to(model, err, maxf(to.length(), 1.0), route.peak_curvature_ahead(idx, drift_lead, 1, ks), mu, dt)
	var scale := speed_scale + (flee_speed_bonus if flee else 0.0)
	var mult := 1.0
	if rubber_enabled and not flee:
		mult = catch_up_mult(other_gap_m, gap_target, catch_dead, catch_range, catch_effect) if racer \
				else rubber_mult(other_gap_m, rubber_range, rubber_effect)
	if _mistake_left > 0.0:
		_mistake_left -= dt
		mult *= mistake_speed_mult
	elif rng.randf() < mistake_per_s * dt:
		if racer:
			_mistake(peak, spd)
		else:
			_mistake_left = mistake_len_s
	if racer and tick_pressure(other_gap_m, dt):
		_crack_left = float(_personality.pressure.crack_s)
		_wide_left = _crack_left
	if _crack_left > 0.0:
		_crack_left -= dt
		mult *= float(_personality.pressure.crack_mult)
	if exit_s > 0.0:
		_exit_left = exit_s if handbrake else _exit_left - dt
		if not handbrake and _exit_left > 0.0:
			mult *= exit_mult
	var free_speed := target_speed_for(kappa, mu * pow(wet, remap(clampf(wet, 0.65, 0.8), 0.65, 0.8, 0.5, 0.2)) * lerpf(1.0, model.handling, handling_use), allowance, top_speed * (1.0 - model.hill), scale * mult * corner_speed, g, straight_kappa)
	if wet < 1.0:
		free_speed = maxf(free_speed, 7.0)
	if racer and is_nan(gutter_lat):   # plan by what a slide can hold, and brake only as late as each corner ahead needs
		var wet_mu := mu * pow(wet, remap(clampf(wet, 0.65, 0.8), 0.65, 0.8, 0.5, 0.2))
		var grip_mu := wet_mu * lerpf(1.0, model.handling, handling_use)
		var decel := model.brake_power * model.brake_grip(mu) * _plan_brake * wet
		var plan := top_speed * (1.0 - model.hill)
		var j := 0
		while j * route.ds < look + 20.0:
			var k := absf(ks[route.wrap_i(idx + j)])
			if k > straight_kappa:
				var g_v := target_speed_for(k, grip_mu, allowance, INF, scale * corner_speed, g, straight_kappa)
				var v_slide := model.drift_rate(wet_mu) * _plan_drift / k   # the slide turns less the faster it is: settle on the speed that holds
				v_slide = minf(v_slide, model.drift_rate(wet_mu, v_slide, 1.0) * _plan_drift / k)
				v_slide = minf(v_slide, model.drift_rate(wet_mu, v_slide, 1.0) * _plan_drift / k)
				var vc := lerpf(g_v, maxf(g_v, v_slide), _plan_share)
				plan = minf(plan, sqrt(vc * vc + 2.0 * decel * maxf(j * route.ds - spd * 0.2, 0.0)))
			j += 1
		if wet < 0.75 and kappa > straight_kappa:   # off its line on a wet road (see above)
			plan = minf(plan, target_speed_for(kappa, grip_mu, allowance, INF, scale * corner_speed, g, straight_kappa))
		free_speed = maxf(plan * mult, 7.0)
	craft.pace = free_speed   # for the next tick's "am I faster than the car ahead"
	target_speed = minf(minf(free_speed * craft.speed_mult, cap), minf(speed_limit, _gutter_cap))
	if wide_exit_s > 0.0 and cap == INF:
		if spd - target_speed > 5.0:
			_hard_stop = true
		elif _hard_stop and spd <= target_speed + 1.0:   # off the brakes: carried too much in
			_hard_stop = false
			_wide_left = wide_exit_s

	# Nitrous: rivals keep their shots for long straights and the last part; suspects fire when the police close in.
	want_boost = false
	_boost_cd -= dt
	if flee:
		free_boost = true
		if _boost_cd <= 0.0 and other_gap_m < boost_trigger_m and kappa < 0.01:
			want_boost = true
			_boost_cd = boost_cooldown_s
	elif shots_left > 0 and _boost_cd <= 0.0 and kappa < 0.005 and cap == INF and _shot_due() and absf(route.peak_curvature_ahead(idx, shot_look_m, 1, ks)) < 0.005:
		want_boost = true
		_boost_cd = shot_gap_s
