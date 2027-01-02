class_name CarController
extends Node3D
## Visual wrapper around a VehicleSim. Ticked explicitly by the RaceDirector (fixed order,
## deterministic). All maths lives in scripts/logic/*; all numbers live in data/*.json.

var sim := VehicleSim.new()
var model: CarModel            # alias of sim.model (camera / HUD read it)
var ai: AIDriver               # null for the player
var is_player := false
var frozen := false
var car_id := 1
var wheel_look: Dictionary = {}   # the player's rims and tyres (WheelStyle); {} = as built
var tune: Dictionary = {}         # the player's own setup (CarSetup); {} = as built
var stats_override: CarStats    # player car with installed parts applied (null = stock roster car)
var kit: Dictionary = {}         # the whole-car kit worn, {} = Stock (cosmetic)
var stripe_color := Color(0, 0, 0, 0)   # livery stripe (garage paint); alpha 0 = none
var body_color: Variant = null  # Color override (suspect red, police white); null = roster colour
var paint_finish: Dictionary = {}   # shader finish & livery parameters from Paint.finish_for()
var underglow_id := ""              # player car only: equipped underglow neon id (data/underglow.json)
var _underglow: CarUnderglow
var police := false
var siren_on := false
var _player_siren: AudioStreamPlayer
var _siren_3d: AudioStreamPlayer3D
var _body_hidden := false
var health_max := 100.0         # a hunted racer starts with less
var vehicle := ""               # GDM-31: "police" or a traffic kind (VehicleModels) instead of the car's own model
var decals: Array = []          # the set on the car (DecalSet): the player's own, a rival's
var _blinkers: Array = []       # traffic only: the left and right indicator
var _paint := Color(0.5, 0.5, 0.5)
var smoke_max := 40
var _fx_scale := 1.0     # step-down: share of the smoke, sparks and dust
var driver_name := ""            # GDM-22: a named rival; the tag shows it instead of the car
var smoke_tint: Variant = null   # GDM-17: a smoke colour earned with the Driver Rank

var _stats: CarStats
var _tail_mat: StandardMaterial3D
var _head_mat: ShaderMaterial
var _head_lamps: Array[Vector3] = []   # exact [left, right] bulb origins in car-local space
var _bar_a: StandardMaterial3D
var _bar_b: StandardMaterial3D
var _smoke: CPUParticles3D
var _damage_level := 0
var dents := CarDamage.new()      # what its crashes did to the body
var _bumper: MeshInstance3D
var _hurt_smoke: CPUParticles3D
var _spark_t := 0.0
var gutter_side := 0.0          # ENV-18: +1 / -1 in a gutter on that side (live, or as recorded); 0 = out
var _gutter_lean := 0.0
var _scrape: CPUParticles3D     # sparks (dust on dirt) from the inside wheels
var _light_t := 0.0
var _length := 4.6
var _roof := 1.4
var _width := 1.9
var _flash_left := 0.0           # ENV-07 paint flash on contact
var _flash_mat: StandardMaterial3D
var _body_meshes: Array[MeshInstance3D] = []
var _extras: Array[MeshInstance3D] = []   # decals, badges, chrome name: no flash or damage overlay on their cut-outs
var _tag: Label3D                # rival name tag (flashes on contact)
var _tag_left := 0.0
var tag_on_hud := false          # GDM-27: the HUD shows this driver instead
var _tag_alpha := 1.0
var _lamps_seen := true          # false while the camera is behind: the body hides the front headlamps
const SEEN_HOLD_S := 0.3          # the rear-view mirror draws only some frames: a car seen just in it is not lost in between
var _unseen_s := 0.0             # > 0: out of every view, and set_seen(false) when it runs out
var _seen := true                # false while no camera sees this car: no body motion, sparks or light updates
const MAX_PITCH := 0.44          # rad (25 degrees) and 15: a bank or step beside the road does not tip the car over
const MAX_ROLL := 0.26
const TAG_MAX_M := 60.0          # name tags: hidden farther ahead than this and for cars behind the player
const TAG_EDGE := 0.15           # fade over this share of the screen width at the edges
const TAG_PIXEL := 0.00105       # Label3D pixel size at a 62 degree vertical field of view: about 38 px text on 1080
const FADE_NEAR_M := 6.0         # other cars dither away between these distances from the camera
const FADE_FAR_M := 11.0
var _lit := false                        # ENV-10: lamps on (the clock decides)
var light_nodes: Array[MeshInstance3D] = []   # volumetric headlight beams
var light_amount := 0.0                  # ENV-13: the lamps fading on (1) and off (0)
var _night := 0.0                        # the same for "lamps are lit", for the edge light on the player's car
var _snap_lights := true                 # the first look after setup() does not fade
var _spots: Array[SpotLight3D] = []      # the light that falls on the road
var _spots_on := false
var _edge: ShaderMaterial
var _edge_on: Array[BaseMaterial3D] = []
var _tail_at: Array = [Vector3(-0.6, 0.6, 2.1), Vector3(0.6, 0.6, 2.1)]   # tail lamps, left and right (ENV-14)
var _dark := false
static var _light_cache := {}            # bulb key -> beam ArrayMesh
static var _cone_mat: ShaderMaterial
var _blob: BlobShadow          # ENV-01: soft blob shadow on Medium and Low (real shadows on High)

# ENV-12 body motion (visual only; reads the car's motion, never writes it)
var motion := BodyMotion.new()
var _body: Node3D                # the part of the model that rolls and pitches
var _sway: Node3D                # the controller's own parts that roll with it (lamps, police bar)
var _front_wheels: Array = []
var _rear_wheels: Node3D
var _wheel_r := 0.33             # in the model's own units
var _vis := 1.0                  # model scale
var _prev_heading := 0.0
var _prev_speed := 0.0
var _vel_lag := Vector2.ZERO     # velocity a moment ago: what a hit took away
var _hits_seen := 0
var _respawns_seen := 0
var _hit_pending := false
var _kick_cd := 0.0
var _kick_cooldown := 0.25


func setup(track: Track, p_car_id: int, p_is_player: bool) -> void:
	car_id = p_car_id
	is_player = p_is_player
	model = sim.model
	sim.attach(track)
	apply_config()
	_build_visual()


## Re-reads Config (also called live by the tuning panel). Does not move the car.
func apply_config() -> void:
	_stats = stats_override if stats_override != null else Config.car(car_id)
	sim.configure(_stats, Config.physics, Config.surfaces)
	if is_player:
		model.steer_strength = float(Prefs.get_s("steer_strength"))   # rivals keep the value of physics.json
		CarSetup.apply(model, tune)
	smoke_max = int(Config.physics.get("perf", {}).get("smoke_max", 40))
	if _blob:
		_apply_blob()
	if _underglow != null:
		_underglow.set_quality(str(Prefs.get_s("quality")))
	if _smoke:
		_smoke.amount = maxi(smoke_max, 1)
		_apply_fx_caps()


func place(pose: Dictionary) -> void:
	sim.place(pose.pos, pose.heading)
	if vehicle != "":
		dents.clear()   # the next traffic car, not the same one again
	_apply_transform()
	_reset_motion()
	reset_physics_interpolation()


func tick_player(steer: float, handbrake: bool, fire_boost: bool, dt: float, brake: bool = false) -> void:
	if frozen:
		return
	sim.drive_player(steer, handbrake, fire_boost, dt, brake)
	_tick_gutter(sim.gutter.side if sim.gutter.active >= 0 else 0.0, dt)
	_apply_transform(dt)
	_tick_damage(dt)


func tick_ai(gap_m: float, dt: float) -> void:
	if frozen:
		return
	sim.drive_ai(ai, gap_m, dt)
	_tick_gutter(sim.gutter.side if sim.gutter.active >= 0 else 0.0, dt)
	_apply_transform(dt)
	_tick_damage(dt)


