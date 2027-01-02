extends Node
## Dev tool: films the trailer shots of tools/trailer_shots.json on the real tracks with the real cars. Needs a renderer:
##   godot --path . --fixed-fps 30 res://tools/trailer_shots.tscn -- [preview=1] [only=drift,jump]
## Times are beats of the song (beat 0 at t0). A square picture is drawn, so 16:9 and 9:16 are both cut out of it.
## Frames go to trailer/frames/<shot>/ (preview: three small ones per shot in trailer/preview/).

const FPS := 30
const PREROLL := 24

var vp: SubViewport
var cam: Camera3D
var key: SpotLight3D       # the film light of the night shots
var key_on := 0.0
var cfg: Dictionary
var preview := false
var only: PackedStringArray = []
var size_px := 1920
var root_dir := ""
var logf: FileAccess

var d: RaceDirector
var sight: ReplayShots
var path: PathSamples


func _ready() -> void:
	GameState.save_path = "user://save_bot.json"   # never the real save
	GameState.reset_progress()
	for a in OS.get_cmdline_user_args():
		if a == "preview=1":
			preview = true
		if a.begins_with("only="):
			only = a.substr(5).split(",")
	root_dir = ProjectSettings.globalize_path("res://trailer/")
	logf = FileAccess.open(root_dir + "log.txt", FileAccess.WRITE)
	AudioServer.set_bus_mute(0, true)
	Engine.physics_ticks_per_second = FPS
	get_tree().physics_interpolation = false
	Prefs.set_s("quality", "high")
	Prefs.set_s("reduced_motion", false)
	Prefs._measuring = false
	Prefs.apply_all()
	var perf: Dictionary = Config.physics.perf
	perf["opponent_detail_m"] = 400.0
	perf["smoke_max"] = 90
	perf["fx_motion_blur"] = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://tools/trailer_shots.json"))
	size_px = 960 if preview else 1920
	vp = SubViewport.new()
	vp.size = Vector2i(size_px, size_px)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.positional_shadow_atlas_size = 4096
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	add_child(vp)
	var show := TextureRect.new()
	show.texture = vp.get_texture()
	show.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	show.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	show.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(show)
	for g: Dictionary in cfg.groups:
		var todo: Array = (g.shots as Array).filter(func(s: Dictionary) -> bool: return only.is_empty() or only.has(str(s.id)))
		if todo.is_empty():
			continue
		say("GROUP %s" % str(g.get("track", "garage")))
		if g.has("track"):
			await _open(g)
			for s: Dictionary in todo:
				await _film(s, g)
			vp.remove_child(d)
			d.queue_free()
			cam.queue_free()
			key.queue_free()
			for i in 4:
				await get_tree().process_frame
		else:
			for s: Dictionary in todo:
				await _garage(s)
	say("DONE")
	get_tree().quit()


func say(t: String) -> void:
	print("TRAILER ", t)
	logf.store_line("%.1f %s" % [Time.get_ticks_msec() / 1000.0, t])
	logf.flush()


func _t(beat: float) -> float:
	return maxf(float(cfg.t0) + beat * 60.0 / float(cfg.bpm), 0.0)


## First frame and number of frames of a shot, so that all of them join without a gap.
func _span(s: Dictionary) -> int:
	var a := roundi(_t(s.beats[0]) * FPS) if float(s.beats[0]) > 0.0 else 0
	return roundi(_t(s.beats[1]) * FPS) - a


func _save(id: String, f: int, n: int) -> void:
	await RenderingServer.frame_post_draw
	if f < 0:
		return
	if preview:
		if f in [mini(3, n - 1), n / 2, n - 1]:
			var im := vp.get_texture().get_image()
			im.resize(480, 480)
			im.save_jpg("%spreview/%s_%d.jpg" % [root_dir, id, 0 if f <= 3 and f < n / 2 else (1 if f < n - 1 else 2)], 0.85)
		return
	if f == 0:
		DirAccess.make_dir_recursive_absolute(root_dir + "frames/" + id)
	vp.get_texture().get_image().save_jpg("%sframes/%s/%04d.jpg" % [root_dir, id, f], 0.93)


# --- races -----------------------------------------------------------------------------------------------------------

