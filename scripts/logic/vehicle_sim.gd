class_name VehicleSim
extends RefCounted
## One car's simulation without any nodes: CarModel + drift scoring + nitrous + road/surface
## query. Used by CarController (visual) and by the headless AI soak test.
## The per-tick path allocates nothing (floats, ints, Vector2 values, cached dictionaries).

var model := CarModel.new()
var scorer := DriftScorer.new()
var nitrous := Nitrous.new()
var _nitrous_cfg: Dictionary = {}
var track: Track

var main_idx := 0          # nearest sample on the main path (race progress)
var main_lat := 0.0
var road_i := 0            # nearest road (main or alley) and sample on it
var road_idx := 0
var surface_name := "asphalt"
var surface: Dictionary = {}
var weather_cfg: Dictionary = {}   # GDM-25; empty = clear
var weather := "clear"
var leaf_left := 0.0               # GDM-26: seconds of low grip after a leaf pile
var leaf_grip := 1.0
var season_road: Dictionary = {}   # ENV-16: "road" of the season: grip, edge_m, edge_grip; empty = none
var flat_left := 0.0               # GDM-31: seconds on tyres cut by a spike strip
var flat_cfg: Dictionary = {}
var best_speed := 0.0
var slide_m := 0.0               # metres slid in this race, weighted by slip angle: what wears the tyres (Tyres.race_wear)
var _slide_full := 30.0
var steer := 0.0
var v_safe := INF
var brake_decel := 0.0
var braking := false       # brake lights: the handbrake, or the brake
var handbrake := false
var last_points := 0.0

var wall_graze := false       # the last "hit" was a graze (slide along the wall): smaller shake
var wall_event := ""         # "hit" (wall) | "bump" (car) set by the last tick; consume_wall_event() clears it
var wall_hits := 0
var car_bumps := 0
var police_bumps := 0        # GDM-31: those of car_bumps that were the police: they do not spoil a clean race
var respawns := 0
var respawn_reason := ""     # set when the car should be put back on the road (the player waits for a fade)
var auto_respawn := false    # AI cars respawn at once
var grip_mu := 1.0           # the surface's grip under the car right now
var offroad_top := 1.0       # share of top speed the ground under the car allows (1 on the road)
var free_roam := false       # a hunt: drive anywhere; only water, the map edge or being stuck puts the car back
var racing := true           # false during the countdown / after the finish: no stuck timer

var road_lat := 0.0          # distance to the nearest road (m)
var _walls: Dictionary = {}
var _centre_lat := 0.0        # distance to the nearest road centre, paved ground not counted
var _free_pos := Vector2.ZERO
var _half_w := 1.0              # the body, for the walls
var _half_l := 2.3
var _touch_t := 0.0             # > 0 while the body is (still) against a wall: one bump per contact
var stun_t := 0.0               # > 0: hit by a car, control is gone (lose_control)
var _stun_cd := 0.0
var _stun: Dictionary = {}
var _kick := 0.0                # yaw still to be turned by the hit (rad)
var _hit_point := Vector2.ZERO  # the deepest contact of the last _contact(): where on the body,
var _hit_normal := Vector2.ZERO # and the way out of the wall
var _hit_depth := 0.0
var _since_hit := 99.0
var _graze_cd := 0.0
var _bump_cd := 0.0
var _slow_t := 0.0
var traffic_cd := 0.0        # GDM-33: seconds until traffic can hit this car again
const PAIR_SLOTS := 8
var _sim_t := 0.0
var _pair_id := PackedInt64Array()
var _pair_until := PackedFloat64Array()
var _shove := Vector2.ZERO
var _shove_t := 0.0
var _shove_dur := 0.6
var last_closing := 0.0      # closing speed of the most recent impact, for RUB/HIT/CRASH feedback
var last_impact_kind := ""   # "rival" | "traffic" | "traffic_heavy" | ""
var last_hit_dir := Vector2.ZERO   # world-space direction of last impact (for camera kick)
var mass := 1.0              # relative vehicle weight (1.0 = standard sedan/import, heavier = SUV/muscle/police)
var sideswipe_t := 0.0       # > 0 while scraping side-to-side against another vehicle
var sideswipe_side := 0.0    # -1 left, +1 right of this car
var sideswipe_intensity := 0.0
var ghost_t := 0.0           # > 0 after major crash recovery: pass through traffic and rivals
var ghost_overlap := false   # true while overlapping another car during ghost_t (delays solidifying)
var major_crash_cd := 0.0    # prevents immediate re-trigger of major crash after recovery
var immobilize_t := 0.0      # > 0: car disabled (major crash or spike strip)
var immobilize_kind := ""    # "crash" | "spikes" | ""
var major_crash_pending := false
var major_crash_pos := Vector2.ZERO
var _hints := PackedInt32Array()


func _init() -> void:
	_pair_id.resize(PAIR_SLOTS)
	_pair_until.resize(PAIR_SLOTS)
	_pair_id.fill(0)
	_pair_until.fill(-1.0)
var _surfaces: Dictionary = {}
var _g := 9.81
var _k_b := 3.0
var road_type := "asphalt"      # RoadTypes id under the car
var _tyre_grip: Dictionary = {}   # road type -> grip of the tyres on the car, wear counted
var _grip_floor := 0.45
var _slope: Dictionary = {}
var health: CarHealth          # null = damage is off

