class_name ChaseFilm
extends Node
## The chase films, staged in the running race on its own cars while the race stands still: the pursuit start, the
## takedown and the arrest. Shots and timing: docs/DRIFTLINE_Chase_Tutorial_Plan.pdf section 2. SKIP or a tap ends one,
## and every car is then where the last frame has it.

signal finished

const OFFICER := {"skin": 1, "hair": 1, "hair_color": 0, "head": 1, "head_color": 1, "face": 0, "top": 2, "top_color": 1, "legs": 1, "legs_color": 1, "shoes": 1, "shoes_color": 1}
const SKIP_S := 0.3   # a tap this soon after the start was meant for the race
const PULL_OUT_EYE := Vector3(2.8, 1.6, -6.8)

static var parked_next := false   # the two starts take turns

var race: RaceDirector
var cam: Camera3D
var time := 0.0
var _shots: Array = []         # {d, run: Callable(t, u), say, sfx: [[at, name, db]], enter: Callable}
var _i := -1
var _st := 0.0
var _fired := {}
var _end: Callable             # puts everything where the last frame has it
var _shown: Array = []         # cars in the picture
var _was := {}                 # car -> visible before the film
var _figures: Array[Node3D] = []
var _overlay: CanvasLayer
var _say: Label
var _fade: ColorRect
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_i := 0
var _done := false


func _init(p_race: RaceDirector) -> void:
	race = p_race


func _ready() -> void:
	cam = Camera3D.new()
	cam.far = maxf(float(Config.physics.camera.far), 600.0)
	cam.near = 0.08
	add_child(cam)
	for k in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx.append(p)
	_build_overlay()


func _build_overlay() -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 6
	add_child(_overlay)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	_overlay.add_child(root)
	root.gui_input.connect(func(e: InputEvent) -> void:
		if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed:
			skip())
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.offset_top = 0.0 if top else -90.0
		bar.offset_bottom = 90.0 if top else 0.0
		root.add_child(bar)
	_say = UiWidgets.label("", 40, &"Bold")
	_say.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_say.offset_top = -86.0
	_say.offset_bottom = -8.0
	_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_say.add_theme_color_override("font_color", Color.WHITE)
	_say.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_say)
	var skip_b := Button.new()
	skip_b.name = "SkipFilm"
	skip_b.text = "SKIP"
	skip_b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip_b.offset_left = -200.0
	skip_b.offset_right = -24.0
	skip_b.offset_top = 6.0
	skip_b.offset_bottom = 84.0
	skip_b.pressed.connect(skip)
	root.add_child(skip_b)
	_fade = ColorRect.new()
	_fade.color = Color(UiTheme.INK, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_fade)


# --- playing ---------------------------------------------------------------------------------------------------------

## Plays the shots. `cast` are the only cars in the picture; `end` runs once, however the film ends.
func play(cast: Array, shots: Array, end: Callable = Callable()) -> void:
	_shots = shots
	_end = end
	_shown = cast
	for c: CarController in race.film_cars():
		_was[c] = c.visible
		c.visible = cast.has(c)
	for c: CarController in cast:
		c.hide_tag()
		c.set_camera_fade(false)
	race.film_stage(true)
	_enter(0)
	cam.make_current()


func _enter(i: int) -> void:
	_i = i
	_st = 0.0
	_fired = {}
	var s: Dictionary = _shots[i]
	_say.text = str(s.get("say", _say.text if bool(s.get("keep_say", false)) else ""))
	if s.has("enter"):
		(s.enter as Callable).call()
	(s.run as Callable).call(0.0, 0.0)
	cam.reset_physics_interpolation()


func _physics_process(dt: float) -> void:
	if _done or _i < 0:
		return
	time += dt
	_st += dt
	var s: Dictionary = _shots[_i]
	var sounds: Array = s.get("sfx", [])
	for k in sounds.size():
		if _st >= float(sounds[k][0]) and not _fired.has(k):
			_fired[k] = true
			_sound(str(sounds[k][1]), float(sounds[k][2]))
	(s.run as Callable).call(minf(_st, float(s.d)), clampf(_st / float(s.d), 0.0, 1.0))
	if _st >= float(s.d):
		if _i + 1 < _shots.size():
			_enter(_i + 1)
		else:
			_finish()


func skip() -> void:
	if time >= SKIP_S:
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	if _end.is_valid():
		_end.call()
	for c: CarController in _was:
		if is_instance_valid(c):
			c.visible = _was[c]
			c.set_camera_fade(not c.is_player)
	for n in _figures:
		n.queue_free()
	_figures.clear()
	race.film_stage(false)
	finished.emit()
	queue_free()