func _open(g: Dictionary) -> void:
	d = RaceDirector.new()
	d.hold = true
	vp.add_child(d)
	var ctx := {"kind": "trailer", "rivals": 0, "hour": float(g.get("hour", 13.0)), "night": bool(g.get("night", false)),
		"weather": str(g.get("weather", "clear")), "season": str(g.get("season", "")), "laps": 9}
	await d.setup(str(g.get("mode", "circuit")), 1, {}, {"track": str(g.track), "tier": "F", "ctx": ctx})
	d.state = RaceDirector.State.FILM
	d._step = null
	d.player.visible = false
	d.player.position = Vector3(0, -500, 0)
	for n: Node in d.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.near = 0.08
	cam.far = 1400.0
	vp.add_child(cam)
	cam.make_current()
	key = SpotLight3D.new()
	key.spot_range = 45.0
	key.spot_attenuation = 0.35
	key.spot_angle_attenuation = 0.8
	key.light_specular = 0.6
	key.shadow_enabled = false
	key.light_cull_mask = 1 << 9   # the cars only, no pool of light on the road
	vp.add_child(key)
	key_on = float(g.get("key", 5.0 if bool(g.get("night", false)) else 0.0))
	path = d.track.main
	sight = ReplayShots.new()
	sight.setup(d.track)
	CarController.set_beam_fade(true)
	for i in 25:   # everything uploaded before the first car comes: a car added in the same moment is drawn torn
		await RenderingServer.frame_post_draw


func _bend(s: float) -> float:   # signed curvature, right positive, from the headings
	return wrapf(path.heading_at_s(_s(s + 7.0)) - path.heading_at_s(_s(s - 7.0)), -PI, PI) / 14.0


func _s(s: float) -> float:
	return fposmod(s, path.length) if path.closed else clampf(s, 0.5, path.length - 0.5)


## "corner:2" third biggest bend, "straight:0" straightest piece, "ramp:0", or metres.
func _anchor(at: Variant) -> float:
	if at is float or at is int:
		return float(at)
	var kind := str(at).get_slice(":", 0)
	var k := int(str(at).get_slice(":", 1))
	var rows: Array = []
	if kind == "corner":
		for c in CornerFinder.find(path, 45.0, 10.0, 8.0):
			rows.append([ReplayShots._turn_deg(path, c), float(c.s_apex)])
	elif kind == "ramp":
		for r: Dictionary in d.track.raised.ramps:
			var i := path.nearest_index(r.at, -1)
			if path.points[i].distance_to(r.at) < 14.0:
				rows.append([1.0, path.s_of(i)])
	else:
		var s := 0.0
		while s < path.length:
			var sum := 0.0
			for q in range(-60, 90, 10):
				sum += absf(_bend(s + q))
			rows.append([-sum, s])
			s += 20.0
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out: Array = []
	for r: Array in rows:
		var ok: bool = path.closed or (r[1] > 90.0 and r[1] < path.length - 90.0)
		for o: float in out:
			ok = ok and absf(o - float(r[1])) > 90.0
		if ok:
			out.append(float(r[1]))
	if out.is_empty():
		say("  no place %s" % at)
		return path.length * 0.4
	return out[k % out.size()]


func _make(c: Dictionary) -> CarController:
	var car := CarController.new()
	var id := int(c.id)
	car.car_id = id
	if c.has("police"):
		car.police = true
		car.vehicle = str(c.police)
	else:
		var sig := Liveries.signature(id)
		if not sig.is_empty():
			car.body_color = Color.html(str(c.get("color", sig.color)))
			if not c.has("color"):
				car.paint_finish = Liveries.look(sig)
				car.decals = Liveries.decals_of(sig)
		var kit := "%d_%s" % [id, str(c.get("kit", "widebody"))]
		if Config.kits_by_id.has(kit):
			car.kit = Config.kits_by_id[kit]
	car.smoke_max = 90
	d.add_child(car)
	car.setup(d.track, id, not c.has("police") and bool(c.get("hero", true)))
	car.set_camera_fade(false)
	for mi: Node in car.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers |= 1 << 9
	car.hide_tag()
	car.film_smoke(true)
	d._give_grip(car)
	car.set_lights(d.lamps_lit and not c.has("lights_at"))
	if car.police:
		car.set_siren(bool(c.get("siren", true)))
	return car


func _rate(s: Dictionary, u: float) -> float:
	var r: Variant = s.get("rate", 1.0)
	return lerpf(float(r[0]), float(r[1]), smoothstep(0.0, 1.0, u)) if r is Array else float(r)


