class_name CarTurntable
extends SubViewportContainer
## A car on a slow turntable in its own 3D world (main menu hero shot, UI-04). Uses the same model, paint and badge as
## the garage. The turntable stands still with Reduced motion. Display only: it ignores input.

var _root: Node3D
var _model: Node3D
var _spin := 0.0


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.size = Vector2i(1032, 700)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = UiTheme.BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = UiTheme.PREVIEW_AMBIENT
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.0
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 34.0
	cam.position = Vector3(0, 3.0, 10.5)
	vp.add_child(cam)
	cam.look_at(Vector3(0, 0.6, 0), Vector3.UP)
	_root = Showroom.add(vp)


## Shows a car with the player's paint, livery and badge for it.
func set_car(car_id: int) -> void:
	if _model:
		_model.queue_free()
	_model = player_model(car_id)
	_root.add_child(_model)
	_root.rotation.y = 0.6


## A car model with the player's paint, livery and badge for it (the stock look for a car they do not own).
static func player_model(car_id: int) -> Node3D:
	var c := Config.car(car_id)
	var cfg := JsonData.load_file("res://data/paint.json")
	var owned := GameState.profile.is_owned(car_id) and not c.special
	var col: Variant = Paint.color_for(GameState.profile, car_id, cfg) if owned else null
	var badge := Paint.badge_for(GameState.profile, car_id, cfg, c.display_name) if owned else c.display_name
	var st: Variant = Paint.stripe_for(GameState.profile, car_id, cfg) if owned else null
	return CarModels.instance_for(car_id, Config.car_models, badge, col, true, {}, st if st is Color else Color.TRANSPARENT)


## Turntable speed in radians per second: 0 with Reduced motion. Pure.
static func spin_rate(reduced_motion: bool, rate: float = 0.6) -> float:
	return 0.0 if reduced_motion else rate


func _process(dt: float) -> void:
	if _root:
		_spin = spin_rate(UiTheme.reduced_motion)
		_root.rotation.y += dt * _spin
