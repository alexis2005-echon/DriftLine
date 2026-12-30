class_name CutscenePlayer
extends Node3D
## GDM-28: plays one film of data/cutscenes.json with the game's own track, cars, sky and engine sounds. Nothing is simulated or
## awarded: every pose is a function of time. Before a race it films the race's own track and cars and puts them back;
## on its own (a story film watched again, the prologue, the ending) it builds what it needs.
##
##   var p := CutscenePlayer.new(); add_child(p)
##   await p.prepare("king_dex", {...})   # behind the loading screen; {} = build everything
##   p.play(); await p.finished           # also when skipped. Then release() (races only) and queue_free().

signal finished

const HERO_LAYER := 2          # visual layer of the car cut out of the background on a name card
const SKIP_FADE := 0.25

var film: Dictionary = {}
var lines: Array = []          # [[speaker, text], ...]; "say" entries point into it
var words := {}                # {name} -> text for cards: "{king.car}", "{route}" ...
var track: Track
var cars := {}                 # cast name -> CarController
var garage: Node3D
var cam: Camera3D
var time := 0.0                # seconds since the film started
var length := 0.0
var tap_skips := false         # a race intro: a tap anywhere ends it

var _ctx: Dictionary = {}
var _guests := {}              # cars borrowed from the race -> what to put back
var _shots: Array = []
var _starts := PackedFloat32Array()
var _i := -1
var _st := 0.0                 # scene time inside the shot (slow motion and freezes stretch it)
var _playing := false
var _skip := -1.0
var _we: WorldEnvironment
var _sun: DirectionalLight3D
var _env: Environment
var _day := {}
var _time_cfg := {}
var _hour := -1.0
var _corners: Array[float] = []
var _skid: SkidMarks
var _rig: Array[OmniLight3D] = []
var _lights := {}              # car -> {head, flares}
var _post: ShaderMaterial
var _front: Control
var _cut_vp: SubViewport
var _cut_cam: Camera3D
var _cut_rect: TextureRect
var _freeze := {}
var _music: AudioStreamPlayer
var _sfx: Array[AudioStreamPlayer] = []
var _sfx_i := 0
var _fired := {}
var _ear := ""
var _blend := {}
var _engine_db := 0.0
var _side := 1.0               # -1: the shot is mirrored because something stood in the way


# --- setup ---------------------------------------------------------------------------------------------------------

func _enter_tree() -> void:
	GameDialog.hold(true)   # no window over the story


func _exit_tree() -> void:
	GameDialog.hold(false)


## ctx {} builds a world of its own. Before a race: {track, env, sun, hour, look, cars: {name: CarController}, words}.
## `look` is the blended preset the race shows (weather included).
func prepare(id: String, ctx: Dictionary = {}) -> void:
	add_to_group("cutscene")
	film = Cutscenes.film(id)
	_ctx = ctx
	lines = Cutscenes.lines(film)
	words = ctx.get("words", {})
	if film.has("chapter"):
		var ch: Dictionary = Campaign.config().chapters[int(film.chapter) - 1]
		words = words.merged({"ch.no": "CHAPTER %d" % int(film.chapter), "ch.name": str(ch.name).to_upper(), "ch.color": ch.color,
			"ch.sub": "%s · TIER %s" % [str(MapPack.definition(str(ch.map)).name).get_slice(" (", 0).to_upper(), ch.tier]})
	_time_cfg = WorldClock.load_config()
	_build_overlay()
	if not ctx.has("env"):
		_we = WorldEnvironment.new()
		_env = Environment.new()
		_we.environment = _env
		add_child(_we)
		_sun = DirectionalLight3D.new()
		add_child(_sun)
	else:
		_env = ctx.env
		_sun = ctx.sun
	var spec := str(film.get("track", ""))
	_day = EnvPreset.day_frames(EnvPreset.load_config(), EnvPreset.map_of_track(spec if spec != "" else str(ctx.get("spec", ""))))
	if ctx.has("track"):
		track = ctx.track
		if track.get_parent() == null:   # handed over by a race that is gone
			add_child(track)
	else:
		track = Track.new()
		add_child(track)
		await track.load_from(Config.track_data(spec))
	_find_corners()
	LoadPacer.at(0.9, "Setting the scene")
	await _build_cars()
	_shots = (film.shots as Array).filter(func(s: Dictionary) -> bool:   # a shot of a rival that is not there
		return not s.has("needs") or cars.has(str(s.needs)))
	for s: Dictionary in _shots:
		_starts.append(length)
		length += float(s.d)
	for s: Dictionary in _shots:
		if s.has("garage") and garage == null:
			garage = preload("res://scripts/cutscenes/cutscene_garage.gd").new()
			add_child(garage)
			garage.build(cars)
			if _we == null:
				push_error("Cutscene: a garage shot needs its own world")
	_skid = SkidMarks.new()
	add_child(_skid)
	_skid.set_cap(SkidMarks.cap_for(Config.physics.get("perf", {})))
	for k in 2:
		var o := OmniLight3D.new()
		o.omni_range = 9.0
		o.omni_attenuation = 0.8
		o.visible = false
		add_child(o)
		_rig.append(o)
	cam = Camera3D.new()
	cam.far = maxf(float(Config.physics.camera.far), 600.0)
	cam.near = 0.08
	add_child(cam)
	for k in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	_load_music(film.get("music", {}))
	_engine_db = AudioManager._engine.base_volume_db
	_first_frame()


## The film's first picture, so shaders compile and meshes upload behind the loading screen.
func _first_frame() -> void:
	cam.make_current()
	CarController.set_beam_fade(false)
	_enter(0)
	for c: CarController in cars.values():
		if not _shots[0].has("garage"):
			c.visible = true