## Big Rework page 3, what damage looks like: dents and scratches where it was hit (CarDamage), a loose bumper, then
## smoke, then heavy smoke with sparks. The bumper is only on the player's car (draw calls); any car smokes.
func _tick_damage(dt: float) -> void:
	if sim.health == null:
		return
	dents.watch()
	var hp := sim.health.health
	if not dents.started:
		dents.start(car_id, float(CarHealth.config().max) - hp if is_player else 0.0)   # a hunted car only starts weaker
	var looks: Dictionary = CarHealth.config().looks
	var level := 0
	if hp < float(CarHealth.config().max):
		level = 1
		for key: String in ["dents", "smoke", "heavy"]:
			if hp <= float(looks[key]):
				level += 1
	if level != _damage_level:
		if level == 0:
			dents.clear()   # repaired
		_damage_level = level
		_show_damage(level)
	if level >= 4:
		_spark_t -= dt
		if _spark_t <= 0.0:
			_spark_t = 0.7
			spark_burst()


func _show_damage(level: int) -> void:
	if _bumper != null:
		_bumper.visible = level >= 2
	if _hurt_smoke != null:
		_hurt_smoke.emitting = level >= 3 and _seen
		_hurt_smoke.visible = _hurt_smoke.emitting   # an idle emitter would still cost a draw call
		_hurt_smoke.amount = _hurt_amount(level)


## The loose bumper, the damage smoke and the gutter sparks are made with the car and kept hidden: a first hit or a
## first gutter touch builds nothing.
func _build_contact_fx() -> void:
	if is_player:
		_bumper = MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.5, 0.14, 0.12)
		_bumper.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.08, 0.08, 0.09)
		_bumper.material_override = mat
		_bumper.position = Vector3(0.12, 0.32, _length * 0.5)
		_bumper.rotation = Vector3(0.0, 0.0, 0.14)   # hanging off at one end
		_bumper.visible = false
		_sway.add_child(_bumper)
	_hurt_smoke = _make_burst_emitter(Color(0.2, 0.2, 0.22, 0.5), 0.9, 1.0, 2.5, Vector3(0, 1.4, 0), 0.4, 0.9, true)
	_hurt_smoke.position = Vector3(0, 0.9, -_length * 0.33)   # from under the bonnet
	_hurt_smoke.one_shot = false   # _make_burst_emitter() has put it on the car
	_hurt_smoke.visible = false
	var fx: Dictionary = GutterFinder.config().fx
	var dirt := sim.track != null and sim.track.road_surface != "asphalt"
	_scrape = CPUParticles3D.new()
	_scrape.emitting = false
	_scrape.visible = false
	_scrape.local_coords = false
	_scrape.amount = 14 if dirt else 10
	_scrape.lifetime = 0.5 if dirt else 0.25
	_scrape.direction = Vector3(0, 0.6, 1)
	_scrape.spread = 35.0
	_scrape.initial_velocity_min = 2.0
	_scrape.initial_velocity_max = 5.0
	_scrape.gravity = Vector3(0, -3.0 if dirt else -14.0, 0)
	if dirt:
		_scrape.mesh = SmackFx.soft_dot(ViewRanges.debug_colour("sparks", Color.html(str(fx.dust))), float(fx.dust_m))
	else:
		_as_streaks(_scrape, Color.html(str(fx.spark)))
	add_child(_scrape)


## Sparks are thin flat streaks that lie along their flight.
func _as_streaks(e: CPUParticles3D, colour: Color) -> void:
	var sp: Dictionary = Config.feedback.get("sparks", {})
	var w := float(sp.streak_w_m) * 0.5
	var h := float(sp.streak_len_m) * 0.5
	e.mesh = SmackFx.flat_quad(Vector2(-w, -h), Vector2(w, -h), Vector2(w, h), Vector2(-w, h))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/spark_streak.gdshader")
	mat.set_shader_parameter("tint", ViewRanges.debug_colour("sparks", colour))
	e.material_override = mat
	e.particle_flag_align_y = true
	e.scale_amount_min = 0.7
	e.scale_amount_max = 1.3


## Every contact effect on for a few frames behind the loading screen (shaders compile there), then away again.
func warm_up(on: bool) -> void:
	for e: CPUParticles3D in [_smoke, _flame, _dust, _gravel, _sparks, _scrape, _hurt_smoke]:
		if e == null:
			continue
		if not on:
			e.restart()
		e.emitting = on
	for n: Node3D in [_bumper, _scrape, _hurt_smoke]:
		if n != null:
			n.visible = on
	if not on:
		_damage_level = 0   # the next damage tick shows what the car really has


## All cars share the race's smoke limit: the player's drift smoke first, the rest split five ways.
func _hurt_amount(level: int) -> int:
	var perf: Dictionary = Config.physics.get("perf", {})
	var share := (int(perf.get("smoke_total", 160)) - smoke_max) / 5
	return maxi(1, int(mini(24 if level >= 4 else 10, share) * _fx_scale))


func set_fx_scale(mult: float) -> void:
	if is_equal_approx(mult, _fx_scale):
		return
	_fx_scale = mult
	if _smoke:
		_smoke.amount = maxi(int(smoke_max * mult), 1)
	_apply_fx_caps()
	if _hurt_smoke != null:
		_hurt_smoke.amount = _hurt_amount(_damage_level)


## ENV-18: the body leans into the gutter and the inside wheels throw sparks, or dust on a dirt road.
func _tick_gutter(side: float, dt: float) -> void:
	var fx: Dictionary = GutterFinder.config().fx
	gutter_side = side
	var full := 0.0 if UiTheme.reduced_motion else deg_to_rad(float(fx.lean_deg))
	_gutter_lean = move_toward(_gutter_lean, -side * full, deg_to_rad(float(fx.lean_deg)) * dt / float(fx.lean_s))
	if _scrape != null:
		_scrape.emitting = _seen and side != 0.0 and model.speed() > 1.0
		_scrape.visible = _scrape.emitting   # an idle emitter would still cost a draw call
		if side != 0.0:
			_scrape.position = Vector3(side * 0.85, 0.12, _length * 0.3)


## GDM-21: poses the car from a recording, for the visuals only (nothing is simulated). `rate` is the playback speed of the
## particles (0 = paused); `cut` is a seek: old particles go and the car does not glide to the new spot.
func show_pose(pos: Vector2, heading: float, vel: Vector2, steer: float, flags: int, rate: float, cut: bool) -> void:
	var jumped := model.pos.distance_to(pos) > float(Config.feedback.get("replay", {}).get("snap_m", 8.0))   # a recorded respawn
	visible = flags & RaceRecording.AWAY == 0
	model.pos = pos
	model.heading = heading
	model.vel = vel
	model.drifting = flags & RaceRecording.DRIFT != 0
	model.beta = atan2(vel.dot(Vector2(cos(heading), sin(heading))), vel.dot(Vector2(sin(heading), -cos(heading)))) if vel.length() > model.min_slip_speed else 0.0
	sim.steer = steer
	sim.braking = flags & RaceRecording.BRAKE != 0
	sim.nitrous.active_left = 1.0 if flags & RaceRecording.BOOST != 0 else 0.0
	model.gearbox.follow(vel.length() / maxf(model.top_speed, 0.1))
	sim.update_roads()   # which surface the dust belongs to
	# recordings store no height: it is flown again from the positions
	var step_dt := rate * get_physics_process_delta_time()
	if cut or jumped:
		sim.air.reset()
	if sim.track.terrain != null and (cut or step_dt > 0.0):
		sim.air.follow(sim.track.height_at, pos, step_dt, sim.track.raised)
	for e: CPUParticles3D in [_smoke, _flame, _dust, _gravel, _sparks, _scrape]:
		if e == null:
			continue
		if cut:
			e.restart()
			e.emitting = false
		e.speed_scale = rate
	var side := 1.0 if flags & RaceRecording.GUTTER_R != 0 else (-1.0 if flags & RaceRecording.GUTTER_L != 0 else 0.0)
	_tick_gutter(side, 1.0 if cut else rate * get_physics_process_delta_time())
	_apply_transform(0.0 if cut else rate * get_physics_process_delta_time())
	if cut or jumped:
		_reset_motion()
	if cut:
		reset_physics_interpolation()


