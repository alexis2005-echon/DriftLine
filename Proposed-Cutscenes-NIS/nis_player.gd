extends Node3D
## Plays one cutscene (NIS) described in cutscenes.json, with the game's own Track, cars, sky, engine sounds and fonts.
## Nothing is simulated or saved: every car pose is a function of time, so a scene looks the same on every run.
##
##   var nis := preload("res://Proposed-Cutscenes-NIS/nis_player.gd").new()
##   add_child(nis)
##   nis.play("king_dex")                    # builds its own track, cars and sky
##   nis.play("race_circuit", {"track": track, "env": world_environment, "sun": sun})   # films a track that is already built
##   nis.finished.connect(...)               # also emitted when the player taps SKIP

signal finished

const DIR := "res://Proposed-Cutscenes-NIS/"
const Garage := preload("nis_garage.gd")
const Overlay := preload("nis_overlay.gd")
const HERO_LAYER := 2          # visual layer of the car cut out of the background on a name card
const SKIP_FADE := 0.25

var scene: Dictionary = {}
var names: Dictionary = {}     # speakers
var track: Track
var cars := {}                 # cast name -> CarController
var garage: Node3D
var cam: Camera3D
var time := 0.0                # seconds since the scene started
var length := 0.0

var _shots: Array = []
var _starts := PackedFloat32Array()
var _i := -1
var _st := 0.0                 # scene time inside the shot (slow motion and freezes stretch it)
var _playing := false
var _skip := -1.0
var _own_world := true
var _we: WorldEnvironment
var _sun: DirectionalLight3D
var _env: Environment
var _day := {}
var _time_cfg := {}
var _hour := -1.0
var _corners: Array[float] = []
var _skid: SkidMarks
var _rig: Array[OmniLight3D] = []
var _lights := {}              # car -> {spot, head, flares}
var _post: ShaderMaterial
var _back: Control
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


static func load_all() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DIR + "cutscenes.json"))


# --- setup ---------------------------------------------------------------------------------------------------------

func play(id: String, ctx: Dictionary = {}) -> void:
	var all := load_all()
	names = all.speakers
	for s: Dictionary in all.scenes:
		if s.id == id:
			scene = s
	if scene.is_empty():
		push_error("NIS: no scene " + id)
		finished.emit()
		return
	_shots = scene.shots
	for s: Dictionary in _shots:
		_starts.append(length)
		length += float(s.d)
	_build_overlay()
	if ctx.has("track"):
		track = ctx.track
		_we = ctx.env
		_sun = ctx.sun
		_own_world = false
	else:
		_we = WorldEnvironment.new()
		add_child(_we)
		_sun = DirectionalLight3D.new()
		add_child(_sun)
		track = Track.new()
		add_child(track)
		_env = Environment.new()
		_we.environment = _env
		await track.load_from(Config.track_data(str(scene.track)))
		_day = EnvPreset.day_frames(EnvPreset.load_config(), EnvPreset.map_of_track(str(scene.track)))
	_env = _we.environment
	_time_cfg = WorldClock.load_config()
	_find_corners()
	_build_cars()
	for s: Dictionary in _shots:
		if s.has("garage") and garage == null:
			garage = Garage.new()
			add_child(garage)
			garage.build(cars)
	_skid = SkidMarks.new()
	add_child(_skid)
	_skid.set_cap(1500)
	for k in 2:
		var o := OmniLight3D.new()
		o.omni_range = 9.0
		o.omni_attenuation = 0.8
		add_child(o)
		_rig.append(o)
	cam = Camera3D.new()
	cam.far = 1500.0
	cam.near = 0.08
	add_child(cam)
	cam.make_current()
	CarController.set_beam_fade(false)
	_set_hour(float(scene.get("hour", 12.0)))
	# the first frames compile shaders and upload meshes: show every car once behind the black screen
	for c: CarController in cars.values():
		c.visible = true
	for k in 3:
		await get_tree().process_frame
	_start_music()
	_playing = true
	_enter(0)


func _build_cars() -> void:
	for key: String in scene.cast:
		var d: Dictionary = scene.cast[key]
		var c := CarController.new()
		var id := int(d.car)
		if d.has("color"):
			c.body_color = Color.html(str(d.color))
		c.police = bool(d.get("police", false))
		if d.has("kit"):
			c.kit = Config.kits_by_id.get("%d_%s" % [id, d.kit], {})
		if d.has("stripe"):
			c.stripe_color = Color.html(str(d.stripe))
		c.badge_text = " "      # no name written on the boot in a close-up
		add_child(c)
		c.setup(track, id, true)   # true: the player's build has the smoke and flame emitters
		c.visible = false
		c._sparks.visible = false   # restart() on a cut would throw a burst
		cars[key] = c
		_lights[c] = _dress_lights(c, id)


