class_name DriverStage
extends Control
## UI-24: the player's driver on a small round stand. Live (a drag turns them, the camera glides to a part) or, with
## `still` set before it enters the tree, one picture.

const FOV := 30.0            # up and down
const BODY: Array = [0.93, 4.1]   # the whole person: [height looked at, distance]

var still := false
var face_yaw := -0.35
var _want: Array = BODY.duplicate()
var _at: Array = BODY.duplicate()
var _look: Dictionary = {}
var _vp: SubViewport
var _cam: Camera3D
var _stand: MeshInstance3D
var _driver: DriverModel


func _init() -> void:
	set_meta(UiWidgets.KEEPS_DRAG, true)


func _ready() -> void:
	var cont := SubViewportContainer.new()
	cont.stretch = true
	cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cont)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	cont.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = UiTheme.PREVIEW_AMBIENT
	env.ambient_light_energy = 0.65
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.9
	_vp.add_child(sun)
	sun.look_at_from_position(Vector3(-3, 5, -5), Vector3.ZERO, Vector3.UP)
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.5
	rim.light_color = UiTheme.BOOST_TEXT
	_vp.add_child(rim)
	rim.look_at_from_position(Vector3(3, 3, 5), Vector3.ZERO, Vector3.UP)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_vp.add_child(_cam)
	var k := LowPoly.new()
	k.cyl(0.62, 0.62, 0.05, Vector3(0, -0.03, 0), UiTheme.INK, 40)
	k.ring(0.62, 0.012, Vector3.ZERO, UiTheme.YELLOW, 40, 5, Vector3(PI * 0.5, 0, 0), true)
	_stand = k.instance()
	_vp.add_child(_stand)
	if still:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(false)
	_dress()


func show_look(look: Dictionary) -> void:
	_look = look
	if is_node_ready():
		_dress()


## The camera glides to a part; "" = the whole person.
func focus(slot_id: String, now := false, closer := 1.0) -> void:
	_want = (DriverLook.slot(slot_id).view as Array).duplicate() if slot_id != "" else BODY.duplicate()
	_want[1] = float(_want[1]) * closer
	if now or still or UiTheme.reduced_motion:
		_at = _want.duplicate()
	if is_node_ready():
		_stand.visible = not still or slot_id == ""
		_place()


func _dress() -> void:
	if _look.is_empty():
		return
	if _driver != null:
		_vp.remove_child(_driver)
		_driver.queue_free()
	_driver = DriverModel.make(_look)
	_driver.rotation.y = face_yaw
	_vp.add_child(_driver)
	_place()


func _place() -> void:
	var aim := Vector3(0, float(_at[0]), 0)
	_cam.look_at_from_position(aim + Vector3(0, float(_at[1]) * 0.07, -float(_at[1])), aim, Vector3.UP)
	if still:
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _process(dt: float) -> void:
	if not is_visible_in_tree() or _driver == null:
		return
	var k := 1.0 - exp(-dt * 7.0)
	for i in 2:
		_at[i] = lerpf(_at[i], _want[i], k)
	_driver.rotation.y = lerpf(_driver.rotation.y, face_yaw, k)
	_driver.tick(dt, UiTheme.reduced_motion)
	_place()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		face_yaw += (ev as InputEventMouseMotion).relative.x * 0.01
		accept_event()
