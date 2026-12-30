class_name CarViewer
extends Control
## UI-23: the 3D car view of the Garage, the car shop and the Shop: a drag turns the camera all the way round, a pinch (or
## the wheel) zooms, preset buttons glide to a view, a double tap goes back to the front, and after a while without a
## touch it turns slowly (not with Reduced motion). The car stands in a room from GarageRooms; in the player's own garage
## their driver stands beside it and never between the car and the camera.

signal placed(centre: Vector2, reach: Vector2, near: float)   # UI-26, while photo is on

const NEAR_M := 3.8
const FAR_M := 8.6
const PITCH_MIN := 2.0       # degrees
const PITCH_MAX := 64.0
const IDLE_S := 5.0
const SPIN := 0.16           # radians per second
const STILL_FRAMES := 3
const GLIDE := 7.0           # how fast the camera follows: about 0.4 s to a preset
## view: [yaw, pitch, distance, height it looks at, offset along the car], radians and metres
const VIEWS := {"Front": [0.6, 0.2, 7.4, 0.62, 0.0], "Side": [1.571, 0.12, 7.9, 0.6, 0.0], "Rear": [2.55, 0.22, 7.4, 0.62, 0.0], "Top": [0.35, 1.02, 8.2, 0.4, 0.0], "Wheel": [1.05, 0.1, 4.1, 0.42, -1.3]}
const SPOTS: Array[Vector2] = [Vector2(-1.8, 2.5), Vector2(2.05, 1.75), Vector2(1.8, -2.4), Vector2(-2.05, -1.7), Vector2(-2.1, 0.1), Vector2(2.1, 0.1), Vector2(0, 3.4), Vector2(0, -3.4)]

var fov := 38.0              # degrees across the width
var drop := 0.0              # moves the car down in the picture, metres: set where a header lies over the view
var photo := false           # UI-26: photo mode has the view: no slow turning
var tilt := 0.0              # degrees, photo mode
var still := false           # one picture, no input: set before add_child
var view := "Front"
var car_id := 0
var preview_livery := false   # a car for sale wears its signature livery, to look at
var room_id := ""
var yaw := 0.6
var pitch := 0.2
var dist := 7.4
var _look_y := 0.62
var _along := 0.0
var _want: Array = VIEWS.Front.duplicate()
var _idle := 0.0
var _touches := {}
var _pinch := 0.0
var _vp: SubViewport
var _cam: Camera3D
var _env: Environment
var _room: Node3D
var _car: Node3D
var _mirror_car: Node3D
var _driver: DriverModel
var _mirror_driver: DriverModel
var _spot := -1
var _shots := 0
var _fade := 1.0


func _init() -> void:
	clip_contents = true
	set_meta(UiWidgets.KEEPS_DRAG, true)


func _ready() -> void:
	var cont := SubViewportContainer.new()
	cont.stretch = true
	cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cont)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.handle_input_locally = false
	cont.add_child(_vp)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = _env
	_vp.add_child(we)
	_cam = Camera3D.new()
	_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_cam.fov = fov
	_cam.v_offset = drop
	_cam.far = 140.0
	_vp.add_child(_cam)
	set_view("Front", true)
	if still:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)


## Draws a still view; call it when the car and the room are in. A few frames, then the picture stays: a single frame
## right after the car is added draws its body torn apart.
func shoot() -> void:
	_place_camera()
	_spot = -1
	_place_driver(0.0)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_shots += 1
	var mine := _shots
	for i in STILL_FRAMES:
		await get_tree().process_frame
	if mine == _shots:
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


# --- what it shows ---------------------------------------------------------------------------------------

func show_room(id: String) -> void:
	if id == room_id:
		return
	room_id = id
	if _room != null:
		_room.queue_free()
	_room = GarageRooms.build(id, str(Prefs.get_s("quality")))
	_vp.add_child(_room)
	_env.background_color = _room.get_meta("background")
	_env.ambient_light_color = _room.get_meta("ambient")
	_env.ambient_light_energy = _room.get_meta("ambient_energy")
	if _car != null:
		show_car(car_id, _car.get_meta("worn", {}))
	if _driver != null:
		show_driver(_driver.get_meta("look"))