func _sound(sound: String, db: float) -> void:
	var path := CutscenePlayer.sfx_path(sound)
	if path == "":
		return
	var p := _sfx[_sfx_i]
	_sfx_i = (_sfx_i + 1) % _sfx.size()
	p.stream = load(path)
	p.volume_db = db
	p.play()


# --- cameras and cars ------------------------------------------------------------------------------------------------

## A point given as right, up and forward of a car, level with the road.
func _rel(car: CarController, v: Vector3) -> Vector3:
	return Transform3D(Basis(Vector3.UP, -car.model.heading), car.position) * Vector3(v.x, v.y, -v.z)


## `side` m beside a point, on whichever side of the heading is not inside something solid.
func _beside(mid: Vector3, heading: float, side: float, up: float) -> Vector3:
	var eye := mid + Basis(Vector3.UP, -heading) * Vector3(side, up, 1.0)
	if race.track.solid_top(Vector2(eye.x, eye.z)) > eye.y:
		eye = mid + Basis(Vector3.UP, -heading) * Vector3(-side, up, 1.0)
	return eye


func _aim(eye: Vector3, look: Vector3, fov: float, roll: float = 0.0) -> void:
	eye.y = maxf(eye.y, race.track.height_at(Vector2(eye.x, eye.z)) + 0.35)
	cam.position = eye
	if eye.distance_squared_to(look) > 0.0001:
		cam.look_at(look, Vector3.UP)
	cam.rotate_object_local(Vector3(0, 0, 1), deg_to_rad(roll))
	cam.fov = CutscenePlayer.wide_fov(fov)


func _pose(car: CarController, pos: Vector2, heading: float, speed: float, brake: bool, cut: bool, steer: float = 0.0, smoke: bool = false) -> void:
	var flags := RaceRecording.BRAKE if brake else 0
	car.show_pose(pos, heading, Vector2(sin(heading), -cos(heading)) * speed, steer, flags, 1.0, cut)
	car.film_smoke(smoke)


## Short ~2.0 s Most Wanted-style major crash cutscene: dramatic impact camera sweep with sparks and smoke.
func major_crash(car: CarController, _impact_pos: Vector2) -> void:
	var start_pos := car.position
	var h := car.model.heading
	var shots: Array = [
		{"d": 1.1, "say": "MAJOR CRASH", "sfx": [[0.0, "wall_hit", 0.0], [0.05, "metal_clang", -2.0]], "enter": func() -> void:
			car.spark_burst(Color(1.0, 0.92, 0.72), 28)
			car.film_smoke(true),
		"run": func(_t: float, u: float) -> void:
			var eye := _beside(start_pos, h, lerpf(4.2, 6.2, u), lerpf(1.1, 2.2, u))
			_aim(eye, start_pos + Vector3(0, 0.7, 0), lerpf(38.0, 48.0, u), lerpf(-7.0, 4.0, u))},
		{"d": 0.9, "keep_say": true, "run": func(_t: float, u: float) -> void:
			var eye := _rel(car, Vector3(lerpf(5.0, 7.5, u), lerpf(1.8, 3.0, u), lerpf(4.5, -5.0, u)))
			_aim(eye, start_pos + Vector3(0, 0.65, 0), 46.0, lerpf(3.0, 0.0, u))},
	]
	play(race.film_cars(), shots, func() -> void:
		car.film_smoke(false))


## Short ~1.35 s spike strip cutscene: low wheel-level close-up as the tires shred on the spikes.
func spike_hit(car: CarController) -> void:
	var start_pos := car.position
	var shots: Array = [
		{"d": 1.35, "say": "TIRES SPIKED", "sfx": [[0.0, "spike_hit", 0.0]], "enter": func() -> void:
			car.spark_burst(Color(1.0, 0.92, 0.72), 24)
			car.film_smoke(true),
		"run": func(_t: float, u: float) -> void:
			var eye := _rel(car, Vector3(lerpf(2.8, 3.8, u), lerpf(0.45, 0.85, u), lerpf(2.4, -1.8, u)))
			_aim(eye, start_pos + Vector3(0, 0.35, 0), lerpf(34.0, 44.0, u), lerpf(-5.0, 3.0, u))},
	]
	play(race.film_cars(), shots, func() -> void:
		car.film_smoke(false))


# --- the pursuit start -----------------------------------------------------------------------------------------------