## The real lamp shapes of the model glow (the race draws two plain boxes, which show in a close-up), plus a flare each and
## one spot light that reaches the road.
func _dress_lights(c: CarController, id: int) -> Dictionary:
	var out := {"spot": null, "head": null, "flares": [], "on": false, "level": 0.0}
	var node := c.get_child(0) as Node3D
	var body := node.get_child(0) as Node3D
	var made := head_mesh(id)
	if made.mesh != null:
		var mi := MeshInstance3D.new()
		mi.mesh = made.mesh
		mi.material_override = glow_mat(Color(1.0, 0.95, 0.82), 5.0)
		body.add_child(mi)
		out.head = mi
	for p: Vector3 in made.at:
		var f := flare(Color(1.0, 0.93, 0.78), 1.5)
		f.position = p + Vector3(0, 0, -0.06)
		body.add_child(f)
		out.flares.append(f)
	var sp := SpotLight3D.new()
	sp.light_color = Color(1.0, 0.93, 0.78)
	sp.spot_range = 42.0
	sp.spot_angle = 34.0
	sp.spot_attenuation = 0.9
	sp.position = Vector3(0, 0.75, -c._length * 0.5 - 0.1)
	sp.rotation_degrees.x = -5.0
	c.add_child(sp)
	out.spot = sp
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
	_post.shader = load(DIR + "nis_post.gdshader")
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
		var o: Control = Overlay.new()
		o.nis = self
		o.behind = k == 0
		o.set_anchors_preset(Control.PRESET_FULL_RECT)
		o.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_child(o)
		if k == 0:
			_back = o
		else:
			_front = o
	_cut_vp = SubViewport.new()
	_cut_vp.transparent_bg = true
	_cut_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_cut_vp.msaa_3d = Viewport.MSAA_4X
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


func _start_music() -> void:
	for k in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	var m: Dictionary = scene.get("music", {})
	if m.is_empty():
		return
	_music.stream = load("res://assets/audio/music/%s.ogg" % m.file)
	_music.volume_db = float(m.get("db", -9.0))


# --- playing -------------------------------------------------------------------------------------------------------

func skip() -> void:
	if _playing and _skip < 0.0:
		_skip = 0.0


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch and e.pressed or e.is_action_pressed("ui_cancel") or e.is_action_pressed("ui_accept"):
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
	var m: Dictionary = scene.get("music", {})
	if not m.is_empty() and not _music.playing and time >= float(m.get("start", 0.0)) and not _fired.has("music"):
		_fired["music"] = true
		_music.play(float(m.get("from", 0.0)))
	var out := float(m.get("fade_out", 0.0))
	if out > 0.0 and time > length - out:
		_music.volume_db = float(m.get("db", -9.0)) + 50.0 * -pow((time - length + out) / out, 2.0)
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
	AudioManager.engine_stop()
	CarController.set_beam_fade(true)
	finished.emit()


func _enter(i: int) -> void:
	_i = i
	_st = 0.0
	_fired = {"music": true} if _fired.has("music") else {}
	var s := shot()
	var inside := s.has("garage")
	if garage != null:
		garage.visible = inside
		_we.environment = garage.env if inside else _env
		_sun.visible = not inside
	track.visible = not inside
	_hour = -1.0
	_apply_hour(s, 0.0)
	if not bool(s.get("keep_marks", true)):
		_skid.clear()
	for key: String in cars:
		cars[key].visible = not inside and s.get("cars", {}).has(key)
	_pose_cars(s, 1.0, true, 0.0)
	_pose_camera(s, 0.0)
	cam.reset_physics_interpolation()
	var ear := str(s.get("ear", _ear))
	if ear != _ear:
		_ear = ear
		AudioManager.engine_stop()
		if cars.has(ear):
			AudioManager.engine_start(cars[ear].car_id)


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
	var list: Dictionary = s.get("cars", {})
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
		for e: CPUParticles3D in [c._smoke, c._dust, c._gravel, c._flame]:
			if cut:
				e.visible = false     # restart() leaves a few puffs of the shot before
			elif e.emitting:
				e.visible = true
		if not cut and rate > 0.05:
			_skid.update(c, dt * rate)
		_apply_lights(c, d)


## true, or [from, to] in seconds.
func _on(v: Variant, t: float) -> bool:
	if v is Array:
		return t >= float(v[0]) and t < float(v[1])
	return v is bool and v