func _process(dt: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= dt
		var k := clampf(_flash_left / maxf(float(Config.feedback.get("flash", {}).get("paint_s", 0.25)), 0.01), 0.0, 1.0)
		_flash_mat.albedo_color.a = 0.65 * k
		if _flash_left <= 0.0:
			for m in _body_meshes:
				m.material_overlay = null
	if _tag_left > 0.0:
		_tag_left -= dt
		if _tag_left <= 0.0 and _tag != null:
			_tag.modulate = Color(UiTheme.WHITE, _tag_alpha)
			_tag.scale = Vector3.ONE
	if not police and _flash_left <= 0.0 and _tag_left <= 0.0:
		set_process(false)
	if police and _bar_a != null and siren_on:
		_light_t += dt
		var a := int(_light_t * 6.0) % 2 == 0
		_bar_a.emission_energy_multiplier = 5.0 if a else 0.2
		_bar_b.emission_energy_multiplier = 0.2 if a else 5.0


## (height, pitch, roll) of a car standing on the ground. ground(p: Vector2) -> height; half_len and half_w reach to its
## wheels. +pitch lifts the nose, +roll lifts the right side.
static func ground_pose(ground: Callable, pos: Vector2, heading: float, half_len: float, half_w: float) -> Vector3:
	var fwd := Vector2(sin(heading), -cos(heading)) * half_len
	var right := Vector2(cos(heading), sin(heading)) * half_w
	var front := float(ground.call(pos + fwd))
	var rear := float(ground.call(pos - fwd))
	return Vector3((front + rear) * 0.5,
		clampf(atan2(front - rear, half_len * 2.0), -MAX_PITCH, MAX_PITCH),
		clampf(atan2(float(ground.call(pos + right)) - float(ground.call(pos - right)), half_w * 2.0), -MAX_ROLL, MAX_ROLL))


## `dt` > 0 also moves the body and wheels on.
var _dip := 0.0   # seconds left of the short dip after a landing


func _apply_transform(dt: float = 0.0) -> void:
	var stand := ground_pose(sim.track.height_at, model.pos, model.heading, _length * 0.31, _length * 0.17)
	# the road is drawn a little above the ground it follows
	var on_road := clampf(sim.track.road_width * 0.5 + 1.0 - sim.road_lat, 0.0, 1.0)
	var y := stand.x
	var pitch := stand.y
	var roll := stand.z
	var climb := clampf(atan2(sim.air.vz, maxf(model.speed(), 8.0)), -0.35, 0.35)
	if sim.air.airborne:
		y = sim.air.y
		pitch = sim.air.air_pitch
		roll = sim.air.air_roll
	elif sim.air.flipped:
		y = sim.air.y + 0.55
		pitch = sim.air.air_pitch
		roll = sim.air.air_roll
	elif sim.track.raised != null:   # the front wheels hang over a lip before the car falls
		y = maxf(y, sim.air.y)
		if absf(pitch) > 0.25:
			pitch = climb
	if sim.air.landed_s > 0.1:
		_dip = 0.24 if sim.air.landing_quality == "sloppy" else 0.18
		spark_burst(Color(0.62, 0.56, 0.46))
	_dip = maxf(_dip - dt, 0.0)
	var dip_off := sin(_dip / 0.24 * PI) * (0.18 if sim.land_quality == "sloppy" else 0.13)
	position = Vector3(model.pos.x, y + sim.air.bounce_y + (Track.ROAD_Y + Track.ROAD_LIFT) * on_road - dip_off, model.pos.y)
	rotation = Vector3(pitch, -model.heading, roll)
	# Subtle blink during post-crash recovery ghosting (never unhides cockpit-hidden body).
	if not _body_hidden and _body != null:
		if sim.ghost_t > 0.0 and is_player:
			_body.visible = int(Time.get_ticks_msec() / 90) % 2 == 0
		elif not _body.visible:
			_body.visible = true
	if _unseen_s > 0.0:
		_unseen_s -= dt
		if _unseen_s <= 0.0:
			set_seen(false)
	if _seen:
		_move_body(dt)
	_apply_tail()
	var fx := DriftScorer.fx_strength(model.slip_deg(), model.drifting, Config.feedback.get("vfx", {}).get("drift_fx", {}))
	if _smoke:
		_smoke.emitting = fx > 0.0 and smoke_max > 0
		if fx > 0.0:   # bigger angle, bigger puffs
			var feel := 1.0 - 0.4 * model.understeering + 0.6 * model.oversteer_warn   # thin when it washes wide, thick before the spin
			_smoke.scale_amount_min = 0.35 * fx * feel
			_smoke.scale_amount_max = 0.7 * fx * feel
	if _flame:
		_flame.emitting = sim.nitrous.is_active() and _flame_cap > 0
	# MAP-03: dirt throws dust and gravel while the car is moving; both emitters are capped by the quality preset.
	var road := RoadTypes.info(sim.road_type)
	var dust := str(road.dust)
	if _dust and sim.road_type != _dust_type and dust != "":
		_dust_type = sim.road_type
		((_dust.mesh as PrimitiveMesh).material as StandardMaterial3D).albedo_color = Color.html(dust)
	var on_dirt := (sim.surface_name == "dirt" or dust != "") and model.speed() > 6.0
	if _dust:
		_dust.emitting = on_dirt and _dust_cap > 0
	if _gravel:
		_gravel.emitting = on_dirt and fx > 0.0 and _gravel_cap > 0


func _apply_tail() -> void:
	if _tail_mat == null:
		return
	_tail_mat.emission_energy_multiplier = tail_energy()
	dents.glow(_tail_mat.emission_energy_multiplier)


## Brake lights stay bright (and pass the glow threshold) while the handbrake or the brake is held, lights on or off.
func tail_energy() -> float:
	if not _lit:
		return 4.0 if sim.braking else 0.4
	var lt: Dictionary = Config.feedback.get("lights", {})
	if sim.braking:
		return float(lt.get("tail_glow_braking", 6.0))
	return float(lt.get("tail_glow_idle", 0.8)) * light_amount


## ENV-10: headlamps, beams and the idle tail lights on or off. They fade there in tick_lights().
## Chase films: tyre or engine smoke on demand.
func film_smoke(on: bool) -> void:
	if _smoke == null:
		if not on:
			return
		_build_smoke()
		_smoke.amount = maxi(smoke_max, 1)
	_smoke.emitting = on


## A police car's light bar and siren audio, on or off.
func set_siren(on: bool, with_audio: bool = true) -> void:
	if not police:
		siren_on = false
		return
	siren_on = on
	if _bar_a != null:
		set_process(on or _flash_left > 0.0 or _tag_left > 0.0)
		if not on:
			_bar_a.emission_energy_multiplier = 0.2
			_bar_b.emission_energy_multiplier = 0.2
	if not with_audio:
		stop_siren_audio()
		return
	if is_player:
		if on:
			if _player_siren == null:
				_player_siren = AudioStreamPlayer.new()
				_player_siren.bus = "SFX"
				_player_siren.stream = AudioManager.load_sound("siren_loop")
				_player_siren.volume_db = -13.0
				add_child(_player_siren)
			if _player_siren.stream != null and not _player_siren.playing:
				_player_siren.play()
		elif _player_siren != null and _player_siren.playing:
			_player_siren.stop()
	else:
		if on:
			if _siren_3d == null:
				_siren_3d = AudioStreamPlayer3D.new()
				_siren_3d.bus = "SFX"
				_siren_3d.stream = AudioManager.load_sound("siren_loop")
				_siren_3d.unit_size = 7.0
				_siren_3d.max_distance = 105.0
				_siren_3d.volume_db = -11.0
				add_child(_siren_3d)
			if _siren_3d.stream != null and not _siren_3d.playing:
				_siren_3d.play()
		elif _siren_3d != null and _siren_3d.playing:
			_siren_3d.stop()


func set_siren_ducked(ducked: bool) -> void:
	if _player_siren != null:
		_player_siren.volume_db = -25.0 if ducked else -13.0
	if _siren_3d != null:
		_siren_3d.volume_db = -23.0 if ducked else -11.0


func stop_siren_audio() -> void:
	if _player_siren != null and _player_siren.playing:
		_player_siren.stop()
	if _siren_3d != null and _siren_3d.playing:
		_siren_3d.stop()


func set_lights(on: bool) -> void:
	_lit = on
	if _snap_lights:
		tick_lights(1000.0)


func set_seen(seen: bool) -> void:
	if seen == _seen:
		return
	_seen = seen
	for e: CPUParticles3D in [_hurt_smoke, _scrape]:
		if e != null:
			e.visible = false
			e.emitting = false
	if not seen:
		return
	if _hurt_smoke != null:
		_hurt_smoke.emitting = _damage_level >= 3
		_hurt_smoke.visible = _hurt_smoke.emitting
	_reset_motion()
	_snap_lights = true   # the lamps come back as they should be now, without a fade
	tick_lights(0.0)


## ENV-13: fades the lamps, the light on the road and the edge light toward where they should be. Called every tick.
func tick_lights(dt: float) -> void:
	if not _seen:
		return
	var want := 1.0 if _lit and not _dark else 0.0
	var want_night := 1.0 if _lit else 0.0
	if light_amount == want and _night == want_night and not _snap_lights:
		return
	var step := dt / maxf(float(Config.feedback.get("lights", {}).get("fade_s", 0.45)), 0.01)
	light_amount = move_toward(light_amount, want, step)
	_night = move_toward(_night, want_night, step)
	_snap_lights = false
	_show_lights()


func _show_lights() -> void:
	var lt: Dictionary = Config.feedback.get("lights", {})
	var a := smoothstep(0.0, 1.0, light_amount)
	if _body != null:
		CarGlb.raise_lamps(_body.get_parent() as Node3D, a)   # pop-up lamps
	if _head_mat != null:
		_head_mat.set_shader_parameter("amount", a)
	for n in light_nodes:
		n.visible = light_amount > 0.0
		n.set_instance_shader_parameter("amount", a)
	for l in _spots:
		l.visible = _spots_on and light_amount > 0.0
		l.light_energy = float(lt.get("spot_energy", 20.0)) * a
	if _edge != null:
		_edge.set_shader_parameter("strength", smoothstep(0.0, 1.0, _night) * lerpf(float(lt.get("edge_dark", 0.6)), float(lt.get("edge_lit", 0.2)), a))
		for m in _edge_on:
			m.next_pass = _edge if _night > 0.0 else null
	_apply_tail()


## ENV-13: whether this car's headlights are a real light on the road (the player's always; the nearest rivals on High).
func set_road_light(on: bool) -> void:
	if on == _spots_on and (not on or not _spots.is_empty()):
		return
	_spots_on = on
	var lt: Dictionary = Config.feedback.get("lights", {})
	if on and _spots.is_empty():
		var low := str(Prefs.get_s("quality")) == "low"
		var origins: Array[Vector3] = []
		if low:
			origins.append((_head_lamps[0] + _head_lamps[1]) * 0.5)
		else:
			origins.append(_head_lamps[0])
			origins.append(_head_lamps[1])
		var base_down := float(lt.get("spot_down_deg", 5.0))
		var base_toe := float(lt.get("spot_toe_deg", 6.0))
		for p: Vector3 in origins:
			var l := SpotLight3D.new()
			l.position = p + Vector3(0.0, 0.0, -0.05)
			var down_deg := clampf(base_down * (p.y / 0.95), 2.2, 7.0)
			var toe_deg := 0.0 if low else -clampf(p.x, -0.9, 0.9) * base_toe
			l.rotation_degrees = Vector3(-down_deg, toe_deg, 0.0)
			l.light_color = Color.html(str(lt.get("spot_color", "#FFE9C4")))
			l.spot_range = float(lt.get("spot_range_low_m" if low else "spot_range_m", 80.0))
			l.spot_angle = float(lt.get("spot_angle_deg", 27.0))
			l.spot_angle_attenuation = float(lt.get("spot_edge", 0.9))
			l.spot_attenuation = float(lt.get("spot_falloff", 0.6))
			l.light_specular = 0.05
			l.shadow_enabled = false
			add_child(l)
			_spots.append(l)
	for n in light_nodes:
		n.set_instance_shader_parameter("haze", float(lt.get("haze_real" if on else "haze", 0.4)))
		n.set_instance_shader_parameter("pool", 0.0 if on else 1.0)
	_show_lights()


## Exact left and right headlight bulb origins in car-local space.
func head_lamps() -> Array[Vector3]:
	return _head_lamps


## Where a tail lamp is in the world: 0 left, 1 right (ENV-14).
func tail_lamp(k: int) -> Vector3:
	return global_transform * ((_sway.transform if _sway != null else Transform3D.IDENTITY) * (_tail_at[k] as Vector3))


## Tracks whether the camera is ahead of the car. Actual bulb lenses are part of the body mesh and self-occlude from behind.
func face_lamps(cam_pos: Vector3) -> void:
	if not _seen:
		return
	var fwd := Vector2(sin(model.heading), -cos(model.heading))
	_lamps_seen = (Vector2(cam_pos.x, cam_pos.z) - model.pos).dot(fwd) > 0.0


## GDM-34: for a camera inside the car. The beams, the light on the road and the shadow stay.
func hide_body(on: bool) -> void:
	_body_hidden = on
	for mi in _body_meshes + _extras:
		if is_instance_valid(mi):
			mi.visible = not on
	for l in find_children("*", "Label3D", true, false):
		(l as Label3D).visible = not on


## -1 left, +1 right, 2 hazard (both), 0 off.
func show_blinker(side: int) -> void:
	if _blinkers.is_empty():
		return
	var lit := int(Time.get_ticks_msec() / 330) % 2 == 0
	(_blinkers[0] as Node3D).visible = (side < 0 or side == 2) and lit
	(_blinkers[1] as Node3D).visible = (side > 0 or side == 2) and lit


## Light smoke on a stopped knocked traffic car, reusing the pooled damage smoke emitter.
func set_hazard_smoke(on: bool) -> void:
	if _hurt_smoke == null or _damage_level >= 3:
		return
	var want := on and _seen
	if _hurt_smoke.emitting == want and _hurt_smoke.visible == want:
		return
	_hurt_smoke.emitting = want
	_hurt_smoke.visible = want
	if want:
		_hurt_smoke.amount = _hurt_amount(3)


## Kicks this car's body wobble along world direction `world_dir` (respects reduced motion in BodyMotion).
func wobble_hit(world_dir: Vector2, closing: float) -> void:
	var fwd := Vector2(sin(model.heading), -cos(model.heading))
	var right := Vector2(-fwd.y, fwd.x)
	motion.kick(Vector2(world_dir.dot(right), world_dir.dot(fwd)), closing)


## A crash leaves its mark. world_dir: towards the thing that was hit. Modes without health leave no marks either.
func take_dent(world_dir: Vector2, mps: float) -> void:
	if sim.health == null and vehicle == "":
		return
	var fwd := Vector2(sin(model.heading), -cos(model.heading))
	dents.hit(Vector2(world_dir.dot(Vector2(-fwd.y, fwd.x)), world_dir.dot(fwd)), mps)
	if is_player:
		CarDamage.kept[car_id] = dents.hits


func length_m() -> float:
	return _length


func roof_m() -> float:
	return _roof


func width_m() -> float:
	return _width


## Police light bar flash state: -1.0 when off, 1.0 when red is lit, 0.0 when blue is lit.
func siren_phase() -> float:
	if not police or _bar_a == null:
		return -1.0
	if _bar_a.emission_energy_multiplier <= 1.0 and _bar_b.emission_energy_multiplier <= 1.0:
		return -1.0
	return 1.0 if _bar_a.emission_energy_multiplier > _bar_b.emission_energy_multiplier else 0.0


## Samples 5 slices of the car's own bonnet from windscreen to nose in eye space (call before hide_body).
func sample_bonnet(eye_y: float, eye_z: float) -> Array:
	var inv := global_transform.affine_inverse()
	var z_start := -_length * 0.14
	var z_end := -_length * 0.49
	var n_slices := 5
	var tops := PackedFloat32Array()
	var hws := PackedFloat32Array()
	tops.resize(n_slices)
	hws.resize(n_slices)
	tops.fill(-INF)
	hws.fill(0.0)
	var span := maxf(absf(z_end - z_start), 0.1)
	for mi in _body_meshes:
		if not is_instance_valid(mi) or mi.mesh == null:
			continue
		var xf := inv * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for v: Vector3 in verts:
				var p := xf * v
				if p.z > z_start + 0.08 or p.z < z_end - 0.08 or p.y > _roof * 0.85 or p.y < 0.25:
					continue
				var idx := clampi(roundi((z_start - p.z) / span * float(n_slices - 1)), 0, n_slices - 1)
				if absf(p.x) < _width * 0.42:
					tops[idx] = maxf(tops[idx], p.y)
				if p.y > 0.35:
					hws[idx] = maxf(hws[idx], absf(p.x))
	var out: Array = []
	for i in n_slices:
		if tops[i] <= -1e8 or hws[i] < 0.25:
			continue
		var z_car := lerpf(z_start, z_end, float(i) / float(n_slices - 1))
		out.append({"z": z_car - eye_z, "y": tops[i] - eye_y, "hw": clampf(hws[i] * 0.92, 0.35, 1.05)})
	return out


func paint_color() -> Color:
	return _paint


## The highest point of the car's middle from the nose back to `share` of its length ahead of the centre: over the bonnet.
func top_ahead(share: float) -> float:
	var top := 0.0
	var inv := global_transform.affine_inverse()
	for mi in _body_meshes:
		var xf := inv * mi.global_transform
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p := xf * v
				if absf(p.x) < 0.75 and p.z < -_length * (share + 0.03):
					top = maxf(top, p.y)
	return clampf(top, 0.6, 1.5)


func is_dark() -> bool:
	return _dark


## GDM-15: the driver's own lights off: no lamps, beams or idle tail lights. The edge light keeps the car readable.
func set_dark(dark: bool) -> void:
	_dark = dark


# --- ENV-12 body motion ----------------------------------------------------------

## Body level, wheels straight: after place(), a seek or a respawn.
func _reset_motion() -> void:
	motion.reset()
	_prev_heading = model.heading
	_prev_speed = model.speed()
	_vel_lag = model.vel
	_hits_seen = sim.wall_hits + sim.car_bumps
	_respawns_seen = sim.respawns
	_hit_pending = false
	_kick_cd = 0.0
	_pose_body()


func _move_body(dt: float) -> void:
	if sim.respawns != _respawns_seen:
		_reset_motion()
		return
	if dt <= 0.0:
		return
	motion.reduced = UiTheme.reduced_motion
	var fwd := Vector2(sin(model.heading), -cos(model.heading))
	var spd := model.speed()
	var hits := sim.wall_hits + sim.car_bumps
	_kick_cd -= dt
	if (_hit_pending or hits > _hits_seen) and _kick_cd <= 0.0:
		var lost := _vel_lag - model.vel
		motion.kick(Vector2(lost.dot(Vector2(-fwd.y, fwd.x)), lost.dot(fwd)), lost.length())
		take_dent(lost, lost.length())
		_kick_cd = _kick_cooldown
	_hit_pending = false
	_hits_seen = hits
	motion.tick(model.vel.dot(fwd), wrapf(model.heading - _prev_heading, -PI, PI) / dt, (spd - _prev_speed) / dt,
		sim.steer, sim.nitrous.is_active(), _wheel_r * _vis, dt, model.beta if model.drifting else 0.0, model.nose_load)
	_prev_heading = model.heading
	_prev_speed = spd
	_vel_lag = _vel_lag.lerp(model.vel, 1.0 - exp(-dt / 0.08))
	_pose_body()


func _pose_body() -> void:
	if _body == null:
		return
	var tilt := Basis.from_euler(Vector3(motion.pitch, 0.0, motion.roll + _gutter_lean))
	_body.transform = _about_axle(tilt, _wheel_r)
	_sway.transform = _about_axle(tilt, _wheel_r * _vis)
	for w: Node3D in _front_wheels:
		w.rotation = Vector3(-motion.spin, -motion.steer, 0.0)
	if _rear_wheels != null:
		_rear_wheels.rotation = Vector3(-motion.spin, 0.0, 0.0)


## Turns about the point `h` above the ground (axle height), so the wheel arches do not slide off the wheels.
static func _about_axle(tilt: Basis, h: float) -> Transform3D:
	var pivot := Vector3(0.0, h, 0.0)
	return Transform3D(tilt, pivot - tilt * pivot)


# --- model (roster GLB, placeholder kit for specials) ----------------------------

func _glow(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col.darkened(0.5)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.4
	return m


func _build_visual() -> void:
	var override: Variant = Color.WHITE if police else body_color
	var node: Node3D = VehicleModels.instance(vehicle, body_color if body_color is Color else Color(0.8, 0.8, 0.8)) if vehicle != "" else CarModels.instance_for(car_id, Config.car_models, override, kit, stripe_color, decals)
	add_child(node)
	if not paint_finish.is_empty():
		CarGlb.apply_finish(node, paint_finish)
	WheelStyle.apply(node, wheel_look)
	_paint = node.get_meta("paint", override if override is Color else Color(0.5, 0.5, 0.5))
	_body = node.get_meta("body", null)   # hand-made scenes have no rig and stay rigid
	_front_wheels = node.get_meta("front_wheels", [])
	_rear_wheels = node.get_meta("rear_wheels") if node.has_meta("rear_wheels") else null
	_wheel_r = float(node.get_meta("wheel_r", _wheel_r))
	_vis = node.scale.x
	_sway = Node3D.new()
	add_child(_sway)
	var bm_cfg: Dictionary = Config.feedback.get("body_motion", {})
	motion.configure(bm_cfg)
	_kick_cooldown = float(bm_cfg.get("kick_cooldown_s", _kick_cooldown))
	_tail_mat = node.get_meta("tail_mat", null)
	_head_mat = node.get_meta("head_mat", null) as ShaderMaterial
	_blinkers = node.get_meta("blinkers", [])
	_length = float(node.get_meta("length", 4.6))
	_roof = float(node.get_meta("roof_y", 1.4))
	_width = float(node.get_meta("width", 1.9))
	_head_lamps.clear()
	var raw_hl: Variant = node.get_meta("head_lamps", [])
	if raw_hl is Array:
		for p: Variant in raw_hl:
			if p is Vector3:
				_head_lamps.append(p as Vector3)
	if _head_lamps.size() < 2:
		_head_lamps = [Vector3(-_width * 0.3, 0.62, -_length * 0.5), Vector3(_width * 0.3, 0.62, -_length * 0.5)]
	_blob = BlobShadow.new()
	_blob.setup(_length)
	add_child(_blob)
	_apply_blob()
	var is_pol := police or (_stats != null and _stats.police_car)
	if is_pol and node.has_meta("bar"):
		_bar_a = node.get_meta("bar")[0]
		_bar_b = node.get_meta("bar")[1]
	elif is_pol:
		var bar := VehicleModels.lightbar_node(clampf(float(node.get_meta("width", 1.75)) * 0.64, 0.95, 1.24))
		bar.position = Vector3(0.0, float(node.get_meta("roof_y", 1.4)) - 0.01, 0.04)
		_sway.add_child(bar)
		var pair: Array = bar.get_meta("bar")
		_bar_a = pair[0]
		_bar_b = pair[1]
	set_process(is_pol)
	# contact flash covers the whole car (kit and wheels too); rim light the car's own parts
	for ch in node.find_children("*", "MeshInstance3D", true, false):
		var mi := ch as MeshInstance3D
		if mi.name in [&"Decals", &"Badges", &"TrunkName"]:
			_extras.append(mi)
			continue
		_body_meshes.append(mi)
		if mi.get_parent() != node and mi.get_parent() != _body:
			continue   # the kit shares the paint and keeps its own trim
		var mats: Array = [mi.material_override]
		for s in mi.mesh.get_surface_count():
			mats.append(mi.get_surface_override_material(s))   # GLB cars: paint, tail lamps, rest
		for mat: Variant in mats:
			var bm := mat as StandardMaterial3D
			if bm != null:
				bm.rim_enabled = true   # rim light on the sun side (race only: the garage preview has its own world and the rim hides the body there)
				bm.rim = 0.5
				bm.rim_tint = 0.5
	_build_sparks()
	if is_player:
		_build_smoke()
		_build_fx()
	else:
		_build_name_tag(node)
	if not is_player:   # far off it is one mesh, and off screen it does next to nothing
		_body_meshes.append(CarFar.fit(node, float(Config.physics.get("perf", {}).get("opponent_detail_m", 60.0))))
		set_camera_fade(true)
		var watch := VisibleOnScreenNotifier3D.new()
		watch.aabb = AABB(Vector3(-3.0, -0.5, -3.0), Vector3(6.0, 3.0, 6.0))
		watch.screen_entered.connect(func() -> void:
			_unseen_s = 0.0
			set_seen(true))
		watch.screen_exited.connect(func() -> void: _unseen_s = SEEN_HOLD_S)
		add_child(watch)
	_trim_parts(node)
	_build_night_lights(node)
	_find_tail_lamps(node)
	if is_player:
		_build_edge()
		set_road_light(true)
		if underglow_id != "":
			_underglow = CarUnderglow.new()
			_underglow.name = "Underglow"
			_underglow.setup(underglow_id, _width, _length, true, str(Prefs.get_s("quality")))
			add_child(_underglow)
	_build_contact_fx()
	dents.fit(node)   # after CarFar, which reads the materials as built
	if not is_player:
		set_camera_fade(true)
	set_lights(sim.track != null and sim.track.night)


func _light_box(pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 0.28, 0.45)
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	_sway.add_child(mi)


const SMALL_PARTS_M := 35.0   # badges and decals are a few pixels beyond this


## Badges, decals and the boot name stop drawing on far cars; the wheels sit under the body and add nothing to its shadow.
func _trim_parts(node: Node3D) -> void:
	for n in node.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if g.name in [&"Decals", &"Badges", &"TrunkName"]:
			g.visibility_range_end = SMALL_PARTS_M
			g.visibility_range_end_margin = 3.0
		elif str(g.name).begins_with("Wheel"):
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## One capped low-poly smoke emitter at the rear axle (GDM-05 smoke). Amount is the hard cap.
func _build_smoke() -> void:
	_smoke = CPUParticles3D.new()
	_smoke.amount = smoke_max
	_smoke.lifetime = 0.8
	_smoke.emitting = false
	_smoke.local_coords = false
	_smoke.position = Vector3(0, 0.5, _length * 0.38)
	_smoke.direction = Vector3(0, 1, 0.5)
	_smoke.spread = 35.0
	_smoke.initial_velocity_min = 1.5
	_smoke.initial_velocity_max = 3.5
	_smoke.gravity = Vector3(0, 0.8, 0)
	_smoke.scale_amount_min = 0.35
	_smoke.scale_amount_max = 0.7
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1, 0.0))
	_smoke.scale_amount_curve = sc
	var puff := SphereMesh.new()   # low-poly puff
	puff.radius = 1.0
	puff.height = 2.0
	puff.radial_segments = 6
	puff.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.92, 0.92, 0.28)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fade_near_camera(mat)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if smoke_tint is Color:
		mat.albedo_color = Color(smoke_tint as Color, 0.32)
	if _stats != null and _stats.turbo_tier >= 4:   # Drift Wizard: glowing cyan to violet smoke (additive, same particle cap)
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color.WHITE
		var g := Gradient.new()
		g.set_color(0, Color(0.55, 0.95, 1.0, 0.4))
		g.set_color(1, Color(0.65, 0.3, 1.0, 0.0))
		_smoke.color_ramp = g
	puff.material = mat
	_smoke.mesh = puff
	add_child(_smoke)