## police: the player's car. suspects: the cars it chases. path: the road they are all on. Each ends where it stands now.
func start(police: CarController, suspects: Array, path: PathSamples, police_mps: float, suspect_mps: float) -> void:
	var parked := parked_next
	parked_next = not parked_next
	var ends := {}
	for c: CarController in [police] + suspects:
		var i := path.nearest_index(c.model.pos, -1)
		var s := i * path.ds
		var h := path.heading_at_s(s)
		ends[c] = {"s": s, "lat": (c.model.pos - path.pos_at_s(s)).dot(Vector2(cos(h), sin(h))), "pos": c.model.pos, "heading": c.model.heading}
	var mine: Dictionary = ends[police]
	var kerb := minf(race.track.road_width * 0.5 - 1.2, 5.5)
	var place := func(t: float, cut: bool) -> void:
		var out := smoothstep(ChaseScenes.RAMP_FROM, ChaseScenes.start_length() - 1.2, t)
		var side := lerpf(kerb if parked else float(mine.lat), float(mine.lat), out)
		var here := ChaseScenes.at(path, ChaseScenes.police_s(t, mine.s, parked, police_mps), side)
		var turn := 0.0 if not parked else -0.35 * sin(PI * clampf((t - ChaseScenes.RAMP_FROM) / 1.6, 0.0, 1.0))
		_pose(police, here[0], float(here[1]) + turn, ChaseScenes.police_speed(t, parked, police_mps), false, cut, 0.0, t > ChaseScenes.RAMP_FROM and t < ChaseScenes.RAMP_FROM + 0.8)
		police.set_siren(t >= 3.1)
		for k in suspects.size():
			var e: Dictionary = ends[suspects[k]]
			var t0 := t + k * 0.12   # several of them go by one after the other
			var there := ChaseScenes.at(path, ChaseScenes.suspect_s(minf(t0, ChaseScenes.start_length()), e.s, mine.s, parked, police_mps), e.lat)
			_pose(suspects[k], there[0], there[1], ChaseScenes.suspect_speed(e.s, mine.s, parked, police_mps), false, cut)
			# not yet on an open road: it has not come into the picture
			(suspects[k] as CarController).visible = path.closed or ChaseScenes.suspect_s(t0, e.s, mine.s, parked, police_mps) >= 0.0
	var from := [0.0]
	for d in ChaseScenes.START_SHOTS:
		from.append(float(from[-1]) + d)
	var car_name := (suspects[0] as CarController).stats_override.full_name() if (suspects[0] as CarController).stats_override != null else Config.car((suspects[0] as CarController).car_id).full_name()
	var fixed := [Vector3.ZERO]
	var shots: Array = [
		{"d": ChaseScenes.START_SHOTS[0], "sfx": [[0.3, "radio", -6]], "run": func(t: float, u: float) -> void:
			place.call(from[0] + t, false)
			if parked:   # a slow push in from the road
				_aim(_rel(police, Vector3(-7.0, 1.3, 8.0).lerp(Vector3(-4.6, 1.2, 5.6), u)), _rel(police, Vector3(0, 0.7, 0)), 46.0)
			else:        # beside it, travelling with it
				_aim(_rel(police, Vector3(-4.6, 1.3, 5.4).lerp(Vector3(-4.2, 1.2, 4.6), u)), _rel(police, Vector3(0, 0.7, 0)), 46.0)},
		{"d": ChaseScenes.START_SHOTS[1], "sfx": [[0.35, "whoosh", -2]], "enter": func() -> void:
			# on the road, so that no wall stands across the picture
			var at := ChaseScenes.at(path, ChaseScenes.police_s(from[1], mine.s, parked, police_mps) - 6.5, clampf(float(mine.lat) - 1.8, -kerb, kerb))
			var p: Vector2 = at[0]
			fixed[0] = Vector3(p.x, race.track.height_at(p) + 1.4, p.y), "run": func(t: float, _u: float) -> void:
			place.call(from[1] + t, false)
			_aim(fixed[0], (suspects[0] as CarController).position + Vector3.UP * 0.8, 52.0)},
		{"d": ChaseScenes.START_SHOTS[2], "say": "Dispatch: \"All units: %s ahead, not stopping. Bring it in.\"" % car_name,
			"sfx": [[0.0, "switch", 0], [0.1, "siren", -5]], "run": func(t: float, u: float) -> void:
			place.call(from[2] + t, false)
			_aim(_rel(police, Vector3(1.6, 1.1, 5.0).lerp(Vector3(1.0, 1.1, 4.0), u)), _rel(police, Vector3(0, 1.0, 0)), 42.0, 4.0)},
		{"d": ChaseScenes.START_SHOTS[3], "keep_say": true, "sfx": [[0.0, "skid_loop", -10]], "run": func(t: float, _u: float) -> void:
			place.call(from[3] + t, false)
			_aim(_rel(police, PULL_OUT_EYE), _rel(police, Vector3(0, 0.8, 14.0)), 52.0)},
		{"d": ChaseScenes.START_SHOTS[4], "sfx": [[0.0, "siren", -10]], "run": func(t: float, u: float) -> void:
			place.call(from[4] + t, false)
			var k := smoothstep(0.0, 1.0, u)
			var cfg: Dictionary = Config.physics.camera
			var fin := CameraRig.pose(police.position, police.model.heading, 0.0, 0.0, cfg)
			var eye := _rel(police, PULL_OUT_EYE).lerp(fin[0], k)
			_aim(eye, _rel(police, Vector3(0, 0.8, 14.0)).lerp(fin[1], k), 52.0)
			cam.fov = lerpf(CutscenePlayer.wide_fov(52.0), float(cfg.fov), k)},
	]
	play([police] + suspects, shots, func() -> void:
		for c: CarController in ends:
			c.film_smoke(false)
			c.place({"pos": ends[c].pos, "heading": ends[c].heading})
		police.set_siren(true))


