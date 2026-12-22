class_name PropPlacer
extends RefCounted
## ENV-03 placement: where the props of a map go. Pure logic over a Track (roads, terrain, corners), deterministic
## (seeded per map and layer), configured by data/props.json. Rules, enforced for every prop:
##  - at least road_gap_m (6 m) off the edge of every road;
##  - never on the inside line of a corner (the disc inside the bend, the driver's view across it);
##  - never on water, cliffs, building footprints or slopes over max_slope_deg;
##  - kit_gap_m apart from each other.
## Props are never walls: this class does not touch Track.wall_at or any collision.
##
## Layer types (data/props.json):
##  roadside: every_m along the main road, sides both|left|right|outside, off_m = [min, max] beyond the road edge.
##  field:    count scattered props, road_off_m = [min, max] beyond the road edge, zone any|shore.
##  corner:   per_corner props on the outside of each sharp corner (off_m beyond the edge).
##  at_s:     props at fixed s (m) along the main road, spaced step_m apart (count of them).
## yaw: "face_road" (+Z towards the road), "along" (+X along the road), "random".

var _t: Track
var _rules: Dictionary
var _hw := 7.0
var _cell := 24.0
var _grid := {}                        # Vector2i -> PackedVector2Array of road sample points
var _placed := {}                      # Vector2i (4 m cells) -> true
var corners: Array[Dictionary] = []
var zones: Array[Dictionary] = []      # inside-line discs: {c: Vector2, r: float}
var out: Array[Dictionary] = []


static func place(track: Track, cfg: Dictionary, density: float) -> Array[Dictionary]:
	var pl := PropPlacer.new()
	return pl.run(track, cfg, density)


## Builds the road index, corners and inside-line zones for a track without placing anything (landmarks use it too).
func setup(track: Track, cfg: Dictionary) -> void:
	_t = track
	_rules = cfg.rules
	_hw = track.road_width * 0.5
	_index_roads()
	corners = track.dressing.corners if track.dressing != null else CornerFinder.find(track.main, float(_rules.corner_radius_m))
	_make_zones()


func run(track: Track, cfg: Dictionary, density: float) -> Array[Dictionary]:
	setup(track, cfg)
	var layers: Array = cfg.maps.get(track.map_id, {}).get("layers", [])
	var seed_base := hash(track.map_id) & 0x7fffffff
	for li in layers.size():
		var layer: Dictionary = layers[li]
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_base + li * 7919
		match str(layer.type):
			"roadside":
				_roadside(layer, rng, density)
			"field":
				_field(layer, rng, density)
			"corner":
				_corner(layer, rng, density)
			"at_s":
				_at_s(layer, rng)
	return out


# --- spatial index ----------------------------------------------------------------------------------

func _index_roads() -> void:
	for path in _t.roads:
		for p in path.points:
			var k := Vector2i(floori(p.x / _cell), floori(p.y / _cell))
			var arr: PackedVector2Array = _grid.get(k, PackedVector2Array())   # packed arrays are values: write back
			arr.append(p)
			_grid[k] = arr


## Distance from p to the nearest road sample point (any road), searched up to `cap` metres; cap if none is closer.
func road_distance(p: Vector2, cap: float = 60.0) -> float:
	var best := cap
	var c := Vector2i(floori(p.x / _cell), floori(p.y / _cell))
	var rings := ceili(cap / _cell)
	for ring in range(0, rings + 1):
		if (ring - 1) * _cell > best:
			break
		for dx in range(-ring, ring + 1):
			for dz in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				var k := Vector2i(c.x + dx, c.y + dz)
				if _grid.has(k):
					for q in (_grid[k] as PackedVector2Array):
						best = minf(best, p.distance_to(q))
	return best


func _make_zones() -> void:
	zones.clear()
	var clear := float(_rules.inside_clear_m)
	for c in corners:
		var path := _t.main
		var ai: int = int(c.apex)
		var t := path.tangents[ai]
		var n := Vector2(-t.y, t.x)
		var r: float = float(c.min_radius)
		# centre of curvature is on the inside (+sign) side; the zone is the field inside the bend (R - half road) plus a skirt
		zones.append({"c": path.points[ai] + n * float(c.sign) * r, "r": maxf(r - _hw, 0.0) + clear})
		# a long corner has a moving centre: add a zone at its two ends too
		for j in [0, int(c.count) - 1]:
			var si: int = path.wrap_i(int(c.start) + j)
			var ti := path.tangents[si]
			var k := path.kappas[si]
			if absf(k) > 0.0001:
				var rr := 1.0 / absf(k)
				zones.append({"c": path.points[si] + Vector2(-ti.y, ti.x) * signf(k) * rr, "r": maxf(rr - _hw, 0.0) + clear})