# --- SYS-05 VFX: boost flame and spark bursts (player car only, pooled emitters, caps from the quality preset) ---

var _flame: CPUParticles3D
var _sparks: CPUParticles3D
var _spark_full := 1             # the most sparks one burst may have; spark_burst() lowers _sparks.amount for a light hit
var _flame_cap := 20
var _spark_cap := 12
var _crash_spark_cap := 12
var _dust: CPUParticles3D
var _dust_type := ""     # the road type the dust is coloured for
var _gravel: CPUParticles3D
var _dust_cap := 0
var _gravel_cap := 0


## Impact sparks on every car (the player and the rivals, so AI-versus-AI contact shows). Rivals use a small pool.
func _build_sparks() -> void:
	_sparks = CPUParticles3D.new()
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.explosiveness = 1.0
	_sparks.local_coords = false
	_sparks.lifetime = 0.4
	_sparks.position = Vector3(0, 0.4, 0)
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 70.0
	_sparks.initial_velocity_min = 4.0
	_sparks.initial_velocity_max = 8.0
	_sparks.gravity = Vector3(0, -14.0, 0)
	_as_streaks(_sparks, _wall_spark())
	add_child(_sparks)
	_apply_fx_caps()


## Rival name tag: a billboard above the car. It flashes when the car is hit.
func _build_name_tag(node: Node3D) -> void:
	_tag = Label3D.new()
	_tag.text = driver_name if driver_name != "" else _stats.display_name
	_tag.font_size = 40
	_tag.pixel_size = TAG_PIXEL
	_tag.fixed_size = true   # the same small size on screen at any distance
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.shaded = false
	_tag.outline_size = 8
	_tag.outline_modulate = UiTheme.INK
	_tag.modulate = UiTheme.WHITE
	_tag.position = Vector3(0, float(node.get_meta("roof_y", 1.5)) + 1.4, 0)
	add_child(_tag)