var gutter := GutterRun.new()   # ENV-18: this car in a gutter
var air := AirMotion.new()      # this car off the ground
var landed_s := 0.0             # > 0 after a landing: how long the flight was; the race reads and clears it
var landed_m := 0.0             # and how far it went along the ground
var land_quality := ""          # "clean" | "sloppy" | "flipped" | "" (cleared with landed_s)
var flipped_t := 0.0            # > 0 while lying on roof/side waiting to auto-reset
var _land_wobble_t := 0.0       # brief steering wobble after a crooked/nose-first landing
var _land_wobble_dir := 1.0
var wear: RoadWear             # potholes and studs of the map; null = none
var bump_event := ""           # "hole" (slowly) | "hole_fast" | "studs"; the race reads and clears it
var bump_side := 0.0           # which way the pothole pulled: -1 left, +1 right
var _hole := -1
var _on_studs := false
var _offroad := false
var smacks: SmackIndex         # the roadside things that can be hit (data/smackables.json); null = none
var smack_points := 0          # light things that have paid points this race
var smack_hits := 0            # soft, light and heavy things knocked down
var smack_event := ""          # "soft" | "light" | "points" (light, and it paid) | "heavy"; the race reads and clears it
var smack_last := ""           # the kit of the last thing knocked down (its sound)
var last_hurt := ""            # the kind of contact that damaged the car last
var _smack_clock := 0.0
var _loss_at := PackedFloat32Array()    # the last speed losses to soft and light things: when, and how much
var _loss := PackedFloat32Array()
var _loss_i := 0


## A contact that damages the car. `rammed` / `floor_hp`: see CarHealth.take.
func hurt(kind: String, speed_mps: float = 0.0, rammed: bool = true, floor_hp: float = 0.0) -> void:
	if health == null:
		return
	last_hurt = kind
	health.take(kind, speed_mps, rammed, floor_hp)
	model.damage = health.slow()


## Big Rework page 2: points off a hunted car (a slam or a police tool), no lower than floor_hp.
func wound(points: float, floor_hp: float = 0.0) -> void:
	if health == null:
		return
	health.damage(points, floor_hp)
	model.damage = health.slow()


## At no health the car is out of the race.
func is_out() -> bool:
	return health != null and health.out()


## Out: it rolls to the side of the road and stops.
func _roll_out(dt: float) -> void:
	var along := track.main.tangents[main_idx]
	var back := model.vel.dot(along) < 0.0
	if back:
		along = -along
	var err := wrapf(atan2(along.x, -along.y) - model.heading, -PI, PI)
	var side := (track.road_width * 0.5 - 1.2) * (-1.0 if back else 1.0) - main_side()
	var slow_down := float(CarHealth.config().out_brake_mps2)
	_step(clampf(err * 2.0 + side * (-0.12 if back else 0.12), -1.0, 1.0), false, 0.0, slow_down, false, dt)


func configure(car: CarStats, physics: Dictionary, surfaces: Dictionary) -> void:
	_surfaces = surfaces
	_offroad = car.tyre_type == "offroad"
	model.configure(car, physics)
	scorer.configure(physics.get("scoring", {}))
	_nitrous_cfg = physics.get("nitrous", {})
	nitrous.configure(_nitrous_cfg, car.nitrous_tier)
	_walls = physics.get("walls", {})
	var size := CarModels.body_size(car.id)
	_half_w = size.x * 0.5
	_half_l = size.y * 0.5
	mass = _mass_for_car(car)
	var ab: Dictionary = physics.get("ai_brake", {})
	_g = float(physics.get("accel", {}).get("g", 9.81))
	_k_b = float(ab.get("k_b", 3.0))
	_slope = physics.get("slope", {})
	var ty: Dictionary = physics.get("tyres", {})
	_tyre_grip = {}
	var row: Dictionary = ty.get("grip", {}).get(car.tyre_type, {})
	for k: String in row:
		_tyre_grip[k] = float(row[k]) * Tyres.wear_grip(car.tyre_wear) * (1.0 + Tyres.road_bonus(car.tyre_type, car.tyre_quality))
	_grip_floor = float(ty.get("floor", 0.45))
	_slide_full = float(Tyres.config().wear.full_angle_deg)
	if surface.is_empty():
		surface = Surface.lookup(_surfaces, "asphalt")


static func _mass_for_car(car: CarStats) -> float:
	if car == null:
		return 1.0
	if car.police_car:
		return 1.28
	match car.category:
		"Powerhouse":
			return 1.25
		"Special":
			return 1.3
		"Electric":
			return 1.15
		"Touring":
			return 1.08
		_:
			return 1.0


func attach(p_track: Track) -> void:
	track = p_track
	smacks = track.smacks
	wear = RoadWear.of(track.map_id)
	_hints.resize(track.roads.size())
	if track.surface != null:
		track.surface.index_solids()   # now, not in the middle of a race


## The same car starts the same event again (restart in place).
func new_race() -> void:
	smack_points = 0
	smack_hits = 0
	slide_m = 0.0


