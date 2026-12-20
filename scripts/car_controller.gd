class_name CarController
extends Node3D
## Visual wrapper around a VehicleSim. Ticked explicitly by the RaceDirector (fixed order,
## deterministic). All maths lives in scripts/logic/*; all numbers live in data/*.json.

var sim := VehicleSim.new()
var model: CarModel            # alias of sim.model (camera / HUD read it)
var ai: AIDriver               # null for the player
var is_player := false
var frozen := false
var car_id := 1
var stats_override: CarStats    # player car with installed parts applied (null = stock roster car)
var kits: Dictionary = {}        # equipped body kits {slot: kit dict} (cosmetic)
var body_color: Variant = null  # Color override (suspect red, police white); null = roster colour
var police := false
var smoke_max := 40

var _stats: CarStats
var _tail_mat: StandardMaterial3D
var _bar_a: StandardMaterial3D
var _bar_b: StandardMaterial3D
var _smoke: CPUParticles3D
var _light_t := 0.0
var _length := 4.6


func setup(track: Track, p_car_id: int, p_is_player: bool) -> void:
	car_id = p_car_id
	is_player = p_is_player
	model = sim.model
	sim.attach(track)
	apply_config()
	_build_visual()


## Re-reads Config (also called live by the tuning panel). Does not move the car.
func apply_config() -> void:
	_stats = stats_override if stats_override != null else Config.car(car_id)
	sim.configure(_stats, Config.physics, Config.surfaces)
	smoke_max = int(Config.physics.get("perf", {}).get("smoke_max", 40))
	if _smoke:
		_smoke.amount = smoke_max


func place(pose: Dictionary) -> void:
	sim.place(pose.pos, pose.heading)
	_apply_transform()
	reset_physics_interpolation()


func tick_player(steer: float, fire_boost: bool, dt: float) -> void:
	if frozen:
		return
	sim.drive_player(steer, fire_boost, dt)
	_apply_transform()


func tick_ai(gap_m: float, dt: float) -> void:
	if frozen:
		return
	sim.drive_ai(ai, gap_m, dt)
	_apply_transform()


func _process(dt: float) -> void:
	if police:
		_light_t += dt
		var a := int(_light_t * 6.0) % 2 == 0
		_bar_a.emission_energy_multiplier = 5.0 if a else 0.2
		_bar_b.emission_energy_multiplier = 0.2 if a else 5.0


func _apply_transform() -> void:
	position = Vector3(model.pos.x, 0.0, model.pos.y)
	rotation.y = -model.heading
	if _tail_mat:
		_tail_mat.emission_energy_multiplier = 4.0 if sim.braking else 0.4
	if _smoke:
		_smoke.emitting = model.drifting


# --- model (placeholder kit, replaceable per car id) -----------------------------

func _glow(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col.darkened(0.5)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.4
	return m


func _build_visual() -> void:
	var override: Variant = Color.WHITE if police else body_color
	var node := CarModels.instance_for(car_id, Config.car_models, _stats.display_name, override, is_player, kits)
	add_child(node)
	_tail_mat = node.get_meta("tail_mat", null)
	_length = float(node.get_meta("length", 4.6))
	if police:
		_bar_a = _glow(Color(1.0, 0.1, 0.1))
		_bar_b = _glow(Color(0.1, 0.3, 1.0))
		var y := float(node.get_meta("roof_y", 1.5)) + 0.12
		_light_box(Vector3(-0.45, y, 0.0), _bar_a)
		_light_box(Vector3(0.45, y, 0.0), _bar_b)
	set_process(police)
	if is_player:
		_build_smoke()


func _light_box(pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 0.28, 0.45)
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	add_child(mi)


## One capped low-poly smoke emitter at the rear axle (GDM-05 smoke). Amount is the hard cap.
func _build_smoke() -> void:
	_smoke = CPUParticles3D.new()
	_smoke.amount = smoke_max
	_smoke.lifetime = 0.8
	_smoke.emitting = false
	_smoke.local_coords = false
	_smoke.position = Vector3(0, 0.5, _length * 0.38)
	_smoke.direction = Vector3(0, 1, 0.5)
	_smoke.spread = 35.0
	_smoke.initial_velocity_min = 1.5
	_smoke.initial_velocity_max = 3.5
	_smoke.gravity = Vector3(0, 0.8, 0)
	_smoke.scale_amount_min = 0.8
	_smoke.scale_amount_max = 1.6
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(0.3, 1.0))
	sc.add_point(Vector2(1, 0.0))
	_smoke.scale_amount_curve = sc
	var puff := SphereMesh.new()   # low-poly puff
	puff.radius = 1.0
	puff.height = 2.0
	puff.radial_segments = 6
	puff.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.92, 0.92, 0.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = mat
	_smoke.mesh = puff
	add_child(_smoke)