## A see-through puff fades out as it nears the camera, so it never covers the view.
static func _fade_near_camera(mat: BaseMaterial3D) -> void:
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 4.0
	mat.distance_fade_max_distance = 11.0


## Updates underglow brightness for night/fog and quality (Low disables night/fog boost and omni light).
func set_underglow_env(quality: String, night_amount: float, weather: String) -> void:
	if _underglow != null:
		_underglow.set_environment(quality, night_amount, weather)


## Traffic draw distance: caps the far LOD mesh inside the fog plane so traffic fades out smoothly instead of popping.
func set_draw_distance(far_m: float) -> void:
	var cap := maxf(far_m, 40.0)
	for mi in _body_meshes:
		if not is_instance_valid(mi):
			continue
		if mi.visibility_range_end <= 0.0 or mi.has_meta("_traffic_far"):
			mi.set_meta("_traffic_far", true)
			mi.visibility_range_end = cap
			mi.visibility_range_end_margin = 20.0


## Rival and traffic cars between the camera and the player dither away. Off for replay cameras that sit close to a car.
func set_camera_fade(on: bool) -> void:
	var fade := Vector2(FADE_NEAR_M, FADE_FAR_M) if on else Vector2.ZERO
	for mi in _body_meshes:
		var dithers := false
		for s in mi.mesh.get_surface_count():
			var raw := mi.get_active_material(s)
			if raw is BaseMaterial3D:
				var mat := raw as BaseMaterial3D
				mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER if on else BaseMaterial3D.DISTANCE_FADE_DISABLED
				mat.distance_fade_min_distance = FADE_NEAR_M
				mat.distance_fade_max_distance = FADE_FAR_M
			elif raw is ShaderMaterial and _shader_has_fade((raw as ShaderMaterial).shader):
				dithers = true
		if dithers:   # the paint and trim shaders dither with an instance uniform
			mi.set_instance_shader_parameter("cam_fade", fade)
	for mi in _extras:   # their own shaders dither the same way
		mi.set_instance_shader_parameter("fade", fade)