func in_inside_zone(p: Vector2) -> bool:
	for z in zones:
		if p.distance_to(z.c) < float(z.r):
			return true
	return false


# --- validity -------------------------------------------------------------------------------------------

func _slope_ok(p: Vector2, limit_deg: float) -> bool:
	var d := 2.0
	var tr := _t.terrain
	var sx := absf(tr.height_at(p.x + d, p.y) - tr.height_at(p.x - d, p.y)) / (2.0 * d)
	var sz := absf(tr.height_at(p.x, p.y + d) - tr.height_at(p.x, p.y - d)) / (2.0 * d)
	return rad_to_deg(atan(maxf(sx, sz))) <= limit_deg


func _near_water(p: Vector2, within: float) -> bool:
	for a in 8:
		var d := Vector2(cos(TAU * a / 8.0), sin(TAU * a / 8.0))
		for r in [within * 0.4, within * 0.7, within]:
			var q: Vector2 = p + d * r
			if _t.terrain.in_bounds(q.x, q.y) and _t.terrain.is_water(q.x, q.y):
				return true
	return false


## All placement rules. Returns true when p is a legal spot. layer options: zone any|shore, max_slope_deg (default from
## the rules), on_cliff (true lets rocks and roadside barriers stand on a cliff slope; water and buildings never).
func valid(p: Vector2, layer: Dictionary = {}) -> bool:
	var tr := _t.terrain
	var zone := str(layer.get("zone", "any"))
	if not tr.in_bounds(p.x, p.y) or tr.is_water(p.x, p.y) or tr.is_building(p.x, p.y):
		return false
	if tr.is_cliff(p.x, p.y) and not bool(layer.get("on_cliff", false)):
		return false
	# a margin around the kit footprint for buildings and water
	for d in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
		var q: Vector2 = p + d
		if tr.in_bounds(q.x, q.y) and (tr.is_building(q.x, q.y) or tr.is_water(q.x, q.y)):
			return false
	if road_distance(p, _hw + float(_rules.road_gap_m) + 1.0) < _hw + float(_rules.road_gap_m) + 0.5:
		return false
	if in_inside_zone(p):
		return false
	if not _slope_ok(p, float(layer.get("max_slope_deg", _rules.max_slope_deg))):
		return false
	if zone == "shore" and not _near_water(p, 40.0):
		return false
	var k := Vector2i(floori(p.x / 4.0), floori(p.y / 4.0))
	var gap := float(_rules.kit_gap_m)
	if gap > 0.0:
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				if _placed.has(Vector2i(k.x + dx, k.y + dz)):
					var other: Vector2 = _placed[Vector2i(k.x + dx, k.y + dz)]
					if other.distance_to(p) < gap:
						return false
	return true


func _add(kit: String, p: Vector2, yaw: float, scale: float, rng: RandomNumberGenerator) -> void:
	_placed[Vector2i(floori(p.x / 4.0), floori(p.y / 4.0))] = p
	var tints := PropKits.tints(kit)
	out.append({"kit": kit, "pos": p, "y": _t.terrain.height_at(p.x, p.y), "yaw": yaw, "scale": scale, "tint": (rng.randi() % tints.size()) if not tints.is_empty() else -1})


func _yaw(mode: String, tangent: Vector2, toward_road: Vector2, rng: RandomNumberGenerator) -> float:
	match mode:
		"face_road":
			return atan2(toward_road.x, toward_road.y)
		"along":
			return atan2(-tangent.y, tangent.x)
	return rng.randf() * TAU


func _scale(layer: Dictionary, rng: RandomNumberGenerator) -> float:
	var r: Array = layer.get("scale", [1.0, 1.0])
	return rng.randf_range(float(r[0]), float(r[1]))


# --- layer types ----------------------------------------------------------------------------------------

func _avoid_s(s: float) -> bool:
	var path := _t.main
	var near := 14.0
	var ss := [0.0, path.length] if path.closed else [0.0, path.length - 6.0]
	for g in ss:
		if absf(s - g) < near:
			return true
	for c in _t.checkpoints_s:
		if absf(s - c) < 9.0:
			return true
	return false