func _film(s: Dictionary, _g: Dictionary) -> void:
	var n := _span(s)
	var dt := 1.0 / FPS
	var cars: Array[CarController] = []
	for c: Dictionary in s.cars:
		cars.append(_make(c))
		for i in 6:
			await RenderingServer.frame_post_draw
	var at := _anchor(s.get("at", "straight:0"))
	# the film's own time, so that car 0 is at the anchor at `hit`
	var clock: Array[float] = [0.0]
	for f in n:
		clock.append(clock[-1] + dt * _rate(s, float(f) / n))
	var hit := clock[int(n * float(s.get("hit", 0.5)))]
	var hazard: RoadHazard = null
	if s.has("block"):
		hazard = RoadHazard.new()
		d.add_child(hazard)
		hazard.setup(d.track, path, RoadHazard.BLOCK, _s(at + float(s.block.get("s", 0.0))), int(s.block.get("side", 1)), bool(s.block.get("swat", false)))
	var chopper: Chopper = null
	if s.has("chopper"):
		chopper = Chopper.new()
		d.add_child(chopper)
		chopper.visible = true
	if d._skid != null:
		d._skid.clear()
	if d.streaks != null:
		d.streaks.clear()
	var fix := _best_eye(s, at, clock, hit, n)
	say("  %s: %d frames at %.0f m of %.0f, side %d lift %.1f, blocked %d/9" % [s.id, n, at, path.length, fix[0], fix[1], fix[2]])
	var broke := false
	for f in range(-PREROLL, n):
		var t: float = clock[f] if f >= 0 else f * dt * _rate(s, 0.0)
		var rate := _rate(s, clampf(float(f) / n, 0.0, 1.0))
		for k in cars.size():
			_drive(cars[k], s.cars[k], at, t, hit, rate, f == -PREROLL, dt)
		if hazard != null and not broke and _where(s.cars[0], at, t, hit) > at + float(s.block.get("s", 0.0)) - 4.5:
			broke = true
			hazard.break_barrier()
			cars[0].spark_burst(Color(1.0, 0.85, 0.5), 40)
		if chopper != null:
			var o: Array = s.chopper
			var h := path.heading_at_s(_s(_where(s.cars[0], at, t, hit)))
			chopper.pose(cars[0].position + Basis(Vector3.UP, -h) * Vector3(o[0], o[1], -float(o[2])), cars[0].position, d.night_amount(), dt * rate)
		if d._skid != null:
			for c in cars:
				d._skid.update(c, dt * rate)
		if d.streaks != null and bool(s.get("streaks", false)):
			d.streaks.tick(cars, d.night_amount(), dt * rate)
		_shoot(s, at, t, hit, clampf(float(f) / maxi(n - 1, 1), 0.0, 1.0), fix, cars[0].position, f)
		for c in cars:
			c.face_lamps(cam.global_position)
			c.tick_lights(dt)
			if not c.light_nodes.is_empty() and cam.global_position.distance_to(c.position) < 9.0:
				c.light_nodes[0].visible = false
		await _save(str(s.id), f, n)
	for c in cars:
		c.queue_free()
	if hazard != null:
		hazard.queue_free()
	if chopper != null:
		chopper.queue_free()
	await get_tree().process_frame


func _where(c: Dictionary, at: float, t: float, hit: float) -> float:
	var v := float(c.get("v", 30.0))
	var x := t - hit
	return at + float(c.get("s", 0.0)) + v * x + 0.5 * float(c.get("a", 0.0)) * x * x


func _drive(car: CarController, c: Dictionary, at: float, t: float, hit: float, rate: float, cut: bool, dt: float) -> void:
	var s := _where(c, at, t, hit)
	var v := float(c.get("v", 30.0)) + float(c.get("a", 0.0)) * (t - hit)
	var h := path.heading_at_s(_s(s))
	var bend := _bend(s + 5.0)
	var slip := clampf(bend * float(c.get("slip", 0.0)), -0.85, 0.85)
	if c.has("angle"):   # a held drift in radians, swinging a little
		slip = float(c.angle) * (1.0 + 0.12 * sin(t * 3.0))
	var lat := float(c.get("lat", 0.0))
	if c.has("weave"):
		lat += float(c.weave) * sin(t * 1.7 + float(c.get("s", 0.0)))
		slip += float(c.weave) * 0.035 * cos(t * 1.7 + float(c.get("s", 0.0)))
	var turn := 0.0
	if c.has("spin") and t > float(c.spin.t):
		var x := t - float(c.spin.t)
		var k := 1.0 - exp(-x * 1.6)
		turn = float(c.spin.turn) * k
		lat += float(c.spin.lat) * k
		s -= v * maxf(x - k / 1.6, 0.0) * 0.8
		if not car.has_meta("hit"):
			car.set_meta("hit", true)
			car.spark_burst(Color(1.0, 0.8, 0.45), 40)
			car.contact_flash()
	var p := path.pos_at_s(_s(s))
	h = path.heading_at_s(_s(s))
	p += Vector2(cos(h), sin(h)) * lat
	var flags := 0
	var sliding := absf(slip) > 0.16 or turn != 0.0
	if sliding:
		flags |= RaceRecording.DRIFT
	if c.get("boost", false):
		flags |= RaceRecording.BOOST
	if c.get("brake", false):
		flags |= RaceRecording.BRAKE
	if c.has("lights_at"):
		car.set_lights(t >= float(c.lights_at))
	car.show_pose(p, h + slip + turn, Vector2(sin(h), -cos(h)) * v, clampf(-slip * 1.6 + bend * 6.0, -1.0, 1.0), flags, rate, cut)
	car.film_smoke(sliding and v > 5.0)