func place(pos: Vector2, heading: float) -> void:
	model.reset(pos, heading)
	if health != null:
		model.damage = health.slow()
	scorer.reset()
	nitrous.reset()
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
	stun_t = 0.0
	_stun_cd = 0.0
	_kick = 0.0
	_shove = Vector2.ZERO
	_shove_t = 0.0
	_pair_id.fill(0)
	_pair_until.fill(-1.0)
	last_closing = 0.0
	last_impact_kind = ""
	last_hit_dir = Vector2.ZERO
	sideswipe_t = 0.0
	sideswipe_side = 0.0
	sideswipe_intensity = 0.0
	ghost_t = 0.0
	ghost_overlap = false
	major_crash_cd = 0.0
	immobilize_t = 0.0
	immobilize_kind = ""
	major_crash_pending = false
	smack_event = ""   # the counts stay: a respawn is not a new race (new_race())
	landed_s = 0.0
	land_quality = ""
	flipped_t = 0.0
	_land_wobble_t = 0.0
	bump_event = ""
	_hole = -1
	_settle()
	gutter.reset()
	_loss.fill(0.0)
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
	_centre_lat = best_lat   # to the nearest road centre, before paved ground is counted in
	if best_lat > hw:   # MAP-09: junction corners, side roads up to their barrier, parking lots and exit roads are road too
		best_lat = track.paved_lat(p, best_lat)
	road_lat = best_lat
	surface_name = track.road_surface if best_lat <= hw else "dirt"
	surface = Surface.lookup(_surfaces, surface_name)
	var shoulder := float((_surfaces.get("offroad", {}) as Dictionary).get("margin_m", 0.0))
	offroad_top = Surface.offroad_top(_surfaces, track.map_id, _offroad) if best_lat > hw + shoulder else 1.0
	var mu := float(surface.get("mu", 1.0))
	grip_mu = mu
	var g := 1.0 if weather_cfg.is_empty() else Weather.grip(weather_cfg, weather, mu)
	if not season_road.is_empty():   # the slipperier of the season and the weather, never both
		g = minf(g, float(season_road.get("grip", 1.0)))
		if season_road.has("edge_m") and best_lat <= hw:
			var in_m := track.edge_depth(p, best_lat)
			if in_m >= 0.0 and in_m < float(season_road.edge_m):
				g *= float(season_road.edge_grip)
	if leaf_left > 0.0:
		g *= leaf_grip
	if flat_left > 0.0:
		g *= float(flat_cfg.grip)
	_update_hill()
	# the tyres on this road decide the grip; season and weather multiply on top and never push it under the floor
	road_type = track.road_type_at(p, best_lat <= hw)
	if road_type == "dirt" and surface_name != "dirt" and not track.stretch_cells.is_empty():   # a dirt stretch of a sealed map
		surface_name = "dirt"
		surface = Surface.lookup(_surfaces, surface_name)
		mu = float(surface.get("mu", 1.0))
		grip_mu = mu
	var tyre := float(_tyre_grip.get(road_type, mu))
	var total := tyre * g
	if g < 1.0:
		total = maxf(total, minf(tyre, _grip_floor))
	model.grip_mult = total / maxf(mu, 0.01)   # CarModel multiplies by the surface's mu again


## The slope under the car along the way it travels: + uphill (slower), - downhill (faster).
func _update_hill() -> void:
	if _slope.is_empty():
		model.hill = 0.0
		return
	var d := model.vel.normalized() if model.speed() > model.min_slip_speed else Vector2(sin(model.heading), -cos(model.heading))
	var m := float(_slope.sample_m)
	var grade := (track.height_at(model.pos + d * m) - track.height_at(model.pos - d * m)) / (2.0 * m)
	var top := float(_slope.max)
	model.hill = clampf(float(_slope.per_grade) * grade, -top, top)


## The player drives: full throttle until the brake is held; the car never brakes by itself.
func drive_player(p_steer: float, p_handbrake: bool, fire_boost: bool, dt: float, p_brake: bool = false) -> void:
	update_roads()
	if is_out():
		_roll_out(dt)
		return
	_step(p_steer, p_handbrake, 0.0 if p_brake else 1.0, model.brake_power if p_brake else 0.0, fire_boost, dt, p_brake)


## AI brain: target speed from the AI driver; it brakes, and drives the same CarModel as the player.
func drive_ai(ai: AIDriver, other_gap_m: float, dt: float) -> void:
	update_roads()
	if is_out():
		_roll_out(dt)
		return
	var think := ai.due(dt)   # a decision is kept until the next one
	if think > 0.0:
		ai.gutter_set = track.gutters if track.gutters_on else null
		ai.drive(model, float(surface.get("mu", 1.0)) * model.grip_mult, _g, other_gap_m, think)
	var spd := model.speed()
	if gutter.active >= 0:   # ENV-18: the gutter steers, and carries it faster than the road would
		ai.steer = 0.0
		ai.handbrake = false
		ai.want_boost = false
		ai.coast = false
		ai.target_speed = model.top_speed * 2.0
	elif think > 0.0 and _wall_ahead(spd):
		ai.target_speed = minf(ai.target_speed, spd * float(_walls.ai_lookahead.speed_mult))   # brake before a cliff / guardrail
	v_safe = ai.target_speed
	# CarModel works a brake at brake_grip(mu) of its rate: ask for what the road can give, then for it divided by that
	var road_brake := model.brake_grip(float(surface.get("mu", 1.0)) * model.grip_mult)
	brake_decel = CornerSpeed.brake_decel(spd, ai.target_speed, _k_b, model.brake_power * road_brake, false) / road_brake
	braking = brake_decel > 0.0
	if ai.free_boost:   # a suspect carries its own Nitrous part, with the same limit on shots as anybody
		lend_nitrous(ai.lent_nitrous)
	ai.shots = nitrous.shots
	ai.shots_left = nitrous.left
	_step(ai.steer, ai.handbrake, 0.0 if braking or ai.coast else 1.0, brake_decel, ai.want_boost and nitrous.can_fire(), dt)


## A Nitrous part for a car that has none or a smaller one (suspects, the tutorial). Full when first fitted.
func lend_nitrous(tier: int) -> void:
	if nitrous.tier >= tier:
		return
	nitrous.configure(_nitrous_cfg, tier)
	model.set_nitrous(tier)


## Ground off the road slows a car that is faster than it allows, down to the cap and no further.
func _offroad_pass(dt: float) -> void:
	if offroad_top >= 1.0:
		return
	var cap := model.top_speed * offroad_top
	var spd := model.speed()
	if spd > cap:
		model.vel *= maxf(1.0 - float(_surfaces.offroad.drag) * dt, cap / spd)


