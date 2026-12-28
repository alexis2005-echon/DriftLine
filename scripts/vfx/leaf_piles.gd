class_name LeafPiles
extends Node3D
## GDM-26: draws the leaf piles of an event (one mesh, one draw call) and throws leaves up where a car hits one.

var spots: Array[Dictionary] = []
var _cfg: Dictionary = {}
var _safe := {}              # car -> seconds until it can slip on leaves again
var _burst: CPUParticles3D


## The piles a map set lays out, [] when it has none. Each points along the road beside it.
static func set_spots(track: Track, cfg: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var roads := SetBuilder.roads_of(track.map_def)
	for e: Dictionary in MapSet.of(track.map_id).get("leaf_piles", []):
		var line := roads[int(e.edge)]
		var p := Vector2(float(e.at[0]), float(e.at[1]))
		out.append({"pos": p, "along": SetBuilder._direction(line, p), "size": 1.0 if str(e.size) == "large" else float(cfg.set_leaves.small_scale)})
	return out


## wet: leaves in fog stick together, fly lower and stay slippery longer.
func setup(track: Track, cfg: Dictionary, quality: String, more: float = 1.0, wet: bool = false) -> void:
	_cfg = cfg.duplicate()
	var laid := set_spots(track, cfg)
	_cfg["every_m"] = float(cfg.every_m) / more   # ENV-16: twice as many in autumn
	_cfg["max"] = int(int(cfg.max) * more)
	var bridge := func(p: Vector2) -> bool: return track.on_deck(p)
	if laid.is_empty():
		spots = LeafSpots.place(track.main, track.road_width * 0.5, _cfg, bridge)
	else:   # the map's own piles: on every event, and the slip is shorter
		spots = laid
		_cfg["grip_s"] = float(cfg.set_leaves.wet_grip_s if wet else cfg.set_leaves.grip_s)
	if spots.is_empty():
		return
	var look: Dictionary = cfg.looks[str(cfg.look.get(track.map_id, "leaves"))]
	var cols: Array[Color] = []
	for c in look.colors:
		cols.append(Color.html(str(c)))
	var mb := MeshBuilder.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var leaves := 26 if quality == "low" else 60
	for e in spots:
		_pile(mb, track, e, Color.html(str(look.mound)), cols, rng, leaves)
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit(0.0)
	mi.material_override = MeshBuilder.material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_make_burst(cols, 12 if quality == "low" else 34)
	if wet:
		var low := float(cfg.set_leaves.wet_burst)
		_burst.initial_velocity_min *= low
		_burst.initial_velocity_max *= low


func _pile(mb: MeshBuilder, track: Track, e: Dictionary, mound: Color, cols: Array[Color], rng: RandomNumberGenerator, leaves: int) -> void:
	var along: Vector2 = e.along
	var across := Vector2(-along.y, along.x)
	var ha := float(_cfg.half_along_m) * float(e.get("size", 1.0))
	var hb := float(_cfg.half_across_m) * float(e.get("size", 1.0))
	var at := func(a: float, b: float, up: float) -> Vector3:   # on the road, whatever its slope
		var p: Vector2 = e.pos + along * a + across * b
		return Vector3(p.x, track.height_at(p) + Track.ROAD_Y + Track.ROAD_LIFT + up, p.y)
	var top: Vector3 = at.call(0.0, 0.0, 0.3)
	const SIDES := 12
	for k in SIDES:
		var a0 := TAU * k / SIDES
		var a1 := TAU * (k + 1) / SIDES
		var w0 := 0.82 + 0.18 * sin(k * 2.7)
		var w1 := 0.82 + 0.18 * sin(((k + 1) % SIDES) * 2.7)
		var m0: Vector3 = at.call(cos(a0) * ha * 0.5 * w0, sin(a0) * hb * 0.5 * w0, 0.22)
		var m1: Vector3 = at.call(cos(a1) * ha * 0.5 * w1, sin(a1) * hb * 0.5 * w1, 0.22)
		var r0: Vector3 = at.call(cos(a0) * ha * w0, sin(a0) * hb * w0, 0.01)
		var r1: Vector3 = at.call(cos(a1) * ha * w1, sin(a1) * hb * w1, 0.01)
		mb.tri(top, m1, m0, mound)
		mb.quad(m0, m1, r1, r0, mound.darkened(0.12))
	for k in leaves:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * 1.25
		var up := maxf(0.34 * (1.0 - d * d), 0.03) + 0.02
		var c: Vector3 = at.call(cos(a) * d * ha, sin(a) * d * hb, up)
		var turn := rng.randf() * TAU
		var u := Vector3(cos(turn), rng.randf_range(-0.25, 0.25), sin(turn)) * 0.2
		var v := Vector3(-sin(turn), rng.randf_range(-0.25, 0.25), cos(turn)) * 0.12
		mb.quad(c - u, c - v, c + u, c + v, cols[k % cols.size()])


func _make_burst(cols: Array[Color], amount: int) -> void:
	_burst = CPUParticles3D.new()
	_burst.emitting = false
	_burst.one_shot = true
	_burst.explosiveness = 0.9
	_burst.amount = amount
	_burst.lifetime = 1.1
	_burst.local_coords = false
	_burst.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_burst.emission_box_extents = Vector3(1.1, 0.1, 1.4)
	_burst.direction = Vector3(0, 1, 0)
	_burst.spread = 55.0
	_burst.initial_velocity_min = 3.0
	_burst.initial_velocity_max = 7.0
	_burst.gravity = Vector3(0, -8.0, 0)
	_burst.angular_velocity_min = -500.0
	_burst.angular_velocity_max = 500.0
	_burst.particle_flag_rotate_y = true
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.33, 0.66, 1.0])
	g.colors = PackedColorArray(cols)
	_burst.color_initial_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.3, 0.2)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	_burst.mesh = q
	add_child(_burst)


## Every car, every tick. Returns true when the first car (the player) slipped on a pile.
func tick(cars: Array[CarController], dt: float) -> bool:
	if spots.is_empty():
		return false
	var hit := false
	for i in cars.size():
		var c := cars[i]
		var left := float(_safe.get(c, 0.0)) - dt
		_safe[c] = left
		if c.sim.air.airborne or left > 0.0 or LeafSpots.under(spots, c.model.pos, _cfg) < 0 or c.model.speed() < 6.0:
			continue
		_safe[c] = float(_cfg.again_s)
		c.sim.leaf_grip = float(_cfg.grip)
		c.sim.leaf_left = float(_cfg.grip_s)
		c.motion.kick(Vector2(float(_cfg.kick_mps) * (1.0 if i % 2 == 0 else -1.0), 0.0), float(_cfg.kick_mps))
		if i == 0 or not _burst.emitting:
			_burst.position = c.position + Vector3.UP * 0.3
			_burst.restart()
			_burst.emitting = true
		hit = hit or i == 0
	return hit