# --- the camera ------------------------------------------------------------------------------------------------------

func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], -float(a[2]))


func _pair(key: String, c: Dictionary, u: float) -> Vector3:
	var p: Array = c[key]
	return _v3(p[0]).lerp(_v3(p[1]), u) if p[0] is Array else _v3(p)


## [eye, aim, fov] for the car standing at `car`.
func _frame_at(c: Dictionary, at: float, s: float, car: Vector3, u: float, side: float, lift: float) -> Array:
	u = smoothstep(0.0, 1.0, u) if c.get("ease", true) else u
	var eye: Vector3
	var aim: Vector3
	var fov := 60.0
	if c.has("fov"):
		fov = lerpf(float(c.fov[0]), float(c.fov[1]), u) if c.fov is Array else float(c.fov)
	if str(c.get("t", "rel")) == "rel":
		var b := Basis(Vector3.UP, -lerp_angle(path.heading_at_s(_s(s - 3.0)), path.heading_at_s(_s(s + 7.0)), 0.5))
		var e := _pair("eye", c, u)
		var a := _pair("aim", c, u)
		e.x *= side
		a.x *= side
		eye = car + b * e + Vector3.UP * lift
		aim = car + b * a
	else:
		var s0 := _s(at + float(c.get("s", 0.0)))
		var h := path.heading_at_s(s0)
		var p := path.pos_at_s(s0) + Vector2(cos(h), sin(h)) * float(c.lat) * side
		eye = Vector3(p.x, d.track.height_at(p) + float(c.up) + lift, p.y)
		if c.has("move"):
			eye += Basis(Vector3.UP, -h) * (_v3(c.move) * u)
		aim = car + Vector3.UP * float(c.get("aim_up", 0.7))
		if c.has("frame_m"):
			fov = clampf(rad_to_deg(2.0 * atan(float(c.frame_m) * 0.5 / maxf(eye.distance_to(aim), 1.0))), 12.0, 85.0)
	eye.y = maxf(eye.y, d.track.height_at(Vector2(eye.x, eye.z)) + 0.28)
	return [eye, aim, fov]


## [side, lift, blocked]: mirrored or lifted until the car is in sight for the whole shot.
func _best_eye(s: Dictionary, at: float, clock: Array[float], hit: float, n: int) -> Array:
	var best := [1.0, 0.0, 99]
	if s.cam.get("free", false):
		return [1.0, 0.0, 0]
	for lift: float in [0.0, 0.8, 1.8, 3.5, 6.0]:
		for side: float in [1.0, -1.0]:
			var bad := 0
			for k in 9:
				var u := k / 8.0
				var w := _where(s.cars[0], at, clock[mini(int(u * n), n)], hit)
				var p := path.pos_at_s(_s(w))
				var h := path.heading_at_s(_s(w))
				p += Vector2(cos(h), sin(h)) * float(s.cars[0].get("lat", 0.0))
				var car := Vector3(p.x, d.track.height_at(p), p.y)
				var e := _frame_at(s.cam, at, w, car, u, side, lift)
				if sight.inside(e[0]) or not sight.sees(e[0], car + Vector3.UP * 0.8):
					bad += 1
			if bad < int(best[2]):
				best = [side, lift, bad]
			if bad == 0:
				return best
	return best