## True when the car, going straight on for ai_lookahead.seconds, would end up inside a wall.
func _wall_ahead(spd: float) -> bool:
	if _walls.is_empty() or track.terrain == null or spd < 8.0:
		return false
	var p := model.pos + model.vel * float(_walls.ai_lookahead.seconds)
	var path: PathSamples = track.roads[road_i]
	var idx := path.nearest_index(p, road_idx)
	var edge_ok := path.closed or (idx > 0 and idx < path.count - 1)
	return track.wall_at(p, path.lateral_distance(p, idx), edge_ok)


func _step(p_steer: float, p_handbrake: bool, throttle: float, brake: float, fire_boost: bool, dt: float, reverse: bool = false) -> void:
	_sim_t += dt
	handbrake = p_handbrake
	leaf_left = maxf(leaf_left - dt, 0.0)
	flat_left = maxf(flat_left - dt, 0.0)
	traffic_cd = maxf(traffic_cd - dt, 0.0)
	sideswipe_t = maxf(sideswipe_t - dt, 0.0)
	major_crash_cd = maxf(major_crash_cd - dt, 0.0)
	if ghost_t > 0.0:
		ghost_t = maxf(ghost_t - dt, 0.0)
		if ghost_t <= 0.0 and ghost_overlap:
			ghost_t = 0.05   # never become solid while inside another car
	ghost_overlap = false
	braking = p_handbrake or brake > 0.0
	_since_hit += dt
	_graze_cd -= dt
	_bump_cd -= dt
	if not _walls.is_empty():
		throttle *= Walls.throttle_ramp(_since_hit, _walls)   # GDM-02: 0 -> 100% over 0.4 s after a wall hit
	var flying := air.airborne
	var from := model.pos
	_stun_cd -= dt
	var boost_on := true
	if stun_t > 0.0:
		stun_t -= dt
		var back := 1.0 - clampf(stun_t / float(_stun.ease_s), 0.0, 1.0)   # 0 until control eases back
		p_steer *= lerpf(float(_stun.steer_share), 1.0, back)
		throttle *= lerpf(float(_stun.throttle_share), 1.0, back)
		p_handbrake = false
		handbrake = false
		fire_boost = false
		boost_on = false
	if _kick != 0.0 and not flying:
		var turn := _kick * (1.0 - exp(-float(_stun.kick_rate) * dt))
		_kick = 0.0 if absf(_kick - turn) < 0.001 else _kick - turn
		model.heading += turn
		var turn_share := float(_stun.get("kick_turn_share", 0.5))
		if turn_share != 0.0:
			model.vel = model.vel.rotated(turn * turn_share)
	if flying:   # no steering, braking, push or grip: the car keeps its heading and its line
		model.pos += model.vel * dt
	elif air.flipped:
		# Lying on roof or side: slides naturally to a stop, then resets to the road if it cannot recover.
		flipped_t += dt
		model.vel = model.vel.move_toward(Vector2.ZERO, 9.5 * dt)
		model.pos += model.vel * dt
		if flipped_t >= 1.25:
			respawn_reason = "flipped"
			if auto_respawn:
				respawn_to_road()
	elif immobilize_t > 0.0:
		# Disabled after major crash or spike strip: slides naturally to a stop without steering/throttle.
		immobilize_t = maxf(immobilize_t - dt, 0.0)
		var slide_drag := 6.5 if immobilize_kind == "spikes" else 11.0
		model.vel = model.vel.move_toward(Vector2.ZERO, slide_drag * dt)
		model.pos += model.vel * dt
		if immobilize_kind == "spikes" and model.speed() > 2.0:
			model.heading += sin(_sim_t * 11.0) * 0.65 * dt   # fishtailing on shredded tyres
		if immobilize_t <= 0.0:
			var prev_kind := immobilize_kind
			immobilize_kind = ""
			if prev_kind == "crash":
				ghost_t = 1.8
				major_crash_cd = 2.5
	else:
		if _land_wobble_t > 0.0:
			_land_wobble_t = maxf(_land_wobble_t - dt, 0.0)
			p_steer = clampf(p_steer + sin(_land_wobble_t * 28.0) * 0.35 * _land_wobble_dir * (_land_wobble_t / 0.45), -1.0, 1.0)
		if fire_boost:
			nitrous.try_fire()
		if not _in_gutter(p_steer, p_handbrake, throttle, brake, reverse, dt):
			model.step(p_steer, p_handbrake, throttle, brake, nitrous.is_active() and boost_on and not reverse, surface, dt, reverse)
		if flat_left > 0.0 and model.speed() > model.top_speed * float(flat_cfg.top):   # cut tyres drag the car down to a share of its top speed
			model.vel *= maxf(1.0 - float(flat_cfg.drag) * dt, 0.0)
		_offroad_pass(dt)
	steer = model.steer
	if _shove_t > 0.0:
		_apply_shove(dt)
	best_speed = maxf(best_speed, model.speed())
	_air_pass(dt)
	_touch_t -= dt
	if not air.airborne:
		_wall_pass(from)
		_smack_pass(dt)
		_wear_pass()
	elif track.raised != null and _at_steel_edge():
		_wall_pass(from)   # the steel edge stops a car in the air too
	else:
		_free_pos = model.pos
	_respawn_check(dt)
	# drift and combo are kept while in the air, not raised
	last_points = 0.0 if flying else scorer.tick(rad_to_deg(absf(model.beta)), model.speed(), model.drifting, dt)
	nitrous.tick(dt)
	if model.drifting and not flying:
		slide_m += model.speed() * dt * minf(absf(model.slip_deg()) / _slide_full, 2.0)