func _roadside(layer: Dictionary, rng: RandomNumberGenerator, density: float) -> void:
	var path := _t.main
	var step := float(layer.every_m) / maxf(density, 0.05)
	var off: Array = layer.off_m
	var sides := str(layer.get("sides", "both"))
	var s := rng.randf() * step
	var n := 0
	while s < path.length:
		if not _avoid_s(s):
			var i := path.index_at_s(s)
			var t := path.tangents[i]
			var nrm := Vector2(-t.y, t.x)
			var picks: Array[float] = []
			match sides:
				"left":
					picks = [-1.0]
				"right":
					picks = [1.0]
				"alternate":
					picks = [1.0 if n % 2 == 0 else -1.0]
				_:
					picks = [-1.0, 1.0]
			for side in picks:
				var lat: float = _hw + rng.randf_range(float(off[0]), float(off[1]))
				var p: Vector2 = path.points[i] + nrm * side * lat
				if valid(p, layer):
					_add(str(layer.kit), p, _yaw(str(layer.get("yaw", "face_road")), t, -nrm * side, rng), _scale(layer, rng), rng)
		n += 1
		s += step * rng.randf_range(0.8, 1.2)


func _field(layer: Dictionary, rng: RandomNumberGenerator, density: float) -> void:
	var want := roundi(float(layer.count) * density)
	var roff: Array = layer.get("road_off_m", [6.0, 200.0])
	var attempts := want * 80 + 200
	var made := 0
	var near_road := float(roff[1]) <= 80.0
	var size := _t.terrain.size_m
	var roads := _t.roads
	while made < want and attempts > 0:
		attempts -= 1
		var p: Vector2
		if near_road:
			var path: PathSamples = roads[rng.randi() % roads.size()]
			var i := rng.randi() % path.count
			var t := path.tangents[i]
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var lat := _hw + rng.randf_range(float(roff[0]), float(roff[1]))
			p = path.points[i] + Vector2(-t.y, t.x) * side * lat + t * rng.randf_range(-1.0, 1.0)
		else:
			p = Vector2(rng.randf() * size.x, rng.randf() * size.y)
			var d := road_distance(p, _hw + float(roff[1]) + 1.0)
			if d > _hw + float(roff[1]) or d < _hw + float(roff[0]):
				continue
		if not valid(p, layer):
			continue
		_add(str(layer.kit), p, rng.randf() * TAU if str(layer.get("yaw", "random")) == "random" else 0.0, _scale(layer, rng), rng)
		made += 1


func _corner(layer: Dictionary, rng: RandomNumberGenerator, density: float) -> void:
	var path := _t.main
	var off: Array = layer.off_m
	var per := maxi(roundi(float(layer.per_corner) * density), 1 if density > 0.0 else 0)
	for c in corners:
		var n := 0
		var tries := per * 12 + 12
		while n < per and tries > 0:
			tries -= 1
			var j := rng.randi_range(-3, int(c.count) + 3)
			var i := path.wrap_i(int(c.start) + j)
			var t := path.tangents[i]
			var nrm := Vector2(-t.y, t.x)
			var side := -float(c.sign)   # outside of the bend
			var lat: float = _hw + rng.randf_range(float(off[0]), float(off[1]))
			var p: Vector2 = path.points[i] + nrm * side * lat
			if valid(p, layer):
				_add(str(layer.kit), p, _yaw(str(layer.get("yaw", "face_road")), t, -nrm * side, rng), _scale(layer, rng), rng)
				n += 1


func _at_s(layer: Dictionary, rng: RandomNumberGenerator) -> void:
	var path := _t.main
	var off: Array = layer.off_m
	var side := 1.0 if str(layer.get("sides", "right")) == "right" else -1.0
	var s := float(layer.s)
	for k in int(layer.count):
		var i := path.index_at_s(fposmod(s + k * float(layer.step_m), path.length) if path.closed else s + k * float(layer.step_m))
		var t := path.tangents[i]
		var nrm := Vector2(-t.y, t.x)
		var p: Vector2 = path.points[i] + nrm * side * (_hw + rng.randf_range(float(off[0]), float(off[1])))
		if valid(p, layer):
			_add(str(layer.kit), p, _yaw(str(layer.get("yaw", "face_road")), t, -nrm * side, rng), _scale(layer, rng), rng)