func show_car(id: int, worn: Dictionary = {}) -> void:
	car_id = id
	for old: Node3D in [_car, _mirror_car]:
		if old != null:
			old.queue_free()
	_mirror_car = null
	_car = CarTurntable.player_model(id, worn, preview_livery)
	_car.set_meta("worn", worn)
	_car.position.y = float(_room.get_meta("lift", 0.0)) if _room != null else 0.0
	_vp.add_child(_car)
	if _has_mirror():
		_mirror_car = _flip(CarTurntable.player_model(id, worn, preview_livery))
		_mirror_car.set_meta("worn", worn)


## Other decals on the car shown, without building it again.
func dress(set_: Array) -> void:
	for car: Node3D in [_car, _mirror_car]:
		if car != null:
			var all := Liveries.dressed(GameState.profile, car_id, set_) if GameState.profile.is_owned(car_id) else set_
			CarDecals.fit(car, car_id, all, car.get_meta("worn", car.get_meta("kit", {})))


## Glides to [yaw, pitch, distance, height it looks at, offset along the car] and stays there (no slow turning).
func look_from(spot: Array) -> void:
	view = "Zone"
	_want = spot.duplicate()
	yaw = float(_want[0]) + wrapf(yaw - float(_want[0]), -PI, PI)
	_idle = 0.0
	if UiTheme.reduced_motion:
		yaw = _want[0]
		pitch = _want[1]
		dist = _want[2]
		_look_y = _want[3]
		_along = _want[4]
	if _cam != null:
		_place_camera()


## {} takes the driver away.
func show_driver(look: Dictionary) -> void:
	for old: Node3D in [_driver, _mirror_driver]:
		if old != null:
			old.queue_free()
	_driver = null
	_mirror_driver = null
	if look.is_empty():
		return
	_driver = DriverModel.make(look)
	_driver.set_meta("look", look)
	_vp.add_child(_driver)
	if _has_mirror():
		_mirror_driver = _flip(DriverModel.make(look)) as DriverModel
	_spot = -1
	_place_driver(0.0)


func _has_mirror() -> bool:
	return _room != null and bool(_room.get_meta("mirror", false))


## A copy under the see-through floor: the loft's reflection.
func _flip(n: Node3D) -> Node3D:
	n.scale.y = -absf(n.scale.y)
	for gi in n.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vp.add_child(n)
	return n


# --- camera ----------------------------------------------------------------------------------------------

func set_view(id: String, now := false) -> void:
	view = id
	_want = (VIEWS[id] as Array).duplicate()
	yaw = float(_want[0]) + wrapf(yaw - float(_want[0]), -PI, PI)   # the short way round
	_idle = 0.0
	if now or UiTheme.reduced_motion:
		yaw = _want[0]
		pitch = _want[1]
		dist = _want[2]
		_look_y = _want[3]
		_along = _want[4]
	if _cam != null:
		_place_camera()


func turn(by: Vector2) -> void:
	_idle = 0.0
	_want[0] = float(_want[0]) - by.x * 0.008
	_want[1] = clampf(float(_want[1]) + by.y * 0.006, deg_to_rad(PITCH_MIN), deg_to_rad(PITCH_MAX))


func zoom(factor: float) -> void:
	_idle = 0.0
	_want[2] = clampf(float(_want[2]) * factor, NEAR_M, FAR_M)


## 0 far .. 1 near
func set_zoom(share: float) -> void:
	_idle = 0.0
	_want[2] = lerpf(FAR_M, NEAR_M, share)


func set_drop(metres: float) -> void:
	drop = metres
	_cam.v_offset = metres