# --- takedown and arrest ---------------------------------------------------------------------------------------------

## victim is taken down by hunter (null: spikes, a roadblock or a wall). full adds the spin and the arrest; a short one
## is the hit and the wreck. look: how the arrested driver is dressed.
func takedown(victim: CarController, hunter: CarController, full: bool, arrest: bool, look: Dictionary, mine: bool, others: Array = []) -> void:
	var pos := victim.model.pos
	var heading := victim.model.heading
	var vel := victim.model.vel
	var way := vel.normalized() if vel.length() > 1.0 else Vector2(sin(heading), -cos(heading))
	var hit_v := maxf(vel.length(), 12.0)
	var stop := _free_spot(pos, way, clampf(hit_v * 0.9, 8.0, 26.0))
	var rest := heading + 2.4
	var from := pos - way * 11.0   # close behind, however far off the race had it
	var chase_h := atan2(way.x, -way.y)
	var park := stop - way * 9.0
	var cast: Array = [victim]
	if hunter != null:
		cast.append(hunter)
	cast.append_array(others)
	var spin := func(u: float, cut: bool) -> void:   # slides on, turning, and stops
		var k := 1.0 - (1.0 - u) * (1.0 - u)
		_pose(victim, pos.lerp(stop, k), lerp_angle(heading, rest, k), hit_v * (1.0 - u), true, cut, 0.6, u < 0.85)
	var shots: Array = [
		{"d": 1.2, "sfx": [[0.6, "impact", 0], [0.62, "metal_clang", -3]], "run": func(t: float, _u: float) -> void:
			# the last 0.6 s before the hit at half speed
			var back := maxf(0.6 - t * 0.5, 0.0)
			_pose(victim, pos - vel * back, heading, vel.length(), false, t == 0.0)
			if hunter != null:
				_pose(hunter, from.lerp(pos - way * 4.6, t / 1.2) - way * back * 6.0, chase_h, hit_v + 3.0, false, t == 0.0)
			var mid := victim.position.lerp(hunter.position if hunter != null else victim.position, 0.5)
			_aim(_beside(mid, heading, 8.5, 0.9), mid + Vector3.UP * 0.6, 46.0)},
	]
	if full:
		shots.append({"d": 1.5, "sfx": [[0.0, "skid_loop", -4]], "run": func(_t: float, u: float) -> void:
			spin.call(u, false)
			_aim(victim.position + Basis(Vector3.UP, -heading) * Vector3(1.5, 1.6, -7.0 - 3.0 * u), victim.position + Vector3.UP * 0.6, 50.0)})
	var say := "Dispatch: \"Vehicle stopped. Move in.\"" if mine else "Dispatch: \"Suspect vehicle disabled.\""
	shots.append({"d": 1.1, "say": say, "sfx": [[0.0, "radio", -6]], "run": func(_t: float, u: float) -> void:
		spin.call(1.0, false)
		victim.film_smoke(true)
		if hunter != null:
			_pose(hunter, (pos - way * 4.6).lerp(park, 1.0 - (1.0 - u) * (1.0 - u)), chase_h, 6.0 * (1.0 - u), true, false)
		var eye := _rel(hunter, Vector3(2.4, 2.1, -5.5)) if hunter != null else victim.position - Vector3(way.x, 0, way.y) * 10.0 + Vector3.UP * 2.0
		_aim(eye, victim.position + Vector3.UP * 0.6, 44.0)})
	if arrest:
		shots.append_array(_arrest_shots(victim, hunter, look, mine))
	play(cast, shots, func() -> void:
		victim.film_smoke(false)
		victim.place({"pos": stop, "heading": rest})
		if hunter != null:
			hunter.place({"pos": park, "heading": chase_h}))