func play() -> void:
	if film.has("music"):
		AudioManager.hold_music(true)
	_fired.clear()
	time = 0.0
	_enter(0)
	_playing = true


## Puts the race's cars and light back as they were. The race places its cars again afterwards.
func release() -> void:
	AudioManager.hold_music(false)
	AudioManager._engine.base_volume_db = _engine_db
	CarController.set_beam_fade(true)
	for c: CarController in _guests:
		var was: Dictionary = _guests[c]
		for n: Node in was.added:
			n.queue_free()
		if was.smoke:
			c._smoke = null
		for e: CPUParticles3D in _emitters(c):
			e.emitting = false
			e.visible = true
		c._sparks.visible = true
		c.visible = true
		c.motion.reset()
		c.set_camera_fade(not c.is_player)
		c.set_road_light(was.road_light)
		c._snap_lights = true


func _emitters(c: CarController) -> Array:
	return [c._smoke, c._dust, c._gravel, c._flame].filter(func(e: Variant) -> bool: return e != null)


## The cast: the race's own cars where it has them, the rest are built.
func _build_cars() -> void:
	var from_race: Dictionary = _ctx.get("cars", {})
	var cast: Dictionary = film.get("cast", {}).duplicate()
	if cast.has("king") and from_race.has("r1"):      # a duel: the only rival is the King, or Jace
		from_race["king"] = from_race.r1
	if _shots_use_grid():      # a race intro shows everybody; a story film only its own cast
		for key: String in from_race:
			cast.get_or_add(key, {})
	var near := {}             # the lamp shapes cost a second look at the model: only for cars the camera goes close to
	for s: Dictionary in film.shots:
		near[str(s.get("cam", {}).get("of", ""))] = true
		near[str(s.get("focus", ""))] = true
	var lit: bool = film.get("lamps", false) or film.has("hour") or not _ctx.has("env") or float(_ctx.get("look", {}).get("lamp", 1.0)) > 0.0
	for key: String in cast:
		if LoadPacer.due():
			await LoadPacer.frame()
		var d: Dictionary = cast[key]
		var c: CarController = from_race.get(key, null)
		if c != null:
			_guests[c] = {"added": [], "smoke": false, "road_light": c._spots_on}
			c.hide_tag()
			c.set_camera_fade(false)
			if c._smoke == null:
				c._build_smoke()
				c._smoke.amount = maxi(c.smoke_max, 1)
				_guests[c].smoke = true
				_guests[c].added.append(c._smoke)
		else:
			c = _make_car(d)
			add_child(c)
			c.setup(track, c.car_id, true)   # true: the player's build has the smoke and flame emitters
		c._sparks.visible = false            # restart() on a cut would throw a burst
		c.visible = false
		cars[key] = c
		var st: CarStats = c.stats_override if c.stats_override != null else Config.car(c.car_id)
		words[key + ".car"] = st.full_name().to_upper()
		words[key + ".tier"] = "TIER " + st.tier
		words[key + ".pr"] = "PR %d" % st.total_rating() if not st.special else ""
		words[key + ".name"] = c.driver_name.to_upper() if c.driver_name != "" else st.display_name.to_upper()
		_lights[c] = _dress_lights(c, lit and near.has(key))


func _shots_use_grid() -> bool:
	return not film.has("cast")


## cast entry: player (the car of the last race), paint (this car as the player painted it), king: chapter, look: a named driver, or car + color + kit.
func _make_car(d: Dictionary) -> CarController:
	var c := CarController.new()
	c.car_id = Cutscenes.king_car(int(d.king)) if d.has("king") else int(d.get("car", 1))
	if d.get("player", false):
		c.car_id = int(_ctx.get("player_car", c.car_id))
	if d.get("player", false) or d.get("paint", false):
		var paint := JsonData.load_file("res://data/paint.json")
		c.body_color = Paint.color_for(GameState.profile, c.car_id, paint)
		var st: Variant = Paint.stripe_for(GameState.profile, c.car_id, paint)
		c.stripe_color = st if st is Color else Color(0, 0, 0, 0)
		c.kit = GameState.equipped_kit(c.car_id)
		c.decals = Liveries.dressed(GameState.profile, c.car_id, DecalSet.on(GameState.profile, c.car_id), paint)
		c.paint_finish = Paint.finish_for(GameState.profile, c.car_id, paint)
	var who := str(d.get("look", Campaign.config().chapters[int(d.king) - 1].king if d.has("king") else ""))
	var look := Cutscenes.look(who)
	if look.has("color"):
		c.body_color = Color.html(str(look.color))
	if who != "":
		c.kit = Cutscenes.look_kit(who, c.car_id)
		c.driver_name = Campaign.speaker_name(who)
	if d.has("color"):
		c.body_color = Color.html(str(d.color))
	if look.has("color") or d.has("color"):
		c.paint_finish = {}   # a colour given by the scene covers the player's livery
	c.police = bool(d.get("police", false))
	if not d.get("player", false) and not d.get("paint", false) and not c.police:
		c.decals = RivalDecals.set_for(c.driver_name, c.car_id, c.body_color if c.body_color is Color else RivalDecals.stock_paint(c.car_id))
	return c


