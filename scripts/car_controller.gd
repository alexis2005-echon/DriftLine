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
var stats_override: CarStats    # player car with installed parts applied (null = stock roster car)
var kits: Dictionary = {}        # equipped body kits {slot: kit dict} (cosmetic)
var stripe_color := Color(0, 0, 0, 0)   # livery stripe (garage paint); alpha 0 = none
var badge_text := ""            # Label3D text on the player car (garage badge); empty = car name
var body_color: Variant = null  # Color override (suspect red, police white); null = roster colour
var police := false
var smoke_max := 40

var _stats: CarStats
var _tail_mat: StandardMaterial3D
var _bar_a: StandardMaterial3D
var _bar_b: StandardMaterial3D
var _smoke: CPUParticles3D
var _light_t := 0.0
var _length := 4.6
var _flash_left := 0.0           # ENV-07 paint flash on contact
var _flash_mat: StandardMaterial3D
var _body_meshes: Array[MeshInstance3D] = []
var _tag: Label3D                # rival name tag (flashes on contact)
var _tag_left := 0.0
var _tag_alpha := 1.0
var _lamps_seen := true          # false while the camera is behind: the body hides the front headlamps
const MAX_PITCH := 0.44          # rad (25 degrees) and 15: a bank or step beside the road does not tip the car over
const MAX_ROLL := 0.26
const TAG_MAX_M := 60.0          # name tags: hidden farther ahead than this and for cars behind the player
const TAG_EDGE := 0.15           # fade over this share of the screen width at the edges
const TAG_PIXEL := 0.0006        # Label3D pixel size at a 62 degree vertical field of view: about 38 px text on 1920
const FADE_NEAR_M := 6.0         # other cars dither away between these distances from the camera
const FADE_FAR_M := 11.0
var _lit := false                        # ENV-10: lamps on (the clock decides)
var light_nodes: Array[MeshInstance3D] = []   # headlamps and beams
var ring: MeshInstance3D                 # GDM-15: marks the player's car while its lights are off
var _dark := false
static var _light_cache := {}            # "width|length|reach" -> [lamp mesh, beam mesh]
static var _lamp_mat: StandardMaterial3D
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
	smoke_max = int(Config.physics.get("perf", {}).get("smoke_max", 40))
	if _blob:
		_apply_blob()
	if _smoke:
		_smoke.amount = maxi(smoke_max, 1)
		_apply_fx_caps()


func place(pose: Dictionary) -> void:
	sim.place(pose.pos, pose.heading)
	_apply_transform()
	_reset_motion()
	reset_physics_interpolation()


func tick_player(steer: float, handbrake: bool, fire_boost: bool, dt: float) -> void:
	if frozen:
		return
	sim.drive_player(steer, handbrake, fire_boost, dt)
	_apply_transform(dt)


func tick_ai(gap_m: float, dt: float) -> void:
	if frozen:
		return
	sim.drive_ai(ai, gap_m, dt)
	_apply_transform(dt)


## GDM-21: poses the car from a recording, for the visuals only (nothing is simulated). `rate` is the playback speed of the
## particles (0 = paused); `cut` is a seek: old particles go and the car does not glide to the new spot.
func show_pose(pos: Vector2, heading: float, vel: Vector2, steer: float, flags: int, rate: float, cut: bool) -> void:
	var jumped := model.pos.distance_to(pos) > float(Config.feedback.get("replay", {}).get("snap_m", 8.0))   # a recorded respawn
	model.pos = pos
	model.heading = heading
	model.vel = vel
	model.drifting = flags & RaceRecording.DRIFT != 0
	model.beta = atan2(vel.dot(Vector2(cos(heading), sin(heading))), vel.dot(Vector2(sin(heading), -cos(heading)))) if vel.length() > model.min_slip_speed else 0.0
	sim.steer = steer
	sim.braking = flags & RaceRecording.BRAKE != 0
	sim.boost.active_left = 1.0 if flags & RaceRecording.BOOST != 0 else 0.0
	sim.update_roads()   # which surface the dust belongs to
	for e: CPUParticles3D in [_smoke, _flame, _dust, _gravel, _sparks]:
		if e == null:
			continue
		if cut:
			e.restart()
			e.emitting = false
		e.speed_scale = rate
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
			_tag.modulate = Color(UiTheme.TEXT, _tag_alpha)
			_tag.scale = Vector3.ONE
	if not police and _flash_left <= 0.0 and _tag_left <= 0.0:
		set_process(false)
	if police:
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
func _apply_transform(dt: float = 0.0) -> void:
	var stand := ground_pose(sim.track.height_at, model.pos, model.heading, _length * 0.31, _length * 0.17)
	# the road is drawn a little above the ground it follows
	var on_road := clampf(sim.track.road_width * 0.5 + 1.0 - sim.road_lat, 0.0, 1.0)
	position = Vector3(model.pos.x, stand.x + (Track.ROAD_Y + Track.ROAD_LIFT) * on_road, model.pos.y)
	rotation = Vector3(stand.y, -model.heading, stand.z)
	_move_body(dt)
	_apply_tail()
	var fx := DriftScorer.fx_strength(model.slip_deg(), model.drifting, Config.feedback.get("vfx", {}).get("drift_fx", {}))
	if _smoke:
		_smoke.emitting = fx > 0.0 and smoke_max > 0
		if fx > 0.0:   # bigger angle, bigger puffs
			_smoke.scale_amount_min = 0.35 * fx
			_smoke.scale_amount_max = 0.7 * fx
	if _flame:
		_flame.emitting = sim.boost.is_active() and _flame_cap > 0
	# MAP-03: dirt throws dust and gravel while the car is moving; both emitters are capped by the quality preset.
	var on_dirt := sim.surface_name == "dirt" and model.speed() > 6.0
	if _dust:
		_dust.emitting = on_dirt and _dust_cap > 0
	if _gravel:
		_gravel.emitting = on_dirt and fx > 0.0 and _gravel_cap > 0


