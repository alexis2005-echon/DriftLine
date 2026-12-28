extends Node3D
## Dev tool: fly around any map, built by the real Track / MapBuilder. No cars, no HUD, no fog.
## Open tools/map_viewer.tscn in the editor and press F6 (Run Current Scene).
##   1-9 map | R roads: all routes together, then each route as raced | N day / dusk / night
##   Tab bird's-eye or fly | right mouse + move = look, WASD = move, Q / E = down / up, Shift = faster
##   wheel = fly speed (zoom in bird's-eye) | Esc = quit
## Never writes the save file. Optional args after --: map=<id>

const HOURS := [12.0, 18.0, 22.0]
const HOUR_NAMES := ["Day", "Dusk", "Night"]
const FAR := 20000.0   # draw the whole map instead of the in-game draw distance

var _map := 0
var _route := 0          # 0 = all roads, 1.. = one route as raced
var _hour := 0
var _top := true
var _speed := 80.0
var _yaw := 0.0
var _pitch := -0.6
var _busy := false
var _track: Track
var _cam := Camera3D.new()
var _env := WorldEnvironment.new()
var _sun := DirectionalLight3D.new()
var _label := Label.new()


func _ready() -> void:
	Prefs._measuring = false   # the first-run speed test would save a quality setting
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().size = Vector2i(1280, 720)
	get_window().move_to_center()
	_env.environment = Environment.new()
	add_child(_env)
	add_child(_sun)
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam.near = 0.5
	_cam.far = FAR
	add_child(_cam)
	_cam.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(_label)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("map="):
			_map = maxi(MapPack.MAP_IDS.find(a.substr(4)), 0)
	await _load_map()


## Track data of the current choice. All roads = the map's road network where it has one, else every route merged.
func _data() -> Dictionary:
	var id: String = MapPack.MAP_IDS[_map]
	var def := MapPack.definition(id)
	if _route > 0:
		return TrackGen.track_data("%s:%s" % [id, def.routes[_route - 1].id])
	if def.has("network"):
		return TrackGen.track_data(id + ":pursuit")
	var data := TrackGen.track_data("%s:%s" % [id, def.routes[0].id])
	data["closed"] = bool(def.routes[0].closed)
	var others: Array = []
	for i in range(1, def.routes.size()):
		var pts: Array = TrackGen.track_data("%s:%s" % [id, def.routes[i].id]).control_points
		if bool(def.routes[i].closed):
			pts.append(pts[0])
		others.append({"control_points": pts})
	data["branches"] = others
	return data


func _load_map() -> void:
	_busy = true
	_label.text = "Building %s ..." % MapPack.MAP_IDS[_map]
	if _track != null:
		_track.queue_free()
		_track = null
	await get_tree().process_frame
	await get_tree().process_frame
	# high quality and unlimited draw distance, in memory only
	var s := GameState.profile.settings
	var user_quality: Variant = s.quality
	s["quality"] = "high"
	Prefs.apply_config()
	s["quality"] = user_quality
	Config.physics.camera["far"] = FAR
	EnvMaterials.force = 1
	_track = Track.new()
	add_child(_track)
	_track.load_from(_data())
	_apply_hour(true)
	_home()
	_busy = false
	_refresh_label()


func _apply_hour(rebuild: bool = false) -> void:
	var id: String = MapPack.MAP_IDS[_map]
	var sample := EnvPreset.sample(EnvPreset.load_config(), id, HOURS[_hour])
	var p := EnvPreset.for_quality(sample, Config.physics.perf)
	if rebuild:
		WorldEnv.apply(p, _env.environment, _sun)
	WorldEnv.update(p, _env.environment, _sun)
	_sun.rotation_degrees = Vector3(p.sun.pitch, p.sun.yaw, 0.0)
	_env.environment.fog_enabled = false
	_track.apply_time(sample)


## Bird's-eye: the whole map in view, long side across the window. Fly: above the start line, looking along the road.
func _home() -> void:
	var size := _track.terrain.size_m
	if _top:
		var win := get_viewport().get_visible_rect().size
		var turned := (size.y > size.x) == (win.x > win.y)
		var w := size.y if turned else size.x
		var h := size.x if turned else size.y
		_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		_cam.size = maxf(h, w * win.y / win.x) * 1.05
		_cam.position = Vector3(size.x * 0.5, 2000.0, size.y * 0.5)
		_cam.rotation = Vector3(-PI * 0.5, PI * 0.5 if turned else 0.0, 0.0)
	else:
		_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		_cam.fov = 60.0
		var p := _track.main.pos_at_s(0.0)
		var t := _track.main.tangents[0]
		_yaw = atan2(-t.x, -t.y)
		_pitch = -0.35
		_cam.position = Vector3(p.x - t.x * 40.0, _track.height_at(p) + 25.0, p.y - t.y * 40.0)
		_cam.rotation = Vector3(_pitch, _yaw, 0.0)


func _refresh_label() -> void:
	var def := MapPack.definition(MapPack.MAP_IDS[_map])
	var road := "all roads" if _route == 0 else str(def.routes[_route - 1].name)
	_label.text = "%d  %s  |  %s  |  %s\n1-9 map   R roads   N time   Tab %s   Esc quit\n%s" % [
		_map + 1, def.name, road, HOUR_NAMES[_hour], "fly" if _top else "bird's-eye",
		"WASD pan   wheel zoom" if _top else "Right mouse look   WASD move   Q/E down/up   Shift faster   wheel speed (%d m/s)" % int(_speed)]


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			get_tree().quit()
		if _busy:
			return
		if e.keycode >= KEY_1 and e.keycode < KEY_1 + MapPack.MAP_IDS.size():
			_map = e.keycode - KEY_1
			_route = 0
			_load_map()
		elif e.keycode == KEY_R:
			_route = (_route + 1) % (MapPack.definition(MapPack.MAP_IDS[_map]).routes.size() + 1)
			_load_map()
		elif e.keycode == KEY_N:
			_hour = (_hour + 1) % HOURS.size()
			_apply_hour()
			_refresh_label()
		elif e.keycode == KEY_TAB:
			_top = not _top
			_home()
			_refresh_label()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and not _busy:
		var up: bool = e.button_index == MOUSE_BUTTON_WHEEL_UP
		if _top:
			_cam.size = clampf(_cam.size * (0.88 if up else 1.14), 40.0, 6000.0)
		else:
			_speed = clampf(_speed * (1.25 if up else 0.8), 5.0, 600.0)
			_refresh_label()
	elif e is InputEventMouseMotion and not _top and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_yaw -= e.relative.x * 0.004
		_pitch = clampf(_pitch - e.relative.y * 0.004, -1.55, 1.55)
		_cam.rotation = Vector3(_pitch, _yaw, 0.0)


func _process(dt: float) -> void:
	if _busy:
		return
	var x := float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	var z := float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	var y := float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	var fast := 4.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0
	if _top:
		_cam.position += (_cam.basis.x * x - _cam.basis.y * z) * _cam.size * 0.6 * fast * dt
	else:
		_cam.position += (_cam.basis.x * x + _cam.basis.z * z + Vector3.UP * y) * _speed * fast * dt