## The real lamp shapes of the model glow (the race draws two plain boxes, which show in a close-up), with a flare each.
func _dress_lights(c: CarController, close_up: bool) -> Dictionary:
	var out := {"head": null, "flares": []}
	if not close_up:
		return out
	var body := (c.get_child(0) as Node3D).get_child(0) as Node3D
	var made := head_mesh(c.car_id)
	var added: Array = _guests[c].added if _guests.has(c) else []
	if made.mesh != null:
		var mi := MeshInstance3D.new()
		mi.mesh = made.mesh
		mi.material_override = glow_mat(Color(1.0, 0.95, 0.82), 5.0)
		mi.visible = false
		body.add_child(mi)
		out.head = mi
		added.append(mi)
	for p: Vector3 in made.at:
		var f := flare(Color(1.0, 0.93, 0.78), 1.5)
		f.position = p + Vector3(0, 0, -0.06)
		f.visible = false
		body.add_child(f)
		out.flares.append(f)
		added.append(f)
	return out


static func glow_mat(col: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Headlamp faces of a roster car, lifted a few millimetres, and the middle of the left and right lamp.
static func head_mesh(id: int) -> Dictionary:
	if CarGlb.path_for(id) == "":
		return {"mesh": null, "at": []}
	var tris: PackedVector3Array = CarGlb.soup_for(id).head
	if tris.is_empty():
		return {"mesh": null, "at": []}
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sum := [Vector3.ZERO, Vector3.ZERO]
	var area := [0.0, 0.0]
	for i in range(0, tris.size() - 2, 3):
		var n := (tris[i + 1] - tris[i]).cross(tris[i + 2] - tris[i])
		var a := n.length()
		if a < 0.000001:
			continue
		n /= a
		if n.z > 0.0:
			n = -n
		var mid := (tris[i] + tris[i + 1] + tris[i + 2]) / 3.0
		var side := 0 if mid.x < 0.0 else 1
		sum[side] += mid * a
		area[side] += a
		for k in 3:
			st.set_normal(n)
			st.add_vertex(tris[i + k] + n * 0.006)
	var at: Array[Vector3] = []
	for s in 2:
		if area[s] > 0.0:
			at.append(sum[s] / area[s])
	return {"mesh": st.commit(), "at": at}


static var _flare_tex: GradientTexture2D

static func flare(col: Color, size: float) -> MeshInstance3D:
	if _flare_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.1, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.1), Color(1, 1, 1, 0)])
		_flare_tex = GradientTexture2D.new()
		_flare_tex.gradient = g
		_flare_tex.fill = GradientTexture2D.FILL_RADIAL
		_flare_tex.fill_from = Vector2(0.5, 0.5)
		_flare_tex.fill_to = Vector2(1.0, 0.5)
		_flare_tex.width = 128
		_flare_tex.height = 128
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = _flare_tex
	m.albedo_color = col
	m.disable_fog = true
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_overlay() -> void:
	var post_layer := CanvasLayer.new()
	post_layer.layer = 60
	add_child(post_layer)
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post = ShaderMaterial.new()
	_post.shader = load("res://assets/shaders/cutscene.gdshader")
	r.material = _post
	post_layer.add_child(r)
	for k in 3:
		var l := CanvasLayer.new()
		l.layer = 61 + k
		add_child(l)
		if k == 1:
			_cut_rect = TextureRect.new()
			_cut_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
			_cut_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_cut_rect.stretch_mode = TextureRect.STRETCH_SCALE
			_cut_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_cut_rect.visible = false
			l.add_child(_cut_rect)
			continue
		var o: Control = preload("res://scripts/cutscenes/cutscene_overlay.gd").new()
		o.film = self
		o.behind = k == 0
		o.set_anchors_preset(Control.PRESET_FULL_RECT)
		o.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_child(o)
		if k == 2:
			_front = o
			_add_skip(l)
	_cut_vp = SubViewport.new()
	_cut_vp.transparent_bg = true
	_cut_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_cut_vp.msaa_3d = Viewport.MSAA_2X
	add_child(_cut_vp)
	_cut_cam = Camera3D.new()
	_cut_cam.cull_mask = 1 << (HERO_LAYER - 1)
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.82, 0.95)
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_cut_cam.environment = e
	_cut_vp.add_child(_cut_cam)
	_cut_rect.texture = _cut_vp.get_texture()


func _load_music(m: Dictionary) -> void:
	if m.is_empty():
		return
	_music.stream = load("res://assets/audio/music/%s.ogg" % m.file)
	_music.volume_db = float(m.get("db", -4.5))


# --- playing -------------------------------------------------------------------------------------------------------

func _add_skip(layer: CanvasLayer) -> void:
	var inset := SafeArea.insets(get_viewport())
	var b := UiWidgets.button("SKIP", "secondary", UiTheme.BTN_SECONDARY, 32)
	b.name = "Skip"
	b.theme = UiTheme.get_theme()
	b.focus_mode = Control.FOCUS_NONE
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -268.0 - inset.z
	b.offset_right = -48.0 - inset.z
	b.offset_top = 40.0 + inset.y
	b.offset_bottom = 40.0 + inset.y + UiTheme.BTN_SECONDARY
	b.pressed.connect(skip)
	layer.add_child(b)


func skip() -> void:
	if _playing and _skip < 0.0:
		_skip = 0.0


func _unhandled_input(e: InputEvent) -> void:
	if tap_skips and time > 0.4 and (e is InputEventScreenTouch or e is InputEventMouseButton) and e.is_pressed():
		skip()


func shot() -> Dictionary:
	return _shots[_i] if _i >= 0 else {}


## Seconds since the current shot started.
func shot_time() -> float:
	return time - _starts[_i] if _i >= 0 else 0.0


func freeze_info() -> Dictionary:
	return _freeze


func fade() -> float:
	return clampf(_skip / SKIP_FADE, 0.0, 1.0) if _skip >= 0.0 else 0.0


