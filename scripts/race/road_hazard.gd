class_name RoadHazard
extends Node3D
## GDM-31: a spike strip or a roadblock on a road. It always leaves one side free (PoliceRules.blocked). Contact is worked
## out in the road's own directions: along it and across it.

const SPIKES := "spikes"
const BLOCK := "block"
const CAR_LEN := 2.2     # half
const CAR_WID := 0.95

var kind := SPIKES
var swat := false         # Heat 3 roadblocks use SWAT armored vehicles
var s := 0.0
var side := 1             # the free side: +1 right, -1 left
var path: PathSamples
var broken := false       # the light barrier has been driven through
var born := 0.0           # race time
var gone := INF
var forgive := 0.0        # m less to hit: a lesson step that has been eased (SYS-04)
var hit := {}             # cars the strip has already cut, or that broke the barrier
var _at := Vector2.ZERO
var _t := Vector2.UP
var _r := Vector2.RIGHT
var _half := 7.0
var _solid: Array = []    # [along, across, half along, half across]
var _barrier := Vector2.ZERO   # across: from, to
var _barrier_node: MeshInstance3D
var _bars: Array = []
var _clock := 0.0
var _burst: CPUParticles3D


## Builds its parts once and puts them on the road. After that stow() and lay() only hide, move and show them, so
## nothing is built in the middle of a race.
func setup(track: Track, p_path: PathSamples, p_kind: String, p_s: float, p_side: int, p_swat: bool = false) -> void:
	kind = p_kind
	swat = p_swat
	_half = track.road_width * 0.5
	_build()
	lay(track, p_path, p_s, p_side)


## The meshes do not depend on which side is free, only where they stand does.
func _build() -> void:
	var b := PoliceRules.blocked(1, _half)
	if kind == SPIKES:
		for k in 2:
			_put(VehicleModels.strip_mesh((b.y - b.x) * 0.5 - 0.1))
		_car()
		return
	_car()
	_car()
	_barrier_node = _put(VehicleModels.barrier_mesh(_half - 4.9 + _half - float(PoliceRules.config().gap_m)))
	_burst = CPUParticles3D.new()
	_burst.emitting = false
	_burst.one_shot = true
	_burst.explosiveness = 1.0
	_burst.amount = 14
	_burst.lifetime = 1.0
	_burst.spread = 40.0
	_burst.initial_velocity_min = 5.0
	_burst.initial_velocity_max = 11.0
	_burst.gravity = Vector3(0, -12, 0)
	_burst.angular_velocity_max = 400.0
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.12, 0.05)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.35, 0.3)
	bm.material = m
	_burst.mesh = bm
	add_child(_burst)


func lay(track: Track, p_path: PathSamples, p_s: float, p_side: int) -> void:
	path = p_path
	s = p_s
	side = p_side
	broken = false
	forgive = 0.0
	hit.clear()
	_clock = 0.0
	_at = path.pos_at_s(s)
	var h := path.heading_at_s(s)
	_t = Vector2(sin(h), -cos(h))
	_r = Vector2(cos(h), sin(h))
	var b := PoliceRules.blocked(side, _half)
	if kind == SPIKES:
		var w := (b.y - b.x) * 0.5
		for k in 2:
			_place(track, get_child(k), 0.0, b.x + w * (k + 0.5), 0.0)
		_place(track, get_child(2), 6.0, -side * (_half + 2.4), 0.25)
	else:
		_solid = [[0.0, -side * (_half - 2.4), 1.0, 2.4], [9.0, -side * (_half - 4.9), 1.3, 1.9]]
		_place(track, get_child(0), 0.0, _solid[0][1], PI * 0.5 - 0.1)
		_place(track, get_child(1), 9.0, _solid[1][1], -PI * 0.5 + 0.5)
		var from := -side * (_half - 4.9)
		var to := side * (_half - float(PoliceRules.config().gap_m))
		_barrier = Vector2(minf(from, to), maxf(from, to))
		_place(track, _barrier_node, -3.0, (_barrier.x + _barrier.y) * 0.5, 0.0)
		_barrier_node.visible = true
		_burst.emitting = false
		_burst.direction = Vector3(_t.x, 0.8, _t.y)
		_burst.position = _barrier_node.position + Vector3.UP * 0.6
	visible = true
	set_process(true)
	if is_inside_tree():
		reset_physics_interpolation()   # it has jumped across the map, not driven there


