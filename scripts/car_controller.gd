class_name CarController
extends Node3D
## Glue node: input -> auto-brake -> CarModel -> scoring/boost -> transform.
## All maths lives in scripts/logic/*; all numbers live in data/*.json.

var model := CarModel.new()
var scorer := DriftScorer.new()
var boost := BoostMeter.new()
var track: Track
var swipe: SwipeInput
var car_id := "tsubame"

var track_idx := 0
var surface_name := "asphalt"
var surface: Dictionary = {}
var steer := 0.0
var v_safe := INF
var brake_decel := 0.0
var braking := false
var last_points := 0.0

var _ab: Dictionary = {}
var _g := 9.81
var _tail_mat: StandardMaterial3D


func setup(p_track: Track, p_swipe: SwipeInput, p_car_id: String) -> void:
	track = p_track
	swipe = p_swipe
	car_id = p_car_id
	_build_visual()
	reset_to_start()


## Reloads data/*.json, so edits apply without restarting.
func reset_to_start() -> void:
	Config.reload()
	model.configure(Config.car(car_id).get("stats", {}), Config.physics)
	scorer.configure(Config.physics.get("scoring", {}))
	boost.configure(Config.physics.get("boost", {}))
	_ab = Config.physics.get("autobrake", {})
	_g = float(Config.physics.get("accel", {}).get("g", 9.81))
	swipe.cfg = Config.physics.get("steering", {})
	scorer.reset()
	boost.reset()
	swipe.reset()
	var sp := track.start_pose()
	model.reset(sp.pos, sp.heading)
	track_idx = 0
	v_safe = INF
	brake_decel = 0.0
	braking = false
	_apply_transform()
	reset_physics_interpolation()


func _physics_process(dt: float) -> void:
	if track == null:
		return
	steer = swipe.poll(dt)
	if swipe.consume_boost():
		boost.try_fire()

	track_idx = track.nearest_index(model.pos, track_idx)
	var lat := track.lateral_distance(model.pos, track_idx)
	surface_name = "asphalt" if lat <= track.road_width * 0.5 else "dirt"
	surface = Surface.lookup(Config.surfaces, surface_name)

	var spd := model.speed()
	var look := maxf(spd * float(_ab.get("look_ahead_s", 1.5)), float(_ab.get("min_look_m", 12.0)))
	var kappa := track.max_abs_curvature_ahead(track_idx, look)
	v_safe = AutoBrake.v_safe(kappa, float(surface.get("mu", 1.0)), float(_ab.get("drift_allowance", 0.15)), _g, float(_ab.get("straight_kappa", 0.002)))
	brake_decel = AutoBrake.brake_decel(spd, v_safe, float(_ab.get("k_b", 3.0)), float(_ab.get("max_brake_mps2", 18.0)), boost.is_active())
	braking = brake_decel > 0.0

	model.step(steer, 0.0 if braking else 1.0, brake_decel, boost.is_active(), surface, dt)

	last_points = scorer.tick(rad_to_deg(absf(model.beta)), model.speed(), model.drifting, dt)
	boost.add_points(last_points)
	boost.tick(dt)
	_apply_transform()


func _apply_transform() -> void:
	position = Vector3(model.pos.x, 0.0, model.pos.y)
	rotation.y = -model.heading
	if _tail_mat:
		_tail_mat.emission_energy_multiplier = 4.0 if braking else 0.4


# --- placeholder visual (low-poly boxes, no art pass) -------------------------

func _box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	add_child(mi)


func _flat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	return m


func _build_visual() -> void:
	var body := _flat(Color(0.10, 0.65, 0.75))
	var dark := _flat(Color(0.08, 0.08, 0.10))
	_tail_mat = StandardMaterial3D.new()
	_tail_mat.albedo_color = Color(0.5, 0.0, 0.0)
	_tail_mat.emission_enabled = true
	_tail_mat.emission = Color(1.0, 0.1, 0.05)
	_tail_mat.emission_energy_multiplier = 0.4
	# Car forward is -Z. Chunky, ~2.4 x 5.2 m.
	_box(Vector3(2.4, 0.9, 5.2), Vector3(0, 0.85, 0), body)
	_box(Vector3(1.9, 0.8, 2.4), Vector3(0, 1.65, 0.4), dark)
	for sx in [-1.2, 1.2]:
		for sz in [-1.7, 1.7]:
			_box(Vector3(0.5, 0.8, 1.0), Vector3(sx, 0.4, sz), dark)
	for sx in [-0.7, 0.7]:
		_box(Vector3(0.7, 0.3, 0.1), Vector3(sx, 1.0, 2.62), _tail_mat)