## The arrest alone, for a car already standing where it was stopped.
func arrest(victim: CarController, look: Dictionary) -> void:
	play([victim], _arrest_shots(victim, null, look, false))


## Calm: raised hands, then hands behind the back, an officer beside. No force, no weapons; the figures never walk.
func _arrest_shots(victim: CarController, _hunter: CarController, look: Dictionary, mine: bool) -> Array:
	var driver := DriverModel.make(look)
	var officer := DriverModel.make(OFFICER)
	for d: DriverModel in [driver, officer]:
		d.visible = false
		add_child(d)
		_figures.append(d)
	var stand := func() -> void:
		var right := Vector3(cos(victim.model.heading), 0.0, sin(victim.model.heading))
		var fwd := Vector3(sin(victim.model.heading), 0.0, -cos(victim.model.heading))
		var at := victim.position + right * 2.1
		var face := victim.position + right * 4.3 + fwd * 0.2
		driver.position = at
		officer.position = face
		for d: DriverModel in [driver, officer]:
			d.position.y = race.track.height_at(Vector2(d.position.x, d.position.z))
			d.visible = true
		driver.look_at(Vector3(face.x, driver.position.y, face.z))
		officer.look_at(Vector3(at.x, officer.position.y, at.z))
	var side := func(v: Vector3) -> Vector3:   # around the two figures: across, up, along the line between them
		var mid := driver.position.lerp(officer.position, 0.5)
		var along := (officer.position - driver.position).normalized()
		var across := along.cross(Vector3.UP).normalized()
		if across.dot(victim.position - mid) > 0.0:
			across = -across
		return mid + across * v.x + Vector3.UP * v.y + along * v.z
	return [
		{"d": 1.6, "sfx": [[0.0, "radio", -8]], "enter": func() -> void:
			stand.call()
			driver.pose("hands_up"), "run": func(_t: float, u: float) -> void:
			_aim(side.call(Vector3(8.0 - 2.0 * u, 1.8, -1.0)), side.call(Vector3(0, 1.1, 0)), 42.0)},
		{"d": 2.2, "say": "Dispatch: \"%s\"" % ("Got the driver. One in custody." if mine else "One in custody. Good work."),
			"sfx": [[0.1, "cloth", -4], [0.7, "clink", -2]], "enter": func() -> void:
			driver.pose("behind")
			officer.pose("hold")
			officer.position = driver.position + driver.global_basis.x * 0.7 + driver.global_basis.z * 0.25
			officer.rotation = driver.rotation, "run": func(_t: float, u: float) -> void:
			_aim(side.call(Vector3(4.2 - 0.4 * u, 1.4, 0.3)), side.call(Vector3(0, 1.2, 0)), 38.0)},
		{"d": 2.0, "keep_say": true, "run": func(_t: float, u: float) -> void:
			var k := smoothstep(0.0, 1.0, u)
			_aim(side.call(Vector3(5.0 + 7.0 * k, 1.6 + 7.0 * k, -2.0 - 4.0 * k)), side.call(Vector3(0, 0.8, 0)), 46.0)
			_fade.color.a = smoothstep(0.65, 1.0, u)},
	]


## The end of a spin on free road: along the way the car was going, held on the road and short of anything solid.
func _free_spot(pos: Vector2, way: Vector2, dist: float) -> Vector2:
	var path: PathSamples = race.track.roads[0]
	var best := pos
	var hw := race.track.road_width * 0.5 - 1.5
	for k in 8:
		var q := pos + way * dist * (k + 1) / 8.0
		var near: PathSamples = path
		var far := INF
		var at := Vector2.ZERO
		for r: PathSamples in race.track.roads:
			var i := r.nearest_index(q, -1)
			var d := r.points[i].distance_to(q)
			if d < far:
				far = d
				near = r
				at = r.points[i]
		if far > hw:
			q = at + (q - at).limit_length(maxf(hw, 0.0))
		if race.track.solid_top(q) > race.track.height_at(q) + 0.5:
			break
		best = q
	return best