func _apply_lights(c: CarController, d: Dictionary) -> void:
	var lit := bool(shot().get("lights", scene.get("lights", _hour > 17.6 or _hour < 6.4)))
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
	c.set_lights(on)
	c.light_nodes[0].visible = L.head == null and on
	c.light_nodes[1].visible = false   # the race's painted beams wash out a close-up; the spot light does the work here
	if L.head != null:
		L.head.visible = on
	var fwd := -c.global_basis.z
	for f: MeshInstance3D in L.flares:
		var to := cam.global_position - f.global_position
		var facing := clampf(fwd.dot(to.normalized()), 0.0, 1.0)
		f.visible = on and facing > 0.05
		f.scale = Vector3.ONE * maxf(0.05, level * pow(facing, 1.6) * clampf(to.length() / 7.0, 0.5, 2.6))
	var sp: SpotLight3D = L.spot
	var dark := clampf(float(_time_blend().get("w", Vector3.ZERO).z) + 0.35 * float(_time_blend().get("w", Vector3.ZERO).y), 0.0, 1.0)
	sp.visible = on and dark > 0.05
	sp.light_energy = 3.2 * level * dark


# --- light -------------------------------------------------------------------------------------------------------------

var _blend := {}

func _time_blend() -> Dictionary:
	return _blend


func _apply_hour(s: Dictionary, rt: float) -> void:
	if s.has("garage"):
		return
	var h := float(s.get("hour", scene.get("hour", 12.0)))
	if s.has("hour2"):
		h = lerpf(h, float(s.hour2), rt / float(s.d))
	_set_hour(h)


func _set_hour(h: float) -> void:
	if not _own_world or absf(h - _hour) < 0.004:
		return
	_hour = h
	_blend = EnvPreset.blend(_day, _time_cfg, h)
	var p := EnvPreset.for_quality(_blend, Config.physics.get("perf", {}))
	WorldEnv.apply(p, _env, _sun)
	track.apply_time(_blend)


## A back light in the scene's accent and a soft front light travel with the car in the picture: night cars stay readable.
func _pose_rig(s: Dictionary) -> void:
	var of := str(s.get("focus", s.get("cam", {}).get("of", "")))
	var r: Dictionary = s.get("rig", scene.get("rig", {}))
	var on := cars.has(of) and not r.is_empty() and not s.has("garage")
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
		_aim(garage.to_global(_mix(c, "eye", [0, 1, -5], ug)), garage.to_global(_mix(c, "look", [0, 0.6, 0], ug)), float(_mix(c, "fov", 45.0, ug)), float(c.get("roll", 0.0)))
		return
	var u := _ease(str(c.get("ease", "inout")), clampf(rt / float(c.get("over", s.d)), 0.0, 1.0))
	var fov := float(_mix(c, "fov", 45.0, u))
	var roll := float(_mix(c, "roll", 0.0, u))
	var eye := Vector3.ZERO
	var look := Vector3.ZERO
	var car: CarController = cars.get(str(c.get("of", "")), null)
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
	eye.y = maxf(eye.y, ground(Vector2(eye.x, eye.z)) + float(c.get("clear", 0.35)))
	var sh := float(c.get("shake", 0.0))
	if sh > 0.0:
		eye += Vector3(sin(time * 13.1) + sin(time * 31.7) * 0.6, cos(time * 17.3) + sin(time * 41.0) * 0.6, sin(time * 11.7)) * sh * 0.5
	_aim(eye, look, fov, roll)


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
			if str(l.name).to_lower() == at.substr(9).to_lower():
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
		var col := Color.html(str(_freeze.color))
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
	if not f.is_empty():
		flash = maxf(flash, (1.0 - smoothstep(0.0, 0.16, rt - float(f.at))) * float(rt >= float(f.at)))
		flash = maxf(flash, 0.5 * (1.0 - smoothstep(0.0, 0.2, rt - float(f.at) - float(f["for"]))) * float(rt >= float(f.at) + float(f["for"])))
	_post.set_shader_parameter("flash", flash)
	_post.set_shader_parameter("blur", blur)
	_post.set_shader_parameter("black", maxf(black, fade()))
	_post.set_shader_parameter("sat", float(s.get("sat", scene.get("sat", 1.08))))


# --- sound -----------------------------------------------------------------------------------------------------------------

func sfx(sound: String, db: float = 0.0, pitch: float = 1.0) -> void:
	var path := DIR + "sfx/%s.wav" % sound
	if not ResourceLoader.exists(path):
		path = "res://assets/audio/%s.wav" % sound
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
	if bool(s.get("mute_engine", false)):
		eng.base_volume_db = -80.0
		AudioManager._skid.volume_db = -80.0