## The car's height for this tick: following the ground, flying, or landing.
func _air_pass(dt: float) -> void:
	if track.terrain == null and track.raised == null:
		return
	var can_launch := track.raised != null and track.raised.launches(model.pos, model.vel)
	if not can_launch and track.raised != null:
		# Also allow 2-wheel ramp launch when one side of the car is on a ramp!
		var fwd := Vector2(sin(model.heading), -cos(model.heading))
		var right := Vector2(-fwd.y, fwd.x)
		can_launch = track.raised.launches(model.pos - right * _half_w, model.vel) or track.raised.launches(model.pos + right * _half_w, model.vel)
	air.step(track.height_at, model.pos, model.vel, dt, can_launch, model.heading, _half_l, _half_w)
	if track.raised != null and not air.airborne and air.rise > maxf(model.speed() * dt * 1.5, 0.15):   # the face of a drop, from below
		air.y -= air.rise
		model.pos -= model.vel * dt
		hit_solid(-model.vel.normalized(), 0.0)
		return
	if air.landed_s <= 0.0:
		return
	var cfg := AirMotion.config()
	landed_s = air.landed_s
	landed_m = model.pos.distance_to(air.takeoff_pos)
	land_quality = air.landing_quality
	var sideways := absf(model.slip_deg()) > float(cfg.sideways_deg)
	if land_quality == "clean" and sideways:
		land_quality = "sloppy"
	if land_quality == "sloppy":
		var loss := float(cfg.sideways_loss) + 0.04
		model.vel *= 1.0 - clampf(loss, 0.05, 0.14)
		_land_wobble_t = 0.45
		_land_wobble_dir = 1.0 if (model.beta >= 0.0) else -1.0
	elif land_quality == "flipped":
		model.vel *= 0.65
		flipped_t = 0.0
	if air.landed_s >= float(cfg.bonus_after_s) and land_quality != "flipped":
		scorer.banked += float(cfg.bonus_points)


func _settle() -> void:
	air.reset()
	if track != null and (track.terrain != null or track.raised != null):
		air.step(track.height_at, model.pos, Vector2.ZERO, 0.0)


## ENV-18: true when the gutter has moved the car this tick.
func _in_gutter(p_steer: float, p_handbrake: bool, throttle: float, brake: float, reverse: bool, dt: float) -> bool:
	var set_ := track.gutters
	if set_ == null or not track.gutters_on or reverse:
		return false
	if gutter.active < 0 and not gutter.try_enter(model, set_, p_steer, p_handbrake):
		return false
	# what steering alone holds sideways here: grip, surface, weather and tyres as CarModel.grip_rate has them
	var hold := model.grip_lateral * float(surface.get("mu", 1.0)) * model.grip_mult * model.steer_strength * model.handling
	return gutter.ride(model, set_, p_steer, p_handbrake, throttle, brake, nitrous.is_active(), hold, dt)


## Sideways place on the main path, + = right of its direction.
func main_side() -> float:
	return (model.pos - track.main.points[main_idx]).dot(track.main.right_of(main_idx))


func consume_wall_event() -> String:
	var e := wall_event
	wall_event = ""
	return e


## Wall contact (cliff, shore, building, guardrail, barrier, parked car). The whole body is tested: corners, nose and
## tail. A long move is tested in steps, so a thin barrier is never jumped. The car is pushed out along the wall normal.
## Every contact is a slowdown penalty: a graze slides along the wall and loses graze.speed_loss once per
## graze.cooldown_s, a head-on hit bounces and loses speed_loss. Both break the drift chain and cut the throttle.
## True when nothing the body sweep looks for is within reach of the car on its way from `from` to model.pos: well
## inside the road's own width, and no raised road edge, closure, exit barrier or parked car near it.
func clear_of_walls(from: Vector2) -> bool:
	var reach := Vector2(_half_l, _half_w).length() + float(_walls.body.clear_margin_m) + from.distance_to(model.pos)
	if _centre_lat + reach >= track.road_width * 0.5:
		return false
	if track.raised != null and track.raised.edge_near(model.pos, reach):
		return false
	if track.closures != null and track.closures.near(model.pos, reach):
		return false
	return track.surface == null or not track.surface.solid_near(model.pos, reach)


func _wall_pass(from: Vector2) -> void:
	if _walls.is_empty() or track.terrain == null or clear_of_walls(from):
		_free_pos = model.pos
		return
	var body: Dictionary = _walls.body
	var to := model.pos
	var steps := maxi(ceili(from.distance_to(to) / float(body.substep_m)), 1)
	var hit := false
	for i in range(1, steps + 1):
		model.pos = from.lerp(to, float(i) / steps)
		if _contact():
			hit = true
			break
	if not hit:
		_free_pos = model.pos
		return
	var n := _hit_normal
	var at := _hit_point - model.pos
	model.pos += n * (_hit_depth + 0.02)
	if _contact():   # two walls at once, or a spot too tight for the push: back to where it was free, never pinned
		var spot := model.pos
		model.pos = _free_pos
		if to.distance_to(_free_pos) > 0.001:   # it goes back the way it came, so that is the way out it bounces to
			n = (_free_pos - to).normalized()
		if _contact():
			# the free spot is walled too (the car has turned since): walk it out of the wall, a little every tick
			_free_pos = spot + _hit_normal * 0.1
			model.pos = _free_pos
	else:
		_free_pos = model.pos
	var first := _touch_t <= 0.0
	_touch_t = 0.1
	var into := -model.vel.dot(n)
	var r := Walls.resolve(model.vel, n, model.drifting, _walls)
	if r.kind == "none":
		return
	if not first or r.graze and _graze_cd > 0.0:
		model.vel -= minf(model.vel.dot(n), 0.0) * n   # still scraping: keep sliding, no second penalty yet
		return
	if absf(at.dot(Vector2(sin(model.heading), -cos(model.heading)))) > _half_l * 0.5:   # nose or tail: it turns away
		model.heading += deg_to_rad(float(body.yaw_nudge_deg)) * clampf(at.cross(n) / _half_w, -1.0, 1.0) * clampf(into / float(body.yaw_full_mps), 0.0, 1.0)
	var spd_before := model.speed()
	var fwd := Vector2(sin(model.heading), -cos(model.heading))
	hurt("scrape" if r.graze else "wall", spd_before)
	if not r.graze and is_major_crash(into, n, fwd, "wall", major_crash_cd, ghost_t, immobilize_t):
		major_crash_pending = true
		major_crash_pos = _hit_point
	model.vel = r.vel
	if r.graze:
		_graze_cd = float(_walls.graze.get("cooldown_s", 0.6))
	_since_hit = 0.0
	wall_hits += 1
	wall_event = "hit"
	wall_graze = r.graze
	last_hit_dir = -n
	scorer.on_wall_hit()


