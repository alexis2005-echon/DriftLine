class_name SetHazards
extends Node
## Things of a map set that move with the race clock, so they are the same for every car and in replays: at Ironhook Port
## forklifts crossing the road and cranes swinging a container low over one half of it, each with a warning light.
## Numbers: data/traffic.json -> crossing, tip and crane_load.

const YELLOW := Color("#F2B300")

var crossings: Array[Dictionary] = []   # {at, right, node, lamp, tipped (cycle it fell in), hit_t, spot}
var loads: Array[Dictionary] = []       # {at, along, side, hw, node, lamp, beep, over, pos, warned}
var _track: Track
var _cfg: Dictionary = {}
var _load_cfg: Dictionary = {}


## A forklift goes over: the car that hit it loses some speed and a little health.
static func tip(sim: VehicleSim) -> void:
	var cfg: Dictionary = RoadTraffic.config().tip
	sim.model.vel *= 1.0 - float(cfg.speed_loss)
	sim.wound(float(cfg.health), 0.0)
	sim.scorer.on_wall_hit()
	sim.smack_event = "heavy"
	sim.smack_last = "forklift"


## Where the crossings of a map are: [{at, right}] in world metres.
static func crossing_spots(map_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in MapSet.of(map_id).get("traffic", {}).get("forklift_crossings", []):
		var line := MapSet.edge_line(map_id, int(c.edge))
		var pts := MapSet.along(line, float(c.at), float(c.at), 1.0)
		if pts.is_empty():
			continue
		var ahead := MapSet.along(line, minf(float(c.at) + 0.01, 1.0), minf(float(c.at) + 0.01, 1.0), 1.0)
		var dir := (ahead[0] - pts[0]).normalized()
		out.append({"at": pts[0], "right": Vector2(-dir.y, dir.x)})
	return out


## Where the crane loads of a map are: [{at, along, side (towards the half they cover)}] in world metres.
static func load_spots(map_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in MapSet.of(map_id).get("crane_loads", []):
		var line := MapSet.edge_line(map_id, int(c.edge))
		var at := RoadWear._on(line, Vector2(float(c.at[0]), float(c.at[1])))
		var along := RoadWear._along(line, at)
		out.append({"at": at, "along": along, "side": Vector2(-along.y, along.x) * (1.0 if str(c.side) == "right" else -1.0)})
	return out


## Load i at race time t: lat = metres from the centre towards its half, up = metres off the road, warn = light and beep.
static func load_at(i: int, t: float, hw: float, cfg: Dictionary) -> Dictionary:
	var period := float(cfg.period_s)
	var down := float(cfg.down_s)
	var swing := float(cfg.swing_s)
	var phase := fposmod(maxf(t, 0.0) + i * float(cfg.offset_s), period)
	var since := phase - (period - down)   # seconds since it started to come in
	var share := clampf(minf(since, down - since) / swing, 0.0, 1.0) if since >= 0.0 else 0.0
	return {"lat": lerpf(hw + 5.0, hw * 0.5, share), "up": lerpf(4.0, 0.3, share),
			"warn": since >= -float(cfg.warn_s), "over": share >= 0.6}


## Metres right of the road of forklift i at race time t, and whether it is warning.
static func crossing_at(i: int, t: float, cfg: Dictionary) -> Dictionary:
	var period := float(cfg.period_s)
	var moved := maxf(t, 0.0) + i * float(cfg.offset_s)
	var cycle := floori(moved / period)
	var phase := moved - cycle * period
	var span := float(cfg.span_m)
	var from := -span if cycle % 2 == 0 else span
	var share := clampf(phase / float(cfg.cross_s), 0.0, 1.0)
	return {"lat": lerpf(from, -from, share), "warn": phase < float(cfg.cross_s) or phase > period - float(cfg.warn_s), "cycle": cycle, "way": -signf(from)}


func setup(track: Track) -> void:
	_track = track
	_cfg = RoadTraffic.config().crossing
	for spot: Dictionary in crossing_spots(track.map_id):
		var node := VehicleModels.instance("forklift", YELLOW)
		add_child(node)
		var post := MeshInstance3D.new()
		var pole := BoxMesh.new()
		pole.size = Vector3(0.14, 3.0, 0.14)
		post.mesh = pole
		var at: Vector2 = spot.at + (spot.right as Vector2) * (track.road_width * 0.5 + 1.4)
		post.position = Vector3(at.x, track.height_at(at) + 1.5, at.y)
		add_child(post)
		var lamp := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.24
		ball.height = 0.48
		ball.radial_segments = 8
		ball.rings = 4
		lamp.mesh = ball
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = YELLOW
		lamp.material_override = mat
		lamp.position = post.position + Vector3(0.0, 1.65, 0.0)
		add_child(lamp)
		crossings.append({"at": spot.at, "right": spot.right, "node": node, "lamp": lamp, "tipped": -1, "hit_t": 0.0, "spot": Vector2.ZERO})
	_load_cfg = RoadTraffic.config().crane_load
	for spot: Dictionary in load_spots(track.map_id):
		_add_load(spot)


## A jib beside the road, the container hanging from it and the yellow lamp with its beep.
func _add_load(spot: Dictionary) -> void:
	var hw := _track.road_width * 0.5
	var at: Vector2 = spot.at
	var side: Vector2 = spot.side
	var along: Vector2 = spot.along
	var basis := Basis(Vector3.UP, atan2(-along.y, along.x))
	var y := _track.height_at(at)
	var mat := MeshBuilder.material()
	var frame := MeshBuilder.new()
	var foot: Vector2 = at + side * (hw + 7.5)
	frame.box(Vector3(foot.x, y + 5.0, foot.y), Vector3(0.9, 10.0, 0.9), Color("#d8962e"))
	for k in 6:
		var p: Vector2 = foot - side * (k + 0.5) * 1.8
		frame.box_turned(Vector3(p.x, y + 10.0, p.y), Vector3(0.6, 0.6, 1.85), Color("#d8962e"), basis)
	var jib := MeshInstance3D.new()
	jib.mesh = frame.commit(0.0)
	jib.material_override = mat
	add_child(jib)
	var box := MeshBuilder.new()
	var long := float(_load_cfg.half_len) * 2.0
	var wide := float(_load_cfg.half_w) * 2.0
	box.box(Vector3(0, 1.3, 0), Vector3(long, 2.6, wide), Color("#c8452f"), true)
	for k in 7:
		box.box(Vector3(-long * 0.5 + (k + 0.5) * long / 7.0, 1.3, 0), Vector3(0.14, 2.4, wide + 0.08), Color("#a9392a"))
	box.box(Vector3(0, 0.08, 0), Vector3(long + 0.1, 0.16, wide + 0.1), YELLOW)
	for x: float in [-long * 0.4, long * 0.4]:
		box.box(Vector3(x, 5.9, 0), Vector3(0.07, 6.6, 0.07), Color("#23272e"))
	var hung := MeshInstance3D.new()
	hung.mesh = box.commit(0.2)
	hung.material_override = mat
	hung.basis = basis
	add_child(hung)
	var lamp := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.35
	ball.height = 0.7
	ball.radial_segments = 8
	ball.rings = 4
	lamp.mesh = ball
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = YELLOW
	lamp.material_override = glow
	var post: Vector2 = at + side * (hw + 1.2) - along * 14.0
	lamp.position = Vector3(post.x, _track.height_at(post) + 2.6, post.y)
	add_child(lamp)
	var pole := MeshInstance3D.new()
	var stick := BoxMesh.new()
	stick.size = Vector3(0.14, 2.4, 0.14)
	pole.mesh = stick
	pole.position = lamp.position - Vector3(0.0, 1.4, 0.0)
	add_child(pole)
	var beep := AudioStreamPlayer3D.new()
	beep.stream = AudioManager.load_sound("crossing_bell")
	beep.pitch_scale = 1.7
	beep.bus = "SFX"
	beep.unit_size = 12.0
	beep.max_distance = 160.0
	beep.position = lamp.position
	add_child(beep)
	loads.append({"at": at, "along": along, "side": side, "hw": hw, "node": hung, "lamp": lamp, "beep": beep, "over": false, "pos": at, "next_beep": 0.0})


## One physics step of the race: moves everything to time t and lets the cars run into it. A replay passes no cars.
func tick(t: float, sims: Array) -> void:
	for i in crossings.size():
		var c := crossings[i]
		var now := crossing_at(i, t, _cfg)
		var down: bool = c.tipped == now.cycle and t >= float(c.hit_t)
		var p: Vector2 = c.spot if down else (c.at as Vector2) + (c.right as Vector2) * float(now.lat)
		if not down:
			for sim: VehicleSim in sims:
				if not sim.air.airborne and sim.model.pos.distance_squared_to(p) < 4.4:
					tip(sim)
					c.tipped = now.cycle
					c.hit_t = t
					c.spot = p
					down = true
					break
		var node: Node3D = c.node
		var way: Vector2 = (c.right as Vector2) * float(now.way)
		node.position = Vector3(p.x, _track.height_at(p) + (0.7 if down else 0.0), p.y)
		node.rotation = Vector3(0.0, atan2(-way.x, -way.y), 1.4 if down else 0.0)
		(c.lamp as MeshInstance3D).visible = bool(now.warn) and int(t * 4.0) % 2 == 0
	_tick_loads(t, sims)


func _tick_loads(t: float, sims: Array) -> void:
	for i in loads.size():
		var l := loads[i]
		var now := load_at(i, t, float(l.hw), _load_cfg)
		var p: Vector2 = (l.at as Vector2) + (l.side as Vector2) * float(now.lat)
		l.pos = p
		l.over = now.over
		(l.node as Node3D).position = Vector3(p.x, _track.height_at(l.at) + float(now.up), p.y)
		(l.lamp as MeshInstance3D).visible = bool(now.warn) and int(t * 4.0) % 2 == 0
		var beep: AudioStreamPlayer3D = l.beep
		if beep.is_inside_tree() and bool(now.warn) and not bool(now.over) and (t >= float(l.next_beep) or t < float(l.next_beep) - 1.0):
			l.next_beep = t + 0.5
			beep.play()
		if not now.over:
			continue
		for sim: VehicleSim in sims:
			hit_load(sim, p, l.along, _load_cfg)


## The hanging container is a wall: out of its nearest face.
static func hit_load(sim: VehicleSim, at: Vector2, along: Vector2, cfg: Dictionary) -> bool:
	if sim.air.airborne:
		return false
	var d := sim.model.pos - at
	var a := d.dot(along)
	var right := Vector2(-along.y, along.x)
	var b := d.dot(right)
	var in_long := float(cfg.half_len) + 2.0 - absf(a)
	var in_wide := float(cfg.half_w) + 0.9 - absf(b)
	if in_long <= 0.0 or in_wide <= 0.0:
		return false
	var n := along * (1.0 if a >= 0.0 else -1.0) if in_long < in_wide else right * (1.0 if b >= 0.0 else -1.0)
	sim.hit_solid(n, minf(minf(in_long, in_wide), 0.5))
	return true