static var _fade_shaders := {}   # Shader -> bool

static func _shader_has_fade(shader: Shader) -> bool:
	if shader == null:
		return false
	if not _fade_shaders.has(shader):
		_fade_shaders[shader] = shader.code.contains("instance uniform vec2 cam_fade")
	return _fade_shaders[shader]


## 0..1: how visible a name tag is. ahead = metres in front of the player, dist = metres from the player, at = its place
## on screen.
static func tag_alpha(ahead: float, dist: float, at: Vector2, view: Vector2) -> float:
	if ahead <= 0.0 or dist > TAG_MAX_M:
		return 0.0
	var edge := minf(minf(at.x, view.x - at.x), minf(at.y, view.y - at.y))
	return clampf(edge / (view.x * TAG_EDGE), 0.0, 1.0)


## A fixed-size Label3D still grows when the field of view narrows (replay TV), so its pixel size follows the view.
static func tag_pixel_size(vertical_fov: float) -> float:
	return TAG_PIXEL * tan(deg_to_rad(vertical_fov) * 0.5) / tan(deg_to_rad(31.0))


## Shows, fades and sizes this car's name tag for the camera. always_ahead: a replay camera that does not follow the
## player hides no car for being behind.
func update_tag(cam: Camera3D, player_pos: Vector2, player_heading: float, always_ahead: bool = false) -> void:
	if _tag == null:
		return
	var rel := model.pos - player_pos
	var ahead := 1.0 if always_ahead else rel.dot(Vector2(sin(player_heading), -cos(player_heading)))
	var view := cam.get_viewport().get_visible_rect().size
	var at := _tag.global_position
	_tag_alpha = 0.0 if cam.is_position_behind(at) else tag_alpha(ahead, rel.length(), cam.unproject_position(at), view)
	_tag.visible = _tag_alpha > 0.01 and not tag_on_hud
	_tag.modulate.a = _tag_alpha
	_tag.outline_modulate.a = _tag_alpha
	var vfov := cam.fov
	if cam.keep_aspect == Camera3D.KEEP_WIDTH:
		vfov = rad_to_deg(2.0 * atan(tan(deg_to_rad(cam.fov) * 0.5) * view.y / maxf(view.x, 1.0)))
	_tag.pixel_size = tag_pixel_size(vfov)