func _physics_process(dt: float) -> void:
	if not _playing:
		return
	time += dt
	if _skip >= 0.0:
		_skip += dt
		_music.volume_db -= dt * 120.0
	if time >= length or _skip > SKIP_FADE + 0.05:
		_finish()
		return
	var m: Dictionary = film.get("music", {})
	if not m.is_empty() and time >= float(m.get("start", 0.0)) and not _fired.has("music"):
		_fired["music"] = true
		_music.play(float(m.get("from", 0.0)))
	var out := float(m.get("fade_out", 0.0))
	if out > 0.0 and time > length - out and _skip < 0.0:
		_music.volume_db = float(m.get("db", -4.5)) - 50.0 * pow((time - length + out) / out, 2.0)
	while _i + 1 < _shots.size() and time >= _starts[_i + 1]:
		_enter(_i + 1)
	var s := shot()
	var rt := shot_time()
	var rate := _rate(s, rt)
	_st += dt * rate
	_apply_hour(s, rt)
	_pose_cars(s, rate, false, dt)
	_pose_camera(s, rt)
	_pose_rig(s)
	_update_freeze(s, rt)
	_play_sounds(s, rt, dt)
	if garage != null:
		garage.update(s.get("garage", {}), rt)
	_update_post(s, rt)


func _finish() -> void:
	_playing = false
	_music.stop()
	AudioManager.engine_stop(self)
	finished.emit()


func _enter(i: int) -> void:
	_i = i
	_st = 0.0
	_fired = {"music": true} if _fired.has("music") else {}
	var s := shot()
	var inside := s.has("garage")
	if garage != null:
		garage.visible = inside
		if _we != null:
			_we.environment = garage.env if inside else _env
		_sun.visible = not inside
	track.visible = not inside
	if s.has("music"):          # the song changes with this cut; {} stops it
		_music.stop()
		if not (s.music as Dictionary).is_empty() and _playing:
			_load_music(s.music)
			_music.play(float(s.music.get("from", 0.0)))
	_hour = -1.0
	_apply_hour(s, 0.0)
	if not bool(s.get("keep_marks", true)):
		_skid.clear()
	var list := _present(s)
	for key: String in cars:
		cars[key].visible = not inside and list.has(key)
	_side = 1.0
	_pose_cars(s, 1.0, true, 0.0)
	_pick_side(s)
	_pose_camera(s, 0.0)
	cam.reset_physics_interpolation()
	var ear := str(s.get("ear", _ear))
	if ear != _ear:
		_ear = ear
		if cars.has(ear):
			AudioManager.engine_start(cars[ear].car_id, self)


## 1 = real time. "slow": [[from, to, rate], ...] in seconds of the shot; a freeze stops the cars.
func _rate(s: Dictionary, rt: float) -> float:
	var r := 1.0
	for w: Array in s.get("slow", []):
		var k := smoothstep(float(w[0]) - 0.12, float(w[0]) + 0.05, rt) * (1.0 - smoothstep(float(w[1]) - 0.05, float(w[1]) + 0.12, rt))
		r = lerpf(r, float(w[2]), k)
	var f: Dictionary = s.get("freeze", {})
	if not f.is_empty() and rt >= float(f.at) and rt < float(f.at) + float(f["for"]):
		r = 0.0
	return r


## Who is in the picture. "grid": everybody on his own slot, with the changes given.
func _present(s: Dictionary) -> Dictionary:
	if not s.has("grid"):
		return s.get("cars", {})
	var out := {}
	for key: String in cars:
		var slot := _slot(key)
		out[key] = {"s": slot[0], "lat": slot[1]}
	for key: String in s.grid:
		if out.has(key):
			out[key].merge(s.grid[key], true)
	return out


## [s, lateral] where the race puts this car: the player on his slot, the others on the rest in order.
func _slot(key: String) -> Array:
	if key == "you":
		return track.grid_slots[track.player_slot]
	var want := 0 if key == "king" else int(key.substr(1)) - 1
	for i in track.grid_slots.size():
		if i == track.player_slot:
			continue
		if want == 0:
			return track.grid_slots[i]
		want -= 1
	return track.grid_slots[0]


## A shot marked "auto" was not made for this route: if a building or a hill hides the car, it is filmed from the other side.
func _pick_side(s: Dictionary) -> void:
	if not bool(s.get("cam", {}).get("auto", false)) or track.terrain == null:
		return
	var best := 1.0
	var least := 99
	for side: float in [1.0, -1.0]:
		_side = side
		var hidden := 0
		for k in 5:
			_pose_camera(s, float(s.d) * k / 4.0)
			var at := _look
			for i in range(1, 17):
				var q := at.lerp(cam.position, i / 16.0)
				if track.solid_top(Vector2(q.x, q.z)) > q.y:
					hidden += 1
					break
		if hidden < least:
			least = hidden
			best = side
	_side = best


var _look := Vector3.ZERO      # where the camera looks


# --- places on the road ----------------------------------------------------------------------------------------------

## The sharpest corners of the route in driving order.
func _find_corners() -> void:
	var p := track.main
	var found: Array = []
	var order := range(p.count)
	order.sort_custom(func(a: int, b: int) -> bool: return absf(p.kappas[a]) > absf(p.kappas[b]))
	for i: int in order:
		var s := i * p.ds
		if not p.closed and (s < 60.0 or s > p.length - 60.0):
			continue
		if found.all(func(o: float) -> bool: return minf(absf(o - s), p.length - absf(o - s) if p.closed else INF) > 90.0):
			found.append(s)
		if found.size() >= 6:
			break
	found.sort()
	_corners.assign(found)