func _shoot(s: Dictionary, at: float, t: float, hit: float, u: float, fix: Array, car: Vector3, f: int) -> void:
	var c: Dictionary = s.cam
	var e := _frame_at(c, at, _where(s.cars[0], at, t, hit), car, u, fix[0], fix[1])
	var eye: Vector3 = e[0]
	var amp := float(c.get("shake", 0.012))
	eye += Vector3(sin(f * 1.9) + sin(f * 0.7), sin(f * 2.3) + sin(f * 0.9), 0.0) * amp
	if eye.distance_squared_to(e[1]) > 0.001:
		cam.look_at_from_position(eye, e[1], Vector3.UP)
	if c.has("roll"):
		cam.rotate_object_local(Vector3.BACK, deg_to_rad(lerpf(float(c.roll[0]), float(c.roll[1]), u)))
	cam.fov = float(e[2])
	var on := car + Vector3.UP * 0.6 if s.cars.size() < 2 or str(c.get("t", "rel")) == "fixed" else (e[1] as Vector3)
	var from := eye.lerp(on, 0.15) + Vector3.UP * 2.6
	key.look_at_from_position(from, on, Vector3.UP)
	key.spot_angle = clampf(rad_to_deg(atan(4.2 / from.distance_to(on))), 14.0, 60.0)
	var lit := 1.0
	if s.cars[0].has("lights_at"):
		lit = smoothstep(float(s.cars[0].lights_at) - 0.1, float(s.cars[0].lights_at) + 0.25, t) * 0.92 + 0.08
	key.light_energy = key_on * lit


# --- the garage ------------------------------------------------------------------------------------------------------

## looks: [{id, kit, from: [yaw, pitch, dist, look, along], to: [...]}], each for the same time.
func _garage(s: Dictionary) -> void:
	var n := _span(s)
	say("  %s: %d frames" % [s.id, n])
	var v := CarViewer.new()
	v.preview_livery = true
	v.photo = true
	v.fov = float(s.get("fov", 44.0))
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	vp.add_child(v)
	v.size = Vector2(size_px, size_px)
	v._vp.msaa_3d = Viewport.MSAA_4X
	v.show_room(str(s.get("room", "workshop")))
	var looks: Array = s.looks
	for i in 15:
		await RenderingServer.frame_post_draw
	var kept: Array[Node3D] = []   # built once before, so that the filmed ones come from the cache
	for l: Dictionary in looks:
		var k0 := "%d_%s" % [int(l.id), str(l.get("kit", "widebody"))]
		var warm := CarTurntable.player_model(int(l.id), Config.kits_by_id[k0] if Config.kits_by_id.has(k0) else {}, true)
		warm.position = Vector3(0, -30, 0)
		v._vp.add_child(warm)
		kept.append(warm)
		for i in 8:
			await RenderingServer.frame_post_draw
	var beats := float(s.beats[1]) - float(s.beats[0])
	var last := -1
	for f in n:
		# the cut falls on the frame of its beat
		var x := (float(f) / n) * looks.size()
		for k in looks.size():
			var from := roundi(_t(float(s.beats[0]) + beats * k / looks.size()) * FPS) - roundi(_t(s.beats[0]) * FPS)
			var to := roundi(_t(float(s.beats[0]) + beats * (k + 1) / looks.size()) * FPS) - roundi(_t(s.beats[0]) * FPS)
			if f >= from and f < to:
				x = k + float(f - from) / maxi(to - from, 1)
		var i := mini(int(x), looks.size() - 1)
		var l: Dictionary = looks[i]
		var u := 1.0 - pow(1.0 - (x - i), 2.5)
		var w: Array = []
		for k in 5:
			w.append(lerpf(float(l.from[k]), float(l.to[k]), u))
		v.yaw = w[0]
		v.pitch = w[1]
		v.dist = w[2]
		v._look_y = w[3]
		v._along = w[4]
		v._want = w
		if i != last:
			last = i
			if l.has("room"):
				v.show_room(str(l.room))
			var kit := "%d_%s" % [int(l.id), str(l.get("kit", "widebody"))]
			v.show_car(int(l.id), Config.kits_by_id[kit] if Config.kits_by_id.has(kit) else {})
			for q in 8:
				await RenderingServer.frame_post_draw
			if preview:
				var im := vp.get_texture().get_image()
				im.resize(480, 480)
				im.save_jpg("%spreview/%s_%d.jpg" % [root_dir, s.id, 10 + i], 0.85)
		await _save(str(s.id), f, n)
	v.queue_free()
	await get_tree().process_frame