func _apply_tail() -> void:
	if _tail_mat == null:
		return
	_tail_mat.emission_energy_multiplier = tail_energy()


## Brake lights stay bright (and pass the glow threshold) while the handbrake is held, lights on or off.
func tail_energy() -> float:
	if not _lit:
		return 4.0 if sim.braking else 0.4
	var lt: Dictionary = Config.feedback.get("lights", {})
	if sim.braking:
		return float(lt.get("tail_glow_braking", 6.0))
	return 0.0 if _dark else float(lt.get("tail_glow_idle", 0.8))


## ENV-10: headlamps, beams and the idle tail lights on or off.
func set_lights(on: bool) -> void:
	_lit = on
	for n in light_nodes:
		n.visible = on and not _dark
	if not _lamps_seen and not light_nodes.is_empty():
		light_nodes[0].visible = false
	_apply_tail()


## The front headlamps are drawn only for a camera ahead of the car: from behind they are hidden anyway, and every car
## would still cost a draw call for them.
func face_lamps(cam_pos: Vector3) -> void:
	var fwd := Vector2(sin(model.heading), -cos(model.heading))
	var seen := (Vector2(cam_pos.x, cam_pos.z) - model.pos).dot(fwd) > 0.0
	if seen != _lamps_seen:
		_lamps_seen = seen
		set_lights(_lit)


func is_dark() -> bool:
	return _dark


## GDM-15: the driver's own lights off: no lamps, beams or idle tail lights, and a thin ring so the car stays findable.
func set_dark(dark: bool) -> void:
	_dark = dark
	if dark and ring == null:
		ring = _make_ring()
		add_child(ring)
	if ring != null:
		ring.visible = dark
	set_lights(_lit)


func _make_ring() -> MeshInstance3D:
	var lt: Dictionary = Config.feedback.get("lights", {})
	var outer := float(lt.get("dark_ring_radius_m", 2.5))
	var inner := outer - float(lt.get("dark_ring_width_m", 0.22))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 40:
		var a := Vector3(cos(TAU * i / 40.0), 0.0, sin(TAU * i / 40.0))
		var b := Vector3(cos(TAU * (i + 1) / 40.0), 0.0, sin(TAU * (i + 1) / 40.0))
		for v: Vector3 in [a * outer, b * outer, a * inner, b * outer, b * inner, a * inner]:
			st.add_vertex(v + Vector3(0.0, 0.4, 0.0))   # clear of the lifted road surface
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = UiTheme.CYAN_TEXT
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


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
		_kick_cd = _kick_cooldown
	_hit_pending = false
	_hits_seen = hits
	motion.tick(model.vel.dot(fwd), wrapf(model.heading - _prev_heading, -PI, PI) / dt, (spd - _prev_speed) / dt,
		sim.steer, sim.boost.is_active(), _wheel_r * _vis, dt, model.beta if model.drifting else 0.0)
	_prev_heading = model.heading
	_prev_speed = spd
	_vel_lag = _vel_lag.lerp(model.vel, 1.0 - exp(-dt / 0.08))
	_pose_body()


