class_name CarStage
extends Control
## UI-21: the Shop's car. The garage's ring floor with the car filling it, in its real paint, stripe and badge and with the
## kits it is given. A drag turns it, the arrows ask for the previous or next car.

signal step(dir: int)

const HEIGHT := 620        # about a third of the 1920 layout
const CAM_PITCH := 18.0
const CAM_FOV := 30.0      # across the width
const CAM_BACK := 2.0      # camera distance in car lengths
const REAR_YAW := 0.65     # three-quarter view from behind; half a turn more shows the nose

var car_id := 0
var kits := {}             # {slot: kit} on the car now
var _root: Node3D
var _model: Node3D
var _cam: Camera3D
var _title: HBoxContainer
var _yaw := REAR_YAW + PI
var _rear := false


func _init() -> void:
	custom_minimum_size = Vector2(0, HEIGHT)
	clip_contents = true
	set_meta(UiWidgets.KEEPS_DRAG, true)


func _ready() -> void:
	var cont := SubViewportContainer.new()
	cont.stretch = true
	cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cont)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	cont.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = UiTheme.PREVIEW_BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = UiTheme.PREVIEW_AMBIENT
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.9
	vp.add_child(sun)
	_cam = Camera3D.new()
	_cam.keep_aspect = Camera3D.KEEP_WIDTH
	_cam.fov = CAM_FOV
	vp.add_child(_cam)
	_root = Showroom.add(vp)
	_root.rotation.y = _yaw
	_title = HBoxContainer.new()
	_title.add_theme_constant_override("separation", 16)
	_title.position = Vector2(24, 20)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	_arrow("PrevCar", "‹", -1)
	_arrow("NextCar", "›", 1)


func _arrow(node_name: String, text: String, dir: int) -> void:
	var b := UiWidgets.chip_button(text, false, func() -> void: step.emit(dir))
	b.name = node_name
	b.toggle_mode = false
	var side := 0.0 if dir < 0 else 1.0
	b.anchor_left = side
	b.anchor_right = side
	b.anchor_top = 0.5
	b.anchor_bottom = 0.5
	b.offset_left = 16.0 if dir < 0 else -112.0
	b.offset_right = 112.0 if dir < 0 else -16.0
	b.offset_top = -UiTheme.CHIP_TAP_H * 0.5
	b.offset_bottom = UiTheme.CHIP_TAP_H * 0.5
	add_child(b)


## `rear` turns the car round, for the kits at the back. A drag stays until the end shown changes.
func show_car(id: int, equipped: Dictionary, rear := false) -> void:
	if rear != _rear:
		_rear = rear
		_yaw = REAR_YAW + (0.0 if rear else PI)
		_root.rotation.y = _yaw
	car_id = id
	kits = equipped
	var c := Config.car(id)
	if _model:
		_root.remove_child(_model)
		_model.queue_free()
	_model = CarTurntable.player_model(id, equipped)
	_root.add_child(_model)
	var aim := Vector3(0, Showroom.DECK_Y + float(_model.get_meta("roof_y", 1.5)) * 0.4, 0)
	var back := Vector3(0, sin(deg_to_rad(CAM_PITCH)), cos(deg_to_rad(CAM_PITCH)))
	_cam.look_at_from_position(aim + back * float(_model.get_meta("length", 4.6)) * CAM_BACK, aim, Vector3.UP)
	for ch in _title.get_children():
		_title.remove_child(ch)
		ch.queue_free()
	var badge := UiWidgets.tier_badge(c.tier, 72)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER   # never stretched by a taller name
	_title.add_child(badge)
	var n := UiWidgets.label(c.display_name, 48, &"Heading")
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title.add_child(n)
	var pr := UiWidgets.label("PR %d" % GameState.effective_car(id).total_rating(), 32, &"Bold", UiTheme.CYAN_TEXT)
	pr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title.add_child(pr)


func _gui_input(ev: InputEvent) -> void:   # touches arrive as mouse events too, so only those turn the car
	if ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw += (ev as InputEventMouseMotion).relative.x * 0.012
		_root.rotation.y = _yaw
		accept_event()
