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
var _lit := false                        # ENV-10: lamps on (the clock decides)
var light_nodes: Array[MeshInstance3D] = []   # headlamps and beams
var ring: MeshInstance3D                 # GDM-15: marks the player's car while its lights are off
var _dark := false
static var _light_cache := {}            # "width|length|reach" -> [lamp mesh, beam mesh]
static var _lamp_mat: StandardMaterial3D
static var _cone_mat: ShaderMaterial
var _blob: BlobShadow          # ENV-01: soft blob shadow on Medium and Low (real shadows on High)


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
	smoke_max = int(Config.physics.get("perf", {}).get("smoke_max", 40))
	if _blob:
		_apply_blob()
	if _smoke:
		_smoke.amount = maxi(smoke_max, 1)
		_apply_fx_caps()


func place(pose: Dictionary) -> void:
	sim.place(pose.pos, pose.heading)
	_apply_transform()
	reset_physics_interpolation()


func tick_player(steer: float, fire_boost: bool, dt: float) -> void:
	if frozen:
		return
	sim.drive_player(steer, fire_boost, dt)
	_apply_transform()


func tick_ai(gap_m: float, dt: float) -> void:
	if frozen:
		return
	sim.drive_ai(ai, gap_m, dt)
	_apply_transform()


## GDM-21: poses the car from a recording, for the visuals only (nothing is simulated). `rate` is the playback speed of the
## particles (0 = paused); `cut` is a seek: old particles go and the car does not glide to the new spot.
func show_pose(pos: Vector2, heading: float, vel: Vector2, steer: float, flags: int, rate: float, cut: bool) -> void:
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
	_apply_transform()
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
			_tag.modulate = UiTheme.TEXT
			_tag.scale = Vector3.ONE
	if not police and _flash_left <= 0.0 and _tag_left <= 0.0:
		set_process(false)
	if police:
		_light_t += dt
		var a := int(_light_t * 6.0) % 2 == 0
		_bar_a.emission_energy_multiplier = 5.0 if a else 0.2
		_bar_b.emission_energy_multiplier = 0.2 if a else 5.0


func _apply_transform() -> void:
	position = Vector3(model.pos.x, sim.track.height_at(model.pos), model.pos.y)
	rotation.y = -model.heading
	_apply_tail()
	var fx := DriftScorer.fx_strength(model.slip_deg(), model.drifting, Config.feedback.get("vfx", {}).get("drift_fx", {}))
	if _smoke:
		_smoke.emitting = fx > 0.0 and smoke_max > 0
		if fx > 0.0:   # bigger angle, bigger puffs
			_smoke.scale_amount_min = 0.8 * fx
			_smoke.scale_amount_max = 1.6 * fx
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


## Brake lights stay bright (and pass the glow threshold) while the auto-brake is on, lights on or off.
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
	_apply_tail()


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
	for ch in node.get_children():
		if ch is MeshInstance3D:
			_body_meshes.append(ch)
			var mi := ch as MeshInstance3D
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
	_build_night_lights(node)
	set_lights(sim.track != null and sim.track.night)


func _light_box(pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 0.28, 0.45)
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	add_child(mi)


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
	_smoke.scale_amount_min = 0.8
	_smoke.scale_amount_max = 1.6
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
	mat.albedo_color = Color(0.92, 0.92, 0.92, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if _stats != null and _stats.turbo_tier >= 4:   # Drift Wizard: glowing cyan to violet smoke (additive, same particle cap)
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = Color.WHITE
		var g := Gradient.new()
		g.set_color(0, Color(0.55, 0.95, 1.0, 0.85))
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
	_tag.pixel_size = 0.016
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.no_depth_test = true
	_tag.shaded = false
	_tag.outline_size = 8
	_tag.outline_modulate = UiTheme.INK
	_tag.modulate = UiTheme.TEXT
	_tag.position = Vector3(0, float(node.get_meta("roof_y", 1.5)) + 1.4, 0)
	add_child(_tag)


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
		_lamp_mat.albedo_color = Color(1.0, 0.95, 0.75)
		_lamp_mat.emission_enabled = true
		_lamp_mat.emission = Color(1.0, 0.95, 0.75)
		_lamp_mat.emission_energy_multiplier = 4.0
	var key := "%.2f|%.2f|%.1f" % [w, _length, reach]
	if not _light_cache.has(key):
		_light_cache[key] = [_pair_mesh(w, _length, 0.0), _pair_mesh(w, _length, reach)]
	for k in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = _light_cache[key][k]
		mi.material_override = _lamp_mat if k == 0 else _cone_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
			cm.top_radius = 0.1
			cm.bottom_radius = 1.6
			cm.cap_top = false
			cm.cap_bottom = false
			cm.height = reach
			cm.radial_segments = 8
			cm.rings = 1
			# the narrow end (top) at the lamp, the beam opening forward (-Z)
			st.append_from(cm, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, 0.55, z - reach * 0.5)))
	return st.commit()


## Paint flash and name-tag flash when this car is hit (ENV-07). Off with Reduced motion.
func contact_flash() -> void:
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
	_flame.scale_amount_min = 0.35
	_flame.scale_amount_max = 0.6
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
	fm.material = fmat
	_flame.mesh = fm
	add_child(_flame)

	_dust = _make_burst_emitter(Color(0.62, 0.5, 0.36, 0.55), 0.9, 0.9, 2.2, Vector3(0, 0.6, 0), 0.7, 1.5, true)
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
	_blob.visible = bool(perf.get("blob_shadow", true)) and not bool(perf.get("shadows", false))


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