func _pose_body() -> void:
	if _body == null:
		return
	var tilt := Basis.from_euler(Vector3(motion.pitch, 0.0, motion.roll))
	_body.transform = _about_axle(tilt, _wheel_r)
	_sway.transform = _about_axle(tilt, _wheel_r * _vis)
	for w: Node3D in _front_wheels:
		w.rotation = Vector3(-motion.spin, -motion.steer, 0.0)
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
	var node := CarModels.instance_for(car_id, Config.car_models, badge_text if badge_text != "" else _stats.display_name, override, is_player, kits, stripe_color)
	add_child(node)
	_body = node.get_meta("body", null)   # hand-made scenes have no rig and stay rigid
	_front_wheels = node.get_meta("front_wheels", [])
	_rear_wheels = node.get_meta("rear_wheels", null)
	_wheel_r = float(node.get_meta("wheel_r", _wheel_r))
	_vis = node.scale.x
	_sway = Node3D.new()
	add_child(_sway)
	var bm_cfg: Dictionary = Config.feedback.get("body_motion", {})
	motion.configure(bm_cfg)
	_kick_cooldown = float(bm_cfg.get("kick_cooldown_s", _kick_cooldown))
	_tail_mat = node.get_meta("tail_mat", null)
	_length = float(node.get_meta("length", 4.6))
	_blob = BlobShadow.new()
	_blob.setup(_length)
	add_child(_blob)
	_apply_blob()
	if police:
		_bar_a = _glow(Color(1.0, 0.1, 0.1))
		_bar_b = _glow(Color(0.1, 0.3, 1.0))
		var y := float(node.get_meta("roof_y", 1.5)) + 0.12
		_light_box(Vector3(-0.45, y, 0.0), _bar_a)
		_light_box(Vector3(0.45, y, 0.0), _bar_b)
	set_process(police)
	# contact flash covers the whole car (kits and wheels too); rim light the car's own parts
	for ch in node.find_children("*", "MeshInstance3D", true, false):
		var mi := ch as MeshInstance3D
		_body_meshes.append(mi)
		if mi.get_parent() != node and mi.get_parent() != _body:
			continue   # kit meshes keep their own look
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
		set_camera_fade(true)
	_build_night_lights(node)
	set_lights(sim.track != null and sim.track.night)


func _light_box(pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 0.28, 0.45)
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	_sway.add_child(mi)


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
var _flame_cap := 20
var _spark_cap := 12
var _dust: CPUParticles3D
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
	_sparks.scale_amount_min = 0.08
	_sparks.scale_amount_max = 0.16
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(1.0, 0.85, 0.4)
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.material = smat
	_sparks.mesh = bm
	add_child(_sparks)
	_apply_fx_caps()


## Rival name tag: a billboard above the car. It flashes when the car is hit.
func _build_name_tag(node: Node3D) -> void:
	_tag = Label3D.new()
	_tag.text = _stats.display_name
	_tag.font_size = 40
	_tag.pixel_size = TAG_PIXEL
	_tag.fixed_size = true   # the same small size on screen at any distance
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.shaded = false
	_tag.outline_size = 8
	_tag.outline_modulate = UiTheme.INK
	_tag.modulate = UiTheme.TEXT
	_tag.position = Vector3(0, float(node.get_meta("roof_y", 1.5)) + 1.4, 0)
	add_child(_tag)


## A see-through puff fades out as it nears the camera, so it never covers the view.
static func _fade_near_camera(mat: BaseMaterial3D) -> void:
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 4.0
	mat.distance_fade_max_distance = 11.0


## Rival and traffic cars between the camera and the player dither away. Off for replay cameras that sit close to a car.
func set_camera_fade(on: bool) -> void:
	for mi in _body_meshes:
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s) as BaseMaterial3D
			if mat != null:
				mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER if on else BaseMaterial3D.DISTANCE_FADE_DISABLED
				mat.distance_fade_min_distance = FADE_NEAR_M
				mat.distance_fade_max_distance = FADE_FAR_M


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
	_tag.visible = _tag_alpha > 0.01
	_tag.modulate.a = _tag_alpha
	_tag.outline_modulate.a = _tag_alpha
	var vfov := cam.fov
	if cam.keep_aspect == Camera3D.KEEP_WIDTH:
		vfov = rad_to_deg(2.0 * atan(tan(deg_to_rad(cam.fov) * 0.5) * view.y / maxf(view.x, 1.0)))
	_tag.pixel_size = tag_pixel_size(vfov)