## "start-12", "corner2+10", "frac0.4", "end-30" or a number, in metres along the route.
func s_at(v: Variant) -> float:
	if v is float or v is int:
		return float(v)
	var text := str(v)
	var cut := maxi(text.rfind("+"), text.rfind("-"))
	var off := float(text.substr(cut)) if cut > 0 else 0.0
	var key := text.substr(0, cut) if cut > 0 else text
	if key.begins_with("corner"):
		return _corners[int(key.substr(6)) % _corners.size()] + off
	if key.begins_with("frac"):
		return float(key.substr(4)) * track.main.length + off
	if key == "end":
		return track.main.length + off
	return off


func road(s: float, lat: float) -> Vector2:
	var p := track.main
	if not p.closed and (s < 0.0 or s > p.length):   # the run-up before an open route is straight
		var e := clampf(s, 0.0, p.length)
		var h := p.heading_at_s(e)
		return p.pos_at_s(e) + Vector2(sin(h), -cos(h)) * (s - e) + Vector2(cos(h), sin(h)) * lat
	var hd := _heading(s)
	return p.pos_at_s(fposmod(s, p.length) if p.closed else s) + Vector2(cos(hd), sin(hd)) * lat


func _heading(s: float) -> float:
	var p := track.main
	var a := s - 2.5
	var b := s + 2.5
	if not p.closed:
		return p.heading_at_s(clampf(s, 0.0, p.length))
	return lerp_angle(p.heading_at_s(fposmod(a, p.length)), p.heading_at_s(fposmod(b, p.length)), 0.5)


func _bend(s: float) -> float:
	var p := track.main
	var k := 0.0
	for o in range(-6, 19, 4):
		k += p.kappas[p.index_at_s(fposmod(s + o, p.length) if p.closed else clampf(s + o, 0.0, p.length))]
	return k / 7.0


func ground(p: Vector2) -> float:
	return track.height_at(p)


# --- cars ------------------------------------------------------------------------------------------------------------

func _pose_cars(s: Dictionary, rate: float, cut: bool, dt: float) -> void:
	var list := _present(s)
	for key: String in list:
		if not cars.has(key):
			continue
		var c: CarController = cars[key]
		var d: Dictionary = list[key]
		var t := maxf(_st - float(d.get("wait", 0.0)), 0.0)
		var v0 := float(d.get("v", 0.0))
		var acc := float(d.get("a", 0.0))
		if acc < 0.0 and v0 > 0.0:
			t = minf(t, -v0 / acc)
		var spd := maxf(v0 + acc * t, 0.0)
		var run := v0 * t + 0.5 * acc * t * t
		var at := s_at(d.s) + run
		var u := smoothstep(0.0, 1.0, _st / float(d.get("over", s.d)))
		var lat := lerpf(float(d.get("lat", 0.0)), float(d.get("lat2", d.get("lat", 0.0))), u)
		var p := road(at, lat)
		var head := _heading(at)
		var bend := _bend(at)
		var dir := Vector2(sin(head), -cos(head))
		var drift := 0.0
		if d.has("drift"):
			var way := float(d.get("way", signf(bend)))
			drift = lerpf(float(d.drift[0]), float(d.drift[1]), smoothstep(0.0, 1.0, _st / float(s.d))) * way
		var flags := 0
		if absf(drift) > 6.0:
			flags |= RaceRecording.DRIFT
		if _on(d.get("brake", null), _st) or (spd < 0.05 and bool(d.get("hold", true)) and not d.has("wait")):
			flags |= RaceRecording.BRAKE
		if _on(d.get("boost", null), _st):
			flags |= RaceRecording.BOOST
		var steer := clampf((bend * 9.0 if spd > 0.5 else 0.0) - signf(drift) * minf(absf(drift) / 26.0, 1.0), -1.0, 1.0) + float(d.get("steer", 0.0))
		c.show_pose(p, head + deg_to_rad(drift + float(d.get("yaw", 0.0))), dir * spd, steer, flags, rate, cut)
		if _on(d.get("burnout", null), _st) and c._smoke != null:   # wheelspin on the line
			c._smoke.emitting = true
			c._smoke.scale_amount_min = 0.5
			c._smoke.scale_amount_max = 1.0
			c.motion.spin += 0.45 * rate
		for e: CPUParticles3D in _emitters(c):
			if cut:
				e.visible = false     # restart() leaves a few puffs of the shot before
			elif e.emitting:
				e.visible = true
		if not cut and rate > 0.05:
			_skid.update(c, dt * rate)
		_apply_lights(c, d, key)


## true, or [from, to] in seconds.
func _on(v: Variant, t: float) -> bool:
	if v is Array:
		return t >= float(v[0]) and t < float(v[1])
	return v is bool and v


func _apply_lights(c: CarController, d: Dictionary, key: String) -> void:
	var lit := bool(shot().get("lights", film.get("lights", WorldClock.lamps_lit(_time_cfg, _blend))))
	var level := 1.0 if lit else 0.0
	var v: Variant = d.get("lights", null)
	if v is bool:
		level = 1.0 if v else 0.0
	elif v is Array:       # [on at] with a short flicker, or [on, off]
		var t := shot_time() - float(v[0])
		level = 0.0 if t < 0.0 else (1.0 if t > 0.16 or fmod(t, 0.08) < 0.04 else 0.15)
		if v.size() > 1 and shot_time() > float(v[1]):
			level = 0.0
	var L: Dictionary = _lights[c]
	var on := level > 0.0
	var night := _dark()
	var s := shot()
	c.set_road_light(night > 0.05 and (key == "you" or key == str(s.get("focus", s.get("cam", {}).get("of", "")))))
	c._lit = lit
	c._night = night
	c.light_amount = level
	c._show_lights()
	c.light_nodes[0].visible = L.head == null and on
	c.light_nodes[1].visible = false     # the painted beam washes out a close-up; the light on the road does the work
	for l in c._spots:
		l.light_energy *= 0.3 * night
	if L.head != null:
		L.head.visible = on
	var fwd := -c.global_basis.z
	for f: MeshInstance3D in L.flares:
		var to := cam.global_position - f.global_position
		var facing := clampf(fwd.dot(to.normalized()), 0.0, 1.0)
		f.visible = on and facing > 0.05
		f.scale = Vector3.ONE * maxf(0.05, level * pow(facing, 1.6) * clampf(to.length() / 7.0, 0.5, 2.6))