## The i-th tested point of the body (0..3 corners, 4 nose, 5 tail) at the car's place and heading.
func _body_point(i: int) -> Vector2:
	var fwd := Vector2(sin(model.heading), -cos(model.heading))
	var side := Vector2(-fwd.y, fwd.x) * _half_w
	if i >= 4:
		return model.pos + fwd * (_half_l if i == 4 else -_half_l)
	return model.pos + fwd * (_half_l if i < 2 else -_half_l) + (side if i % 2 == 0 else -side)


## True when the body is in a wall; _hit_point / _hit_normal / _hit_depth then hold the deepest point.
func _contact() -> bool:
	_hit_depth = 0.0
	var path: PathSamples = track.roads[road_i]
	var edge_ok := path.closed or (road_idx > 0 and road_idx < path.count - 1)
	for i in 6:
		var q := _body_point(i)
		var lat := _lat_at(q)
		if not track.wall_at(q, lat, edge_ok):
			continue
		var n := track.wall_normal(q, path.points[path.nearest_index(q, road_idx)], lat, edge_ok)
		if n.dot(model.pos - q) < -0.3 * q.distance_to(model.pos):   # never out through the far side of the wall
			n = -n
		var depth := 0.1
		while depth < 2.5 and track.wall_at(q + n * depth, _lat_at(q + n * depth), edge_ok):
			depth += 0.1
		if depth >= 2.5:   # that way leads nowhere: towards the middle of the car
			n = (model.pos - q).normalized()
			depth = 0.3
		if depth > _hit_depth:
			_hit_depth = depth
			_hit_point = q
			_hit_normal = n
	return _hit_depth > 0.0


## Distance from q to the nearest road centre.
func _lat_at(q: Vector2) -> float:
	var path: PathSamples = track.roads[road_i]
	var lat := path.lateral_distance(q, path.nearest_index(q, road_idx))
	var hw := track.road_width * 0.5
	if lat <= hw + 1.0:
		return lat
	for r in track.roads.size():
		var other: PathSamples = track.roads[r]
		if r == road_i or not other.near_bounds(q, hw + 30.0):
			continue
		lat = minf(lat, other.lateral_distance(q, other.nearest_index(q, _hints[r])))
	return lat


func _at_steel_edge() -> bool:
	for i in 6:
		if track.raised.edge_normal(_body_point(i)) != Vector2.ZERO:
			return true
	return false


## Potholes and road studs. Slowly into a hole is a bump; fast costs a little speed and health and pulls that way.
## Off-road tyres lose half as much and hold their line. A pothole never breaks a combo.
func _wear_pass() -> void:
	if wear == null or model.speed() < 1.0:
		return
	var cfg := RoadWear.config()
	var i := wear.hole_at(model.pos, float(cfg.car_half_m))
	if i != _hole:
		_hole = i
		if i >= 0:
			var h := wear.holes[i]
			var right := Vector2(cos(model.heading), sin(model.heading))
			bump_side = 1.0 if (Vector2(h.x, h.y) - model.pos).dot(right) >= 0.0 else -1.0
			if model.speed() < float(cfg.fast_mps):
				bump_event = "hole"
			else:
				bump_event = "hole_fast"
				var share := float(cfg.offroad_share) if _offroad else 1.0
				model.vel *= 1.0 - float(cfg.speed_loss) * share
				wound(float(cfg.health), 0.0)
				if not _offroad:
					var turn := deg_to_rad(float(cfg.twitch_deg)) * bump_side
					model.heading += turn
					model.vel = model.vel.rotated(turn)
	var studded := wear.on_studs(model.pos, float(cfg.stud_half_m))
	if studded and not _on_studs and bump_event == "":
		bump_event = "studs"
	_on_studs = studded


## Roadside things the car's two circles touch. Soft and light give way, heavy ones break above a speed, solid ones
## stop the car like a wall. The same for every car.
func _smack_pass(dt: float) -> void:
	_smack_clock += dt
	if smacks == null or _walls.is_empty():
		return
	var col: Dictionary = _walls.collision
	var r := float(col.radius_m)
	var fwd := Vector2(sin(model.heading), -cos(model.heading)) * float(col.offset_m)
	var y := track.height_at(model.pos)
	for end in 2:
		var skip := SmackIndex.NONE
		for n in 4:   # a car ploughing into a row
			var id := smacks.contact(model.pos + (fwd if end == 0 else -fwd), r, y, skip)
			if id == SmackIndex.NONE or not _smack(id):
				break
			skip = id