## The name on this car's tag, for the HUD label that stands in for it.
func tag_text() -> String:
	return "" if _tag == null else _tag.text


## On screen and in front of the player, whoever draws the name.
func tag_shown() -> bool:
	return _tag != null and _tag_alpha > 0.3


func tag_point() -> Vector3:
	return _tag.global_position


func hide_tag() -> void:
	if _tag != null:
		_tag.visible = false


## Headlight beams of cars behind or beside the camera fade out (headlight.gdshader). A replay camera that sits close to
## the car it follows turns this off.
static func set_beam_fade(on: bool) -> void:
	if _cone_mat != null:
		_cone_mat.set_shader_parameter("near_from", 7.0 if on else -2.0)
		_cone_mat.set_shader_parameter("near_to", 11.0 if on else -1.0)


## Volumetric headlight cones + low-beam road pool (emissive, unshaded, additive: 1 draw call per car).
## The actual headlight bulbs glow via `_head_mat` on the vehicle's own mesh; these beams originate directly from `_head_lamps`.
func _build_night_lights(node: Node3D) -> void:
	var reach := float(Config.feedback.get("lights", {}).get("night_headlight_len_m", 9.0))
	var w := float(node.get_meta("width", 1.8))
	if _cone_mat == null:
		_cone_mat = ShaderMaterial.new()
		_cone_mat.shader = load("res://assets/shaders/headlight.gdshader")
	var lb: Vector3 = _head_lamps[0]
	var rb: Vector3 = _head_lamps[1]
	var key := "%.2f,%.2f,%.2f|%.2f,%.2f,%.2f|%.2f|%.1f" % [lb.x, lb.y, lb.z, rb.x, rb.y, rb.z, w, reach]
	if not _light_cache.has(key):
		_light_cache[key] = _beam_mesh(_head_lamps, w, reach)
	var mi := MeshInstance3D.new()
	mi.mesh = _light_cache[key]
	mi.material_override = _cone_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)   # beams stay level on the road while the bulbs sway with the body
	mi.set_instance_shader_parameter("haze", float(Config.feedback.get("lights", {}).get("haze", 0.4)))
	light_nodes.append(mi)


## The middle of the tail lamps on each side, from the car's own mesh.
func _find_tail_lamps(node: Node3D) -> void:
	if _tail_mat == null:
		return
	for ch in node.find_children("*", "MeshInstance3D", true, false):
		var mi := ch as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			if mi.get_active_material(s) != _tail_mat:
				continue
			var sum := [Vector3.ZERO, Vector3.ZERO]
			var n := [0, 0]
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				if absf(v.x) < 0.25:
					continue
				var k := 0 if v.x < 0.0 else 1
				sum[k] += v
				n[k] += 1
			for k in 2:
				if n[k] > 0:
					_tail_at[k] = node.transform * (mi.transform * (sum[k] / n[k])) + Vector3(0, 0, 0.06)
			return


func _build_edge() -> void:
	_edge = ShaderMaterial.new()
	_edge.shader = load("res://assets/shaders/edge_light.gdshader")
	for mi in _body_meshes:
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as BaseMaterial3D
			if m != null and m != _tail_mat and not m in _edge_on and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				_edge_on.append(m)