## 0 by day .. 1 at night.
func _dark() -> float:
	var w: Vector3 = _blend.get("w", Vector3.ZERO)
	return clampf(w.z + 0.35 * w.y, 0.0, 1.0)


# --- light -------------------------------------------------------------------------------------------------------------

## A film with an hour of its own sets the sky; without one the race's light stays.
func _apply_hour(s: Dictionary, rt: float) -> void:
	if s.has("garage"):
		return
	if not film.has("hour") and not s.has("hour") and _ctx.has("env"):
		_blend = _ctx.get("look", _blend)
		return
	var h := float(s.get("hour", film.get("hour", film.get("alone_hour", 13.0))))
	if s.has("hour2"):
		h = lerpf(h, float(s.hour2), rt / float(s.d))
	if absf(h - _hour) < 0.004:
		return
	_hour = h
	_blend = EnvPreset.blend(_day, _time_cfg, h)
	var p := EnvPreset.for_quality(_blend, Config.physics.get("perf", {}))
	if _env.sky == null:
		WorldEnv.apply(p, _env, _sun)
	else:
		WorldEnv.update(p, _env, _sun)
		_sun.rotation_degrees = Vector3(p.sun.pitch, p.sun.yaw, 0.0)
	track.apply_time(_blend)


## A back light in the scene's accent and a soft front light travel with the car in the picture: night cars stay readable.
func _pose_rig(s: Dictionary) -> void:
	var of := str(s.get("focus", s.get("cam", {}).get("of", "")))
	var r: Dictionary = s.get("rig", film.get("rig", {}))
	var on := _dark() > 0.5 and cars.has(of) and not r.is_empty() and not s.has("garage")
	for o in _rig:
		o.visible = on
	if not on:
		return
	var c: CarController = cars[of]
	var side := -1.0 if c.to_local(cam.global_position).x > 0.0 else 1.0
	_rig[0].position = c.position + c.basis * Vector3(2.6 * side, 2.7, 2.2)
	_rig[0].light_color = Color.html(str(r.get("rim", "#55C8F0")))
	_rig[0].light_energy = float(r.get("rim_e", 5.0))
	_rig[1].position = c.position + c.basis * Vector3(-3.4 * side, 2.4, -4.2)
	_rig[1].light_color = Color.html(str(r.get("key", "#FFE2C0")))
	_rig[1].light_energy = float(r.get("key_e", 2.2))


# --- camera --------------------------------------------------------------------------------------------------------------

static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## Position between two values of a camera key ("eye" and "eye2"), eased.
func _mix(c: Dictionary, key: String, fallback: Variant, u: float) -> Variant:
	var a: Variant = c.get(key, fallback)
	var b: Variant = c.get(key + "2", a)
	if a is Array:
		return _v3(a).lerp(_v3(b), u)
	return lerpf(float(a), float(b), u)