func _smack(id: int) -> bool:
	var kind := smacks.kind(id)
	var hits: Dictionary = SmackIndex.config().hits
	if kind == SmackIndex.SOLID or kind == SmackIndex.HEAVY and model.speed() * 3.6 < float(hits.heavy.min_break_kmh):
		var walls_before := wall_hits
		var out := _push_out(smacks.normal, smacks.depth)
		if wall_hits > walls_before:
			smacks.struck.emit(id)
		return out
	var car_vel := model.vel
	if kind == SmackIndex.HEAVY:
		model.vel *= 1.0 - SmackIndex.speed_loss(smacks.name_of(id))
		if health != null:
			if health.table.is_empty():
				wound(float(hits.heavy.health))
			else:   # a hunted car
				wound(float(hits.suspect_health_loss.heavy), health.floor_at)
		wall_hits += 1   # ends the clean race
		scorer.on_wall_hit()
		smack_event = "heavy"
	else:
		model.vel *= 1.0 - _capped_loss(SmackIndex.speed_loss(smacks.name_of(id)), float(hits.soft_light_max_loss_per_s))
		var paid := kind == SmackIndex.LIGHT and smack_points < int(hits.points_max_per_race)
		if paid:
			smack_points += 1
			scorer.banked += float(hits.light.points)
		if smack_event != "points":
			smack_event = "light" if kind == SmackIndex.LIGHT else "soft"
		if paid:
			smack_event = "points"
	smack_hits += 1
	smack_last = smacks.name_of(id)
	smacks.knock(id, car_vel)
	return true


## A row of soft or light things never takes more than `cap` of the speed within one second.
func _capped_loss(loss: float, cap: float) -> float:
	if _loss.is_empty():
		_loss.resize(16)
		_loss_at.resize(16)
	var used := 0.0
	for i in _loss.size():
		if _smack_clock - _loss_at[i] < 1.0:
			used += _loss[i]
	var take := clampf(cap - used, 0.0, loss)
	if take > 0.0:
		_loss[_loss_i] = take
		_loss_at[_loss_i] = _smack_clock
		_loss_i = (_loss_i + 1) % _loss.size()
	return take


## Out of a solid thing, never into a wall: along its face when straight out is blocked, and through it when both
## ways along are blocked too, so no car is ever pinned.
func _push_out(n: Vector2, depth: float) -> bool:
	if _blocked_at(model.pos + n * depth):
		var side := n.orthogonal()
		if side.dot(model.vel) < 0.0:
			side = -side
		if not _blocked_at(model.pos + side * depth):
			n = side
		elif not _blocked_at(model.pos - side * depth):
			n = -side
		else:
			return false
	hit_solid(n, depth)
	return true


func _blocked_at(p: Vector2) -> bool:
	if track.roads.is_empty():
		return false
	var path: PathSamples = track.roads[road_i]
	var idx := path.nearest_index(p, road_idx)
	return track.wall_at(p, path.lateral_distance(p, idx), path.closed or (idx > 0 and idx < path.count - 1))


## GDM-31: something solid that stands on the road, with normal n. False while still scraping along it.
func hit_solid(n: Vector2, push: float, kind: String = "") -> bool:
	model.pos += n * push
	_free_pos = model.pos
	if model.vel.dot(n) >= 0.0:
		return false
	if _graze_cd > 0.0:
		model.vel -= model.vel.dot(n) * n
		return false
	var spd := model.speed()
	var r := Walls.resolve(model.vel, n, model.drifting, _walls)
	model.vel = r.vel
	_graze_cd = float(_walls.graze.get("cooldown_s", 0.6))
	if kind == "":
		kind = "scrape" if r.graze else "wall"
	last_hit_dir = -n
	note_wall(r.graze, kind, spd)
	return true


## Counts as a wall contact: breaks the combo, cuts the throttle for a moment and ends a clean race.
func note_wall(graze: bool = false, kind: String = "wall", speed_mps: float = -1.0) -> void:
	hurt(kind, model.speed() if speed_mps < 0.0 else speed_mps)
	_since_hit = 0.0
	wall_hits += 1
	wall_event = "hit"
	wall_graze = graze
	scorer.on_wall_hit()


## Car-to-car contact (CarCollision). `impulse` = velocity change for this car, `speed_loss` = fraction of speed lost.
## cooldown_s <= 0 skips the global cooldown so per-pair tracking handles repeated hits with one car only.
func apply_bump(impulse: Vector2, speed_loss: float, cooldown_s: float, rammed: bool = true, closing: float = 0.0, floor_hp: float = 0.0) -> bool:
	if cooldown_s > 0.0 and _bump_cd > 0.0:
		return false
	hurt("bump", closing, rammed, floor_hp)
	if cooldown_s > 0.0:
		_bump_cd = cooldown_s
	last_closing = closing
	model.vel = model.vel * (1.0 - speed_loss) + impulse
	car_bumps += 1
	wall_event = "bump"
	scorer.on_wall_hit()
	return true


## True while `other` is within the per-pair same-contact window.
func same_contact_active(other: VehicleSim) -> bool:
	var oid := other.get_instance_id()
	for i in PAIR_SLOTS:
		if _pair_id[i] == oid and _sim_t < _pair_until[i]:
			return true
	return false


## Records that this car contacted `other`, suppressing extra penalties between this pair for `dur` seconds.
func mark_pair_contact(other: VehicleSim, dur: float) -> void:
	var oid := other.get_instance_id()
	var until := _sim_t + dur
	var slot := 0
	var oldest := INF
	for i in PAIR_SLOTS:
		if _pair_id[i] == oid:
			_pair_until[i] = until
			return
		if _pair_until[i] <= _sim_t:
			slot = i
			break
		if _pair_until[i] < oldest:
			oldest = _pair_until[i]
			slot = i
	_pair_id[slot] = oid
	_pair_until[slot] = until