## Left and right volumetric headlight cones (apex pinned directly to each bulb origin) plus the ground-hugging low-beam pool,
## built as a single surface (1 draw call, zero SurfaceTool errors).
static func _beam_mesh(bulbs: Array[Vector3], w: float, reach: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.09
	cm.bottom_radius = 2.45
	cm.cap_top = false
	cm.cap_bottom = false
	cm.height = reach
	cm.radial_segments = 10
	cm.rings = 1
	var carr: Array = cm.get_mesh_arrays()
	var cverts: PackedVector3Array = carr[Mesh.ARRAY_VERTEX]
	var cnorms: PackedVector3Array = carr[Mesh.ARRAY_NORMAL]
	var cuvs: PackedVector2Array = carr[Mesh.ARRAY_TEX_UV]
	var cidx: PackedInt32Array = carr[Mesh.ARRAY_INDEX]
	for p: Vector3 in bulbs:
		# Aim gently from the bulb height down toward the road ahead; pin the narrow top apex directly to `p`.
		var tilt := clampf(atan2(maxf(p.y - 0.18, 0.05), reach * 0.9), 0.025, 0.09)
		var dir := Vector3(0.0, -sin(tilt), -cos(tilt))
		var bx := Basis(Vector3.RIGHT, PI * 0.5 - tilt)
		var xf := Transform3D(bx, p + dir * (reach * 0.5))
		for idx: int in cidx:
			st.set_normal((bx * cnorms[idx]).normalized())
			st.set_uv(cuvs[idx])
			st.add_vertex(xf * cverts[idx])
	# Soft wide ground-hugging low-beam pool directly ahead of the front bulbs (feathered outer edges via normals)
	var pool_len := reach * 0.85
	var pool_w := w * 2.0
	var z0 := minf(bulbs[0].z, bulbs[1].z)
	var z1 := z0 - pool_len
	var y := 0.16
	var n_l := Vector3(-0.72, 0.69, 0.0).normalized()
	var n_r := Vector3(0.72, 0.69, 0.0).normalized()
	var p0 := Vector3(-pool_w * 0.30, y, z0)
	var p1 := Vector3(0.0, y, z0)
	var p2 := Vector3(pool_w * 0.30, y, z0)
	var p3 := Vector3(-pool_w * 0.55, y, z1)
	var p4 := Vector3(0.0, y, z1)
	var p5 := Vector3(pool_w * 0.55, y, z1)
	for tri: Array in [
		[p0, n_l, 0.0], [p1, Vector3.UP, 0.0], [p4, Vector3.UP, 1.0],
		[p0, n_l, 0.0], [p4, Vector3.UP, 1.0], [p3, n_l, 1.0],
		[p1, Vector3.UP, 0.0], [p2, n_r, 0.0], [p5, n_r, 1.0],
		[p1, Vector3.UP, 0.0], [p5, n_r, 1.0], [p4, Vector3.UP, 1.0],
	]:
		st.set_normal(tri[1])
		st.set_uv(Vector2(2.5, tri[2]))   # marks the glow on the road
		st.add_vertex(tri[0])
	return st.commit()


## Paint flash and name-tag flash when this car is hit (ENV-07). Off with Reduced motion.
func contact_flash() -> void:
	_hit_pending = true   # ENV-12: the body wobbles on the next tick
	if UiTheme.reduced_motion:
		return
	var f: Dictionary = Config.feedback.get("flash", {})
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_mat.albedo_color = Color(1, 1, 1, 0.65)
	_flash_mat.albedo_color.a = 0.65
	for m in _body_meshes:
		m.material_overlay = _flash_mat
	_flash_left = float(f.get("paint_s", 0.25))
	if _tag != null:
		_tag.modulate = UiTheme.RED
		_tag.scale = Vector3.ONE * 1.4
		_tag_left = float(f.get("tag_s", 0.5))
	set_process(true)


func _build_fx() -> void:
	_flame = CPUParticles3D.new()
	_flame.emitting = false
	_flame.local_coords = false
	_flame.lifetime = 0.35
	_flame.position = Vector3(0, 0.55, _length * 0.5)
	_flame.direction = Vector3(0, 0.05, 1)
	_flame.spread = 9.0
	_flame.initial_velocity_min = 7.0
	_flame.initial_velocity_max = 11.0
	_flame.gravity = Vector3.ZERO
	_flame.scale_amount_min = 0.2
	_flame.scale_amount_max = 0.35
	var g := Gradient.new()
	var blue := _stats != null and _stats.nitrous_tier >= 4   # Drift Wizard nitrous: blue flame
	g.set_color(0, Color(0.5, 0.8, 1.0, 1.0) if blue else Color(1.0, 0.85, 0.3, 1.0))
	g.set_color(1, Color(0.2, 0.3, 1.0, 0.0) if blue else Color(1.0, 0.25, 0.05, 0.0))
	_flame.color_ramp = g
	var fm := SphereMesh.new()
	fm.radius = 1.0
	fm.height = 2.0
	fm.radial_segments = 5
	fm.rings = 2
	var fmat := StandardMaterial3D.new()
	fmat.vertex_color_use_as_albedo = true
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fade_near_camera(fmat)
	fm.material = fmat
	_flame.mesh = fm
	add_child(_flame)

	_dust = _make_burst_emitter(Color(0.62, 0.5, 0.36, 0.3), 0.9, 0.9, 2.2, Vector3(0, 0.6, 0), 0.35, 0.7, true)
	_gravel = _make_burst_emitter(Color(0.5, 0.45, 0.4, 1.0), 0.5, 3.0, 6.0, Vector3(0, -12.0, 0), 0.05, 0.1, false)
	_apply_fx_caps()


## Pooled, capped emitter used for dirt dust (soft puffs) and gravel spray (small flecks). Amount is the hard cap.
func _make_burst_emitter(col: Color, life: float, v_min: float, v_max: float, grav: Vector3, s_min: float, s_max: float, soft: bool) -> CPUParticles3D:
	var e := CPUParticles3D.new()
	e.emitting = false
	e.local_coords = false
	e.lifetime = life
	e.position = Vector3(0, 0.3, _length * 0.4)
	e.direction = Vector3(0, 1, 0.6)
	e.spread = 40.0
	e.initial_velocity_min = v_min
	e.initial_velocity_max = v_max
	e.gravity = grav
	e.scale_amount_min = s_min
	e.scale_amount_max = s_max
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if soft:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_fade_near_camera(m)
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 5
		sm.rings = 2
		sm.material = m
		e.mesh = sm
	else:   # flat chips of uneven shape, each turned its own way
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var chip := SmackFx.flat_quad(Vector2(-0.6, -0.15), Vector2(0.1, -0.4), Vector2(0.6, 0.1), Vector2(-0.1, 0.3))
		chip.surface_set_material(0, m)
		e.mesh = chip
		e.angle_min = -180.0
		e.angle_max = 180.0
	add_child(e)
	return e


func _apply_blob() -> void:
	var perf: Dictionary = Config.physics.get("perf", {})
	# not at night either: it hardly shows on a dark road, and every car would cost a draw call for it
	_blob.visible = bool(perf.get("blob_shadow", true)) and not bool(perf.get("shadows", false)) and not (sim.track != null and sim.track.night)


func _apply_fx_caps() -> void:
	var perf: Dictionary = Config.physics.get("perf", {})
	_flame_cap = int(perf.get("flame_max", 20))
	_spark_cap = int(int(perf.get("spark_max", 12)) * _fx_scale)
	_crash_spark_cap = int(maxi(int(perf.get("spark_max", 12)), int(perf.get("crash_spark_max", 0))) * _fx_scale)
	_dust_cap = int(int(perf.get("dust_max", 0)) * _fx_scale)
	_gravel_cap = int(int(perf.get("gravel_max", 0)) * _fx_scale)
	if _dust:
		_dust.amount = maxi(_dust_cap, 1)
	if _gravel:
		_gravel.amount = maxi(_gravel_cap, 1)
	if _flame:
		_flame.amount = maxi(_flame_cap, 1)
	if _sparks:
		var rival_cap := maxi(int(Config.feedback.get("sparks", {}).get("rival_amount", 8)), int(perf.get("crash_spark_max", 0)))
		_spark_full = maxi(_crash_spark_cap if is_player else mini(_crash_spark_cap, rival_cap), 1)
		_sparks.amount = _spark_full


func _wall_spark() -> Color:
	return Color.html(str(Config.feedback.get("sparks", {}).get("wall", "#FFF4C2")))


## Impact sparks (wall hit, car bump). Uses crash_spark_max so Low phones still see crash sparks.
func spark_burst(col: Color = Color(0, 0, 0, 0), count: int = -1) -> void:
	if _sparks and _crash_spark_cap > 0 and _seen:
		(_sparks.material_override as ShaderMaterial).set_shader_parameter("tint", ViewRanges.debug_colour("sparks", col if col.a > 0.0 else _wall_spark()))
		_sparks.amount = clampi(count, 1, _spark_full) if count > 0 else _spark_full   # CPUParticles3D has no amount_ratio
		_sparks.restart()
		_sparks.emitting = true