func _pose_camera(s: Dictionary, rt: float) -> void:
	var c: Dictionary = s.get("cam", {})
	if s.has("garage"):
		var ug := _ease(str(c.get("ease", "inout")), clampf(rt / float(s.d), 0.0, 1.0))
		_aim(garage.to_global(_mix(c, "eye", [0, 1, -5], ug)), garage.to_global(_mix(c, "look", [0, 0.6, 0], ug)), wide_fov(float(_mix(c, "fov", 45.0, ug))), float(c.get("roll", 0.0)))
		return
	var u := _ease(str(c.get("ease", "inout")), clampf(rt / float(c.get("over", s.d)), 0.0, 1.0))
	var fov := float(_mix(c, "fov", 45.0, u))
	var roll := float(_mix(c, "roll", 0.0, u))
	var eye := Vector3.ZERO
	var look := Vector3.ZERO
	var car: CarController = cars.get(str(c.get("of", "")), null)
	var race_end := 0.0   # a "chase" shot hands over to the race camera, so its own narrowing fades out
	match str(c.get("t", "car")):
		"car":      # right, up, forward of the car, level with the road
			var fr := _frame(car, c)
			eye = fr * _flip(_mix(c, "eye", [2, 1, 5], u))
			look = fr * _flip(_mix(c, "look", [0, 0.7, 0], u))
		"orbit":    # angle 0 looks at the nose, 90 at the right side
			var fr := _frame(car, c)
			var a := deg_to_rad(float(_mix(c, "a", 30.0, u)))
			var r := float(_mix(c, "r", 6.0, u))
			eye = fr * Vector3(sin(a) * r, float(_mix(c, "h", 1.4, u)), -cos(a) * r)
			look = fr * _flip(_mix(c, "look", [0, 0.7, 0], u))
		"road":     # stands beside the road
			var es := lerpf(s_at(c.s), s_at(c.get("s2", c.s)), u)
			var e2 := road(es, float(_mix(c, "lat", 8.0, u)))
			eye = Vector3(e2.x, maxf(ground(e2), ground(road(es, 0.0))) + float(_mix(c, "h", 1.5, u)), e2.y)
			if car != null:
				look = car.position + Vector3.UP * float(_mix(c, "look_h", 0.7, u))
			else:
				var ls := lerpf(s_at(c.look_s), s_at(c.get("look_s2", c.look_s)), u)
				var l2 := road(ls, float(_mix(c, "look_lat", 0.0, u)))
				look = Vector3(l2.x, ground(l2) + float(_mix(c, "look_h", 1.0, u)), l2.y)
		"map":      # circles a landmark or a spot on the route, compass angle (from the road's direction for a spot on the route)
			var m := _spot(str(c.at))
			var a := deg_to_rad(float(_mix(c, "a", 0.0, u)))
			if not str(c.at).begins_with("landmark:"):
				a += _heading(s_at(c.at))      # 0 looks back at cars that drive towards the camera
			var r := float(_mix(c, "r", 80.0, u))
			look = m + Vector3.UP * float(_mix(c, "look_h", 5.0, u))
			eye = m + Vector3(sin(a) * r, float(_mix(c, "h", 40.0, u)), -cos(a) * r)
		"chase":    # ends exactly on the race camera, so the countdown can take over without a cut
			var fr := _frame(car, c)
			var cfg: Dictionary = Config.physics.camera
			var fin := CameraRig.pose(car.position, car.model.heading, 0.0, 0.0, cfg)
			var flat := Vector2(fin[0].x - car.position.x, fin[0].z - car.position.z).length()
			var a := deg_to_rad(lerpf(float(c.get("a", 40.0)), 180.0 * signf(float(c.get("a", 40.0))), u))
			var r := lerpf(float(c.get("r", 6.0)), flat, u)
			eye = fr * Vector3(sin(a) * r * (1.0 - 0.4 * sin(PI * u)), lerpf(float(c.get("h", 1.2)), fin[0].y - car.position.y, u), -cos(a) * r)
			look = (fr * _flip(_v3(c.get("look", [0, 0.7, 0])))).lerp(fin[1], u)
			fov = lerpf(float(c.get("fov", 45.0)), float(cfg.fov), u)
			race_end = u
	if _side < 0.0 and car != null:
		var fr := _frame(car, c)
		eye = fr * ((fr.affine_inverse() * eye) * Vector3(-1, 1, 1))
		look = fr * ((fr.affine_inverse() * look) * Vector3(-1, 1, 1))
	eye.y = maxf(eye.y, ground(Vector2(eye.x, eye.z)) + float(c.get("clear", 0.35)))
	var sh := 0.0 if UiTheme.reduced_motion else float(c.get("shake", 0.0))
	if sh > 0.0:
		eye += Vector3(sin(time * 13.1) + sin(time * 31.7) * 0.6, cos(time * 17.3) + sin(time * 41.0) * 0.6, sin(time * 11.7)) * sh * 0.5
	_aim(eye, look, lerpf(wide_fov(fov), fov, race_end), roll)


## The films' fields of view were drawn for a tall screen; on a wide one they are narrowed by landscape_zoom
## (data/cutscenes.json) so the subject stays as large.
static func wide_fov(fov: float) -> float:
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(fov) * 0.5) * float(Cutscenes.config().get("landscape_zoom", 1.0))))


## A frame on the road under the car, or on the car itself with "lock": true (the camera then swings with a drift).
func _frame(car: CarController, c: Dictionary) -> Transform3D:
	var h := car.model.heading
	if not bool(c.get("lock", false)) and car.model.speed() > 0.5:
		h = atan2(car.model.vel.x, -car.model.vel.y)
	return Transform3D(Basis(Vector3.UP, -h), car.position)


static func _flip(v: Vector3) -> Vector3:
	return Vector3(v.x, v.y, -v.z)   # forward is -Z


func _aim(eye: Vector3, look: Vector3, fov: float, roll: float) -> void:
	cam.position = eye
	_look = look
	if eye.distance_squared_to(look) > 0.0001:
		cam.look_at(look, Vector3.UP)
	cam.rotate_object_local(Vector3(0, 0, 1), deg_to_rad(roll))
	cam.fov = fov


## "start", any s_at() text, or "landmark:<name>" of the map.
func _spot(at: String) -> Vector3:
	var p := Vector2.ZERO
	if at.begins_with("landmark:"):
		var node := track.world_root.find_child("Landmark_" + at.substr(9).to_lower().replace(" ", "_"), true, false) as MeshInstance3D
		if node != null:
			var box := node.global_transform * node.get_aabb()
			return Vector3(box.get_center().x, box.position.y, box.get_center().z)
		for l: Dictionary in track.map_def.landmarks:
			if str(l.name).to_lower() == at.substr(9):
				p = Vector2(l.px[0], l.px[1]) * MapPack.mpp(track.map_def)
	else:
		p = road(s_at(at), 0.0)
	return Vector3(p.x, ground(p), p.y)


static func _ease(kind: String, u: float) -> float:
	match kind:
		"lin": return u
		"out": return 1.0 - pow(1.0 - u, 3.0)
		"in": return u * u * u
	return u * u * (3.0 - 2.0 * u)


# --- freeze frame: the background goes flat, the car stays in full colour, the name slams in behind it ---------------------

func _update_freeze(s: Dictionary, rt: float) -> void:
	var f: Dictionary = s.get("freeze", {})
	var on := not f.is_empty() and rt >= float(f.at) and rt < float(f.at) + float(f["for"])
	if on and _freeze.is_empty():
		var c: CarController = cars[str(f.of)]
		for n in c.find_children("*", "MeshInstance3D", true, false):
			var hidden: bool = n == c.light_nodes[1] or n is BlobShadow
			(n as VisualInstance3D).layers = 1 if hidden else 1 | (1 << (HERO_LAYER - 1))
		_cut_vp.size = get_viewport().size
		_cut_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_cut_rect.visible = true
	elif not on and not _freeze.is_empty():
		for n in cars[str(_freeze.of)].find_children("*", "MeshInstance3D", true, false):
			(n as VisualInstance3D).layers = 1
		_cut_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_cut_rect.visible = false
	_freeze = {}
	if on:
		_freeze = f.duplicate()
		_freeze["t"] = rt - float(f.at)
		_cut_cam.global_transform = cam.global_transform
		_cut_cam.fov = cam.fov
		_cut_cam.near = cam.near