## Headlight beams of cars behind or beside the camera fade out (headlight.gdshader). A replay camera that sits close to
## the car it follows turns this off.
static func set_beam_fade(on: bool) -> void:
	if _cone_mat != null:
		_cone_mat.set_shader_parameter("near_from", 7.0 if on else -2.0)
		_cone_mat.set_shader_parameter("near_to", 11.0 if on else -1.0)


## Headlight glow and cones (emissive, unshaded, additive: no real lights, so it stays cheap on phones). Always built and
## shown by the clock. Both lamps are one mesh and both beams another: two draw calls a car.
func _build_night_lights(node: Node3D) -> void:
	var reach := float(Config.feedback.get("lights", {}).get("night_headlight_len_m", 9.0))
	var w := float(node.get_meta("width", 1.8))
	if _cone_mat == null:
		_cone_mat = ShaderMaterial.new()
		_cone_mat.shader = load("res://assets/shaders/headlight.gdshader")
		_lamp_mat = StandardMaterial3D.new()
		_lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lamp_mat.albedo_color = Color(1.0, 0.97, 0.85)
		_lamp_mat.emission_enabled = true
		_lamp_mat.emission = Color(1.0, 0.96, 0.80)
		_lamp_mat.emission_energy_multiplier = 6.5
	var key := "%.2f|%.2f|%.1f" % [w, _length, reach]
	if not _light_cache.has(key):
		_light_cache[key] = [_pair_mesh(w, _length, 0.0), _pair_mesh(w, _length, reach)]
	for k in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = _light_cache[key][k]
		mi.material_override = _lamp_mat if k == 0 else _cone_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k == 0:
			_sway.add_child(mi)   # the lamps move with the body; the beams stay level on the road
		else:
			add_child(mi)
		light_nodes.append(mi)


## Left and right headlamp (reach 0) or their beams, as one mesh.
static func _pair_mesh(w: float, length: float, reach: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	for sx in [-1.0, 1.0]:
		var x: float = sx * w * 0.3
		var z := -length * 0.5
		if reach <= 0.0:
			var box := BoxMesh.new()
			box.size = Vector3(0.34, 0.14, 0.1)
			st.append_from(box, 0, Transform3D(Basis(), Vector3(x, 0.62, z)))
		else:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.14
			cm.bottom_radius = 2.65
			cm.cap_top = false
			cm.cap_bottom = false
			cm.height = reach
			cm.radial_segments = 10
			cm.rings = 1
			# the narrow end (top) at the lamp, tilted slightly down so the beam hugs the asphalt
			var bx := Basis(Vector3.RIGHT, PI * 0.5 - 0.035)
			st.append_from(cm, 0, Transform3D(bx, Vector3(x, 0.42, z - reach * 0.5)))
	# Soft wide ground-hugging low-beam pool directly ahead of the car bumper (feathered outer edges via normals)
	if reach > 0.0:
		var pool_len := reach * 0.85
		var pool_w := w * 2.0
		var z0 := -length * 0.5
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
			st.set_uv(Vector2(0.5, tri[2]))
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
		_tag.modulate = UiTheme.WARN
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
	var blue := _stats != null and _stats.turbo_tier >= 4   # Drift Wizard turbo: blue flame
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
	else:
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		bm.material = m
		e.mesh = bm
	add_child(e)
	return e


func _apply_blob() -> void:
	var perf: Dictionary = Config.physics.get("perf", {})
	# not at night either: it hardly shows on a dark road, and every car would cost a draw call for it
	_blob.visible = bool(perf.get("blob_shadow", true)) and not bool(perf.get("shadows", false)) and not (sim.track != null and sim.track.night)


func _apply_fx_caps() -> void:
	var perf: Dictionary = Config.physics.get("perf", {})
	_flame_cap = int(perf.get("flame_max", 20))
	_spark_cap = int(perf.get("spark_max", 12))
	_dust_cap = int(perf.get("dust_max", 0))
	_gravel_cap = int(perf.get("gravel_max", 0))
	if _dust:
		_dust.amount = maxi(_dust_cap, 1)
	if _gravel:
		_gravel.amount = maxi(_gravel_cap, 1)
	if _flame:
		_flame.amount = maxi(_flame_cap, 1)
	if _sparks:
		_sparks.amount = maxi(_spark_cap if is_player else mini(_spark_cap, int(Config.feedback.get("sparks", {}).get("rival_amount", 8))), 1)


## Impact sparks (wall hit, car bump). Does nothing when the preset has no sparks (Low).
func spark_burst(col: Color = Color(1.0, 0.48, 0.1)) -> void:
	if _sparks and _spark_cap > 0:
		(_sparks.mesh.material as StandardMaterial3D).albedo_color = col
		_sparks.restart()
		_sparks.emitting = true