func _place_camera() -> void:
	var aim := Vector3(0, _look_y + (_car.position.y if _car != null else 0.0), _along)
	var at := aim + Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * dist
	at.y = clampf(at.y, 0.12, 4.0 if room_id == "home" else 4.5)
	_cam.look_at_from_position(at, aim, Vector3.UP)
	if tilt != 0.0:
		_cam.rotate_object_local(Vector3.BACK, deg_to_rad(tilt))
	if photo and size.x > 0.0:
		var per_m := size.x * 0.5 / tan(deg_to_rad(fov) * 0.5) / maxf(dist, 0.5)
		placed.emit(_cam.unproject_position(aim) / size, Vector2(2.6, 1.7) * per_m / size, inverse_lerp(FAR_M, NEAR_M, float(_want[2])))


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_idle += dt
	if not photo and _idle > IDLE_S and _touches.is_empty() and view != "Wheel" and view != "Zone" and not UiTheme.reduced_motion:
		_want[0] = float(_want[0]) + dt * SPIN
	var k := 1.0 - exp(-dt * GLIDE)
	yaw = lerpf(yaw, _want[0], k)
	pitch = lerpf(pitch, _want[1], k)
	dist = lerpf(dist, _want[2], k)
	_look_y = lerpf(_look_y, _want[3], k)
	_along = lerpf(_along, _want[4], k)
	_place_camera()
	_place_driver(dt)


## The driver fades out and back in at a free spot when the camera moves round the car.
func _place_driver(dt: float) -> void:
	if _driver == null:
		return
	var c := Vector2(_cam.position.x, _cam.position.z)
	var half := tan(deg_to_rad(fov) * 0.5)
	var best := DriverLook.best_spot(SPOTS, c, half)
	if _spot < 0:
		_spot = best
	var now := DriverLook.spot_score(SPOTS[_spot], c, half)
	var move := now > DriverLook.spot_score(SPOTS[best], c, half) + 0.16 or now >= 1.0
	var hide := (view == "Wheel" and float(_want[2]) < 4.6) or c.length() < 5.0
	_fade = clampf(_fade + (-1.0 if move or hide else 1.0) * dt * 6.0, 0.0, 1.0)
	if _fade <= 0.0 and move:
		_spot = best
	var at := SPOTS[_spot]
	var face := atan2(-(c.x - at.x), -(c.y - at.y))
	for d: DriverModel in [_driver, _mirror_driver]:
		if d == null:
			continue
		d.position = Vector3(at.x, 0, at.y)
		d.rotation.y = face
		d.set_alpha(_fade)
		d.tick(dt, UiTheme.reduced_motion)


# --- touch -----------------------------------------------------------------------------------------------

func _gui_input(ev: InputEvent) -> void:
	handle(ev)


## Also called by a screen whose own area lies over the viewer.
func handle(ev: InputEvent) -> void:   # one finger arrives as a mouse too, so only the mouse turns the car
	if ev is InputEventScreenTouch:
		var t := ev as InputEventScreenTouch
		if t.pressed:
			_touches[t.index] = t.position
		else:
			_touches.erase(t.index)
		_pinch = 0.0
	elif ev is InputEventScreenDrag:
		var d := ev as InputEventScreenDrag
		_touches[d.index] = d.position
		if _touches.size() == 2:
			var p: Array = _touches.values()
			var gap := (p[0] as Vector2).distance_to(p[1])
			if _pinch > 0.0 and gap > 1.0:
				zoom(_pinch / gap)
			_pinch = gap
			accept_event()
	elif ev is InputEventMouseButton:
		var b := ev as InputEventMouseButton
		if b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(0.92)
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(1.08)
		elif b.double_click and b.button_index == MOUSE_BUTTON_LEFT:
			set_view("Front")
	elif ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT and _touches.size() < 2:
		turn((ev as InputEventMouseMotion).relative)
		accept_event()


## The preset buttons, for the screen to place where it likes.
func view_bar() -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.name = "Views"
	bar.add_theme_constant_override("separation", 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for id: String in VIEWS:
		var b := UiWidgets.chip_button(id, false, func() -> void: set_view(id))
		b.name = "View_" + id
		b.toggle_mode = false
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(b)
	return bar