## Adds fading displacement velocity (not real speed) so shoved cars move without being boosted.
func add_shove(vel: Vector2, dur: float) -> void:
	if vel.length_squared() < 0.0001:
		return
	var remain := _shove * (_shove_t / maxf(_shove_dur, 0.001)) if _shove_t > 0.0 else Vector2.ZERO
	_shove = remain + vel
	_shove_dur = maxf(dur, 0.05)
	_shove_t = _shove_dur


func _apply_shove(dt: float) -> void:
	var sv := _shove * (_shove_t / maxf(_shove_dur, 0.001))
	if track != null and not track.roads.is_empty():
		var edge_m := float((_walls.get("collision", {}) as Dictionary).get("hit", {}).get("shove_edge_m", 1.5))
		if _centre_lat > track.road_width * 0.5 - edge_m:
			var path := track.roads[road_i]
			var idx := clampi(road_idx, 0, path.count - 1)
			var right := path.right_of(idx)
			var out_d := (model.pos - path.points[idx]).dot(right)
			if absf(out_d) > 0.001:
				var out_dir := right * signf(out_d)
				sv -= maxf(sv.dot(out_dir), 0.0) * out_dir
	model.pos += sv * dt
	_shove_t = maxf(_shove_t - dt, 0.0)
	if _shove_t <= 0.0:
		_shove = Vector2.ZERO


## Hit by another car (CarCollision): control is softer for stun_min_s..stun_s, with a small yaw kick away from the hit.
## `from` = the other car, `away` = the contact normal towards this one. Not again until again_s after it is back.
func lose_control(power: float, from: Vector2, away: Vector2, h: Dictionary) -> void:
	if _stun_cd > 0.0:
		return
	_stun = h
	var p := clampf(power, 0.0, 1.0)
	stun_t = lerpf(float(h.get("stun_min_s", h.stun_s)), float(h.stun_s), p)
	_stun_cd = stun_t + float(h.again_s)
	var fwd := Vector2(sin(model.heading), -cos(model.heading))
	var lever := fwd * signf((from - model.pos).dot(fwd))   # nose or tail was hit
	var turn := signf(lever.cross(away))
	if turn == 0.0 or absf(lever.cross(away)) < 0.1:   # straight from behind or ahead: away from the side it came from
		turn = 1.0 if (model.pos - from).dot(Vector2(-fwd.y, fwd.x)) >= 0.0 else -1.0
	var kick_deg := lerpf(float(h.get("kick_min_deg", h.kick_deg)), float(h.kick_deg), p)
	_kick = turn * deg_to_rad(kick_deg)
	wall_event = "stun"


## Pure check: true only for high-speed head-on hits against walls/buildings or traffic (never light hits or sideswipes).
static func is_major_crash(closing_mps: float, hit_normal: Vector2, car_fwd: Vector2, kind: String, p_cd: float, p_ghost: float, p_immob: float) -> bool:
	if p_cd > 0.0 or p_ghost > 0.0 or p_immob > 0.0:
		return false
	if not kind in ["wall", "traffic", "traffic_heavy"]:
		return false
	var head_on := absf(hit_normal.dot(car_fwd))
	if head_on < 0.68:
		return false
	var min_mps := 24.0 if kind == "wall" else 22.0
	return closing_mps >= min_mps


func start_immobilize(dur_s: float, kind: String) -> void:
	immobilize_t = maxf(immobilize_t, dur_s)
	immobilize_kind = kind
	if kind == "crash":
		major_crash_cd = maxf(major_crash_cd, dur_s + 2.5)


func _respawn_check(dt: float) -> void:
	if _walls.is_empty() or not racing or is_out():
		_slow_t = 0.0
		return
	var rc: Dictionary = _walls.respawn
	_slow_t = _slow_t + dt if model.speed() < float(rc.slow_speed_mps) else 0.0
	var in_water := track.terrain != null and not track.on_deck(model.pos) and track.terrain.is_water(model.pos.x, model.pos.y) and road_lat > track.road_width * 0.5 + 1.0
	var why := Respawn.reason(0.0 if free_roam else road_lat, in_water, false, _slow_t, rc)
	if free_roam and why == "" and track.terrain != null and not track.terrain.in_bounds(model.pos.x, model.pos.y):
		why = Respawn.reason(INF, false, false, 0.0, rc)
	if why == "":
		return
	respawn_reason = why
	if auto_respawn:
		respawn_to_road()


## Puts the car on the nearest road point facing forward and counts the respawn.
func respawn_to_road() -> void:
	var path: PathSamples = track.roads[road_i]
	var pose := Respawn.pose_on_path(path, road_idx, model.heading, road_i == 0)
	if track.raised != null:   # never on a ramp, a drop or just after one
		var spot := track.raised.safe_spot(pose.pos, Vector2(sin(float(pose.heading)), -cos(float(pose.heading))))
		if spot != pose.pos:
			pose = Respawn.pose_on_path(path, path.nearest_index(spot, -1), pose.heading, road_i == 0)
	model.reset(pose.pos, pose.heading)
	_settle()
	flipped_t = 0.0
	_land_wobble_t = 0.0
	scorer.break_chain()
	respawns += 1
	respawn_reason = ""
	_slow_t = 0.0
	_since_hit = 0.0
	stun_t = 0.0
	_kick = 0.0
	_shove = Vector2.ZERO
	_shove_t = 0.0
	_pair_id.fill(0)
	_pair_until.fill(-1.0)
	_free_pos = model.pos
	update_roads()