func _update_post(s: Dictionary, rt: float) -> void:
	var duo := 0.0
	if not _freeze.is_empty():
		duo = 1.0
		var col := Color.html(str(Story.speaker(str(_freeze.who)).color))
		_post.set_shader_parameter("duo_hi", col)
		_post.set_shader_parameter("duo_lo", col.darkened(0.78))
	_post.set_shader_parameter("duo", duo)
	# transition into this shot
	var flash := 0.0
	var blur := 0.0
	var black := 0.0
	var tr := str(s.get("in", "cut"))
	if tr == "flash":
		flash = 1.0 - smoothstep(0.0, 0.28, rt)
	elif tr == "whip":
		blur = 1.0 - smoothstep(0.0, 0.22, rt)
	elif tr == "fade":
		black = 1.0 - smoothstep(0.0, float(s.get("in_s", 0.6)), rt)
	if _i + 1 < _shots.size() and str(_shots[_i + 1].get("in", "cut")) == "whip":
		blur = maxf(blur, smoothstep(float(s.d) - 0.14, float(s.d), rt))
	if s.has("out"):
		black = maxf(black, smoothstep(float(s.d) - float(s.out), float(s.d) - 0.03, rt))
	var f: Dictionary = s.get("freeze", {})
	if not f.is_empty() and not UiTheme.reduced_motion:
		flash = maxf(flash, (1.0 - smoothstep(0.0, 0.16, rt - float(f.at))) * float(rt >= float(f.at)))
		flash = maxf(flash, 0.5 * (1.0 - smoothstep(0.0, 0.2, rt - float(f.at) - float(f["for"]))) * float(rt >= float(f.at) + float(f["for"])))
	if UiTheme.reduced_motion:
		flash = 0.0
		blur = 0.0
	_post.set_shader_parameter("flash", flash)
	_post.set_shader_parameter("blur", blur)
	_post.set_shader_parameter("black", maxf(black, fade()))
	_post.set_shader_parameter("sat", float(s.get("sat", film.get("sat", 1.08))))


# --- sound -----------------------------------------------------------------------------------------------------------------

## The file of a film sound: the film's own first, then the game's, in whatever format it has.
static func sfx_path(sound: String) -> String:
	for stem: String in ["res://assets/audio/cutscene/%s" % sound, "res://assets/audio/%s" % sound]:
		for ext: String in [".ogg", ".wav"]:
			if ResourceLoader.exists(stem + ext):
				return stem + ext
	return ""


func sfx(sound: String, db: float = 0.0, pitch: float = 1.0) -> void:
	var path := sfx_path(sound)
	if path == "":
		return
	var p := _sfx[_sfx_i]
	_sfx_i = (_sfx_i + 1) % _sfx.size()
	p.stream = load(path)
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


func _cue(key: String, at: float, rt: float, sound: String, db: float = 0.0, pitch: float = 1.0) -> void:
	if rt >= at and not _fired.has(key):
		_fired[key] = true
		sfx(sound, db, pitch)


func _play_sounds(s: Dictionary, rt: float, dt: float) -> void:
	var k := 0
	for e: Array in s.get("sfx", []):
		k += 1
		_cue("s%d" % k, float(e[0]), rt, str(e[1]), float(e[2]) if e.size() > 2 else 0.0, float(e[3]) if e.size() > 3 else 1.0)
	if str(s.get("in", "")) == "whip":
		_cue("whip", 0.0, rt, "whoosh", -6.0, 1.1)
	var f: Dictionary = s.get("freeze", {})
	if not f.is_empty():
		_cue("fz", float(f.at), rt, "shutter", 0.0)
		_cue("fz2", float(f.at) + 0.05, rt, "impact", -2.0)
		_cue("fz3", float(f.at) + float(f["for"]) - 0.12, rt, "whoosh", -6.0, 1.3)
	if s.has("card"):
		_cue("card", float(s.card.get("at", 0.0)), rt, "impact", -3.0)
	for l: Dictionary in s.get("say", []):
		k += 1
		_cue("r%d" % k, float(l.at), rt, "radio", -14.0)
	if not cars.has(_ear):
		return
	var car: CarController = cars[_ear]
	var eng: EngineAudio = AudioManager._engine
	eng.base_volume_db = float(s.get("ear_db", -7.0))
	if car.model.speed() > 1.0 and not s.has("rev"):
		AudioManager.drive_update(car)
	else:           # standing: idle, with blips at the given seconds
		var lr: Array = EngineAudio.LAYER_RPM[eng.category]
		var push := 0.0
		for at: Variant in s.get("rev", []):
			var t := rt - float(at)
			if t > 0.0:
				push = maxf(push, minf(t / 0.12, 1.0) * exp(-maxf(t - 0.22, 0.0) * 4.5))
		eng.rpm = lerpf(float(lr[0]), float(lr[3]) * 0.92, push)
		eng.throttle = 0.35 + push
		AudioManager._skid.volume_db = -80.0
	if s.has("garage") and not s.has("rev") or bool(s.get("mute_engine", false)):
		eng.base_volume_db = -80.0
		AudioManager._skid.volume_db = -80.0


## Fills {king.car}, {route} ... in. A chip whose words are empty is left out.
func txt(raw: String) -> String:
	return raw.format(words)