## Off the road until the next lay().
func stow() -> void:
	visible = false
	set_process(false)
	if _burst != null:
		_burst.emitting = false


func _place(track: Track, n: Node3D, along: float, across: float, turn: float) -> void:
	var p := _at + _t * along + _r * across
	n.position = Vector3(p.x, track.height_at(p) + Track.ROAD_Y + Track.ROAD_LIFT, p.y)
	n.rotation.y = -path.heading_at_s(s) + turn


func _put(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = MeshBuilder.material()
	add_child(mi)
	return mi


func _car() -> void:
	var c := VehicleModels.instance("police_swat" if (kind == BLOCK and swat) else "police")
	_bars.append(c.get_meta("bar"))
	add_child(c)


func _process(dt: float) -> void:
	_clock += dt
	var on := int(_clock * 6.0) % 2 == 0
	for b: Array in _bars:
		(b[0] as StandardMaterial3D).emission_energy_multiplier = 5.0 if on else 0.2
		(b[1] as StandardMaterial3D).emission_energy_multiplier = 0.2 if on else 5.0


func gap_lat() -> float:
	return PoliceRules.gap_lat(side, _half)


func break_barrier() -> void:
	if broken or _barrier_node == null:
		return
	broken = true
	_barrier_node.visible = false
	_burst.restart()
	_burst.emitting = true


func mend() -> void:
	broken = false
	if _barrier_node != null:
		_barrier_node.visible = true


## The police themselves: kept out of their own cars, no penalty.
func touch_quiet(sim: VehicleSim) -> void:
	if kind == SPIKES:
		return
	var rel := sim.model.pos - _at
	for q: Array in _solid:
		var a: float = rel.dot(_t) - q[0]
		var l: float = rel.dot(_r) - q[1]
		var da: float = q[2] + CAR_LEN - absf(a)
		var dl: float = q[3] + CAR_WID - absf(l)
		if da > 0.0 and dl > 0.0:
			sim.model.pos += _r * signf(l) * minf(dl, 0.3)


## Checks one car. Returns "" or what happened: "flat", "barrier" or "wall".
func touch(sim: VehicleSim) -> String:
	var rel := sim.model.pos - _at
	var along := rel.dot(_t)
	if absf(along) > 16.0:
		return ""
	var across := rel.dot(_r)
	if kind == SPIKES:
		var b := PoliceRules.blocked(side, _half)
		if hit.has(sim) or absf(along) > CAR_LEN or across < b.x - 0.6 + forgive or across > b.y + 0.6 - forgive:
			return ""
		hit[sim] = true
		var c: Dictionary = PoliceRules.config().spikes
		sim.flat_cfg = c
		sim.flat_left = 0.0   # control returns to normal after the 2 s slide-to-stop immobilization
		sim.start_immobilize(2.0, "spikes")
		if sim.health != null:
			var max_hp := float(CarHealth.config().max)
			sim.wound(max_hp * 0.30, 0.0)
			sim.model.damage = sim.health.slow()
		sim.scorer.on_wall_hit()
		return "flat"
	for q: Array in _solid:
		var a: float = along - q[0]
		var l: float = across - q[1]
		var da: float = q[2] + CAR_LEN - absf(a)
		var dl: float = q[3] + CAR_WID - forgive - absf(l)
		if da > 0.0 and dl > 0.0:
			var n := _r * signf(l) if dl < da else _t * signf(a)
			return "wall" if sim.hit_solid(n, minf(da, dl), "block") else ""
	if not broken and absf(along + 3.0) < CAR_LEN and across > _barrier.x - CAR_WID + forgive and across < _barrier.y + CAR_WID - forgive:
		break_barrier()
		sim.model.vel *= 1.0 - float(PoliceRules.config().block.barrier_loss)
		sim.note_wall()
		return "barrier"
	return ""
