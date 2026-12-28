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
##  roadside: every_m along every road of the map, sides both|left|right|outside, off_m = [min, max] beyond the road edge.
##  field:    count scattered props, road_off_m = [min, max] beyond the road edge, zone any|shore.
##  corner:   per_corner props on the outside of each sharp corner of the map (off_m beyond the edge).
##  at_s:     props at fixed s (m) along the map's reference path (its first route), spaced step_m apart (count of them).
## Everything is placed from the whole road network (MAP-05), so every event on a map sees the same props.
## yaw: "face_road" (+Z towards the road), "along" (+X along the road), "random".

var _t: Track
var _rules: Dictionary
var _maps: Dictionary
var _hw := 7.0
var _placed := {}                      # Vector2i (4 m cells) -> true
var corners: Array = []                # [PathSamples, corner] over the whole map
var zones: Array[Dictionary] = []      # inside-line discs: {c: Vector2, r: float}
var out: Array[Dictionary] = []


static func place(track: Track, cfg: Dictionary, density: float) -> Array[Dictionary]:
	var pl := PropPlacer.new()
	return pl.run(track, cfg, density)


## The same list, a few layers a frame while a LoadPacer is active.
static func place_paced(track: Track, cfg: Dictionary, density: float) -> Array[Dictionary]:
	var pl := PropPlacer.new()
	pl.setup(track, cfg)
	pl.put_placed()
	var fixed := pl.out.size()
	for li in pl.layers().size():
		if LoadPacer.due():
			await LoadPacer.frame()
		pl.run_layer(li, 1.0)
	pl.run_shoulder()
	pl.thin(fixed, density)
	return pl.out


## Finds the corners and inside-line zones of a track's map without placing anything (landmarks use it too).
func setup(track: Track, cfg: Dictionary) -> void:
	_t = track
	_rules = cfg.rules
	_maps = cfg.get("maps", {})
	_hw = track.road_width * 0.5
	if track.dressing != null:
		corners = track.dressing.world_corners
	else:
		corners = []
		for path: PathSamples in track.world_roads + track.world_turns:
			for c in CornerFinder.find(path, float(_rules.corner_radius_m)):
				corners.append([path, c])
	_make_zones()


func run(track: Track, cfg: Dictionary, density: float) -> Array[Dictionary]:
	setup(track, cfg)
	put_placed()
	var fixed := out.size()
	for li in layers().size():
		run_layer(li, 1.0)
	run_shoulder()
	thin(fixed, density)
	return out


## ENV-17: the shoulder of a guardrail map (data/smackables.json "shoulder"): a few soft and light things between the road
## and the rail, on alternating sides and on the outside where a corner lets out. Also the stone lanterns in the lots.
func run_shoulder() -> void:
	var cfg: Dictionary = SmackIndex.config().shoulder
	var kinds: Array = cfg.maps.get(_t.map_id, [])
	if kinds.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(_t.map_id) & 0x7fffffff) + 104729
	var off: Array = cfg.off_m
	var every := float(cfg.every_m)
	var group: Array = cfg.group
	var keep_out := _shoulder_keep_out(cfg)
	var n := 0
	for path: PathSamples in _t.world_roads:
		var exits: Array = []   # [s where a sharp corner lets out, the outside]
		for pc: Array in corners:
			if pc[0] == path:
				var c: Dictionary = pc[1]
				exits.append([path.s_of(path.wrap_i(int(c.start) + int(c.count))), -float(c.sign)])
		var s := every * 0.5
		while s < path.length:
			var side := 1.0 if n % 2 == 0 else -1.0
			for e: Array in exits:
				if s >= float(e[0]) and s - float(e[0]) < float(cfg.corner_exit_m):
					side = float(e[1])
			var kit: String = kinds[rng.randi() % kinds.size()]
			var lat := _hw + rng.randf_range(float(off[0]), float(off[1]))
			var count := rng.randi_range(int(group[0]), int(group[1]))
			for k in count:
				var i := path.index_at_s(minf(s + k * float(cfg.group_gap_m), path.length))
				var t := path.tangents[i]
				var nrm := Vector2(-t.y, t.x)
				var at: Vector2 = path.points[i] + nrm * side * lat
				if _shoulder_ok(at, keep_out):
					_add(kit, at, _yaw("face_road", t, -nrm * side, rng), 1.0, rng)
					out[-1].y = _t.height_at(at)
					out[-1]["shoulder"] = true
			n += 1
			s += every
	_lot_lanterns(cfg, rng)


## Discs nothing on the shoulder may stand in: [centre, radius]. Route starts, junctions and tunnel mouths.
func _shoulder_keep_out(cfg: Dictionary) -> Array:
	var discs: Array = []
	var m := MapPack.mpp(_t.map_def)
	var start_m := float(cfg.keep_clear.start_m)
	for r: Dictionary in _t.map_def.routes:
		discs.append([Vector2(r.points_px[0][0], r.points_px[0][1]) * m, start_m])
	for j: Dictionary in _t.map_def.junctions:
		discs.append([Vector2(j.px[0], j.px[1]) * m, float(j.radius_m) + float(cfg.junction_clear_m)])
	for l: Dictionary in Landmarks.find(_t, JsonData.load_file("res://data/props.json"), JsonData.load_file("res://data/landmarks.json")):
		if str(l.id) == "tunnel_mouth":
			discs.append([l.pos, float(cfg.tunnel_clear_m)])
	return discs


func _shoulder_ok(p: Vector2, keep_out: Array) -> bool:
	var tr := _t.terrain
	if not tr.in_bounds(p.x, p.y) or tr.is_building(p.x, p.y):
		return false
	if _t.road_index.distance(p, _hw + 2.0) < _hw:   # the shoulder of one road, but inside another
		return false
	if _t.deck == null and (tr.is_water(p.x, p.y) or tr.is_cliff(p.x, p.y)):
		return false
	for br in _t.bridges:
		if br.in_deck(p) or br.at_railing(p):
			return false
	if _t.surface != null and _t.surface.distance(p) < 0.6:   # paved: a junction corner, a lot or a side road
		return false
	if road_distance(p, _hw + 2.0) < _hw + 0.7 or in_inside_zone(p):
		return false
	for d: Array in keep_out:
		if p.distance_squared_to(d[0]) < float(d[1]) * float(d[1]):
			return false
	return _t.gutters == null or not _t.gutters.blocks(p)


## Stone lanterns at the two far corners of each parking lot.
func _lot_lanterns(cfg: Dictionary, rng: RandomNumberGenerator) -> void:
	if not str(cfg.get("stone_lantern", "")).contains(_t.map_id) or _t.surface == null:
		return
	for lot: Dictionary in _t.surface.lots:
		var u: Vector2 = lot.u
		for side: float in [-1.0, 1.0]:
			var at: Vector2 = lot.c + u * (float(lot.d) - 1.0) + u.orthogonal() * side * (float(lot.w) * 0.5 - 1.0)
			if not _t.surface.cars.any(func(c: Vector3) -> bool: return Vector2(c.x, c.y).distance_to(at) < 2.5) and not (_t.gutters != null and _t.gutters.blocks(at)):
				_add("stone_lantern", at, atan2(-u.x, -u.y), 1.0, rng)
				out[-1].y = _t.height_at(at)
				out[-1]["shoulder"] = true


## The graphics setting (`density`, 1 = High) only thins out the scenery: what a car can hit close to a road is the same
## on every phone. Everything from index `from` on was placed by a layer.
func thin(from: int, density: float) -> void:
	if density >= 1.0:
		return
	var keep_m := float(SmackIndex.config().same_on_every_quality_within_m)
	var kept: Array[Dictionary] = []
	kept.assign(out.slice(0, from))
	var n := 0
	for i in range(from, out.size()):
		var e := out[i]
		if SmackIndex.kind_of(str(e.kit)) != SmackIndex.NONE and near_road(e.pos, keep_m):
			kept.append(e)
			continue
		if floori((n + 1) * density) > floori(n * density):
			kept.append(e)
		n += 1
	out = kept


## True within `m` metres of the edge of a road.
func near_road(p: Vector2, m: float) -> bool:
	if _t.surface != null:
		return _t.surface.distance(p) <= m
	return road_distance(p, _hw + m + 1.0) <= _hw + m


func layers() -> Array:
	return _maps.get(_t.map_id, {}).get("layers", [])


func run_layer(li: int, density: float) -> void:
	var layer: Dictionary = layers()[li]
	var rng := RandomNumberGenerator.new()
	rng.seed = (hash(_t.map_id) & 0x7fffffff) + li * 7919
	match str(layer.type):
		"roadside":
			_roadside(layer, rng, density)
		"field":
			_field(layer, rng, density)
		"corner":
			_corner(layer, rng, density)
		"at_s":
			_at_s(layer, rng)
		"verge":
			_roadside(layer, rng, density)


# --- roads ----------------------------------------------------------------------------------------

## Distance from p to the nearest road sample point (any road of the map), searched up to `cap` metres.
func road_distance(p: Vector2, cap: float = 60.0) -> float:
	return _t.road_index.distance(p, cap)


func _make_zones() -> void:
	zones.clear()
	var clear := float(_rules.inside_clear_m)
	for pc: Array in corners:
		var path: PathSamples = pc[0]
		var c: Dictionary = pc[1]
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
	var clear := float(_rules.get("verge_gap_m", 3.0)) - 0.3 if str(layer.get("type", "")) == "verge" else float(_rules.road_gap_m) + 0.5
	if road_distance(p, _hw + clear + 0.5) < _hw + clear or (clear < 6.0 and _t.surface != null and _t.surface.distance(p) < 1.0):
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
	if _t.gutters != null and SmackIndex.kind_of(kit) != SmackIndex.NONE and _t.gutters.blocks(p):
		return   # ENV-18: nothing to hit in or beside a gutter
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


## ENV-15: the buildings and large props of a map: "placements" of the map data (map pixels) and data/roadside.json
## (metres). [{kit, pos, yaw (radians), scale}]. Track stamps the solid ones as walls from the same list.
static func placed(map_def: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var road := JsonData.load_file("res://data/roadside.json")
	var skip: Array = road.get("skip", {}).get(str(map_def.id), [])   # map-data spots that turned out to be in the road
	var m := MapPack.mpp(map_def)
	var kits: Dictionary = PropKits.definitions().kits
	for e: Dictionary in map_def.get("placements", []):
		var id := str(e.kit).to_lower()
		if kits.has(id) and not skip.has("%s@%d,%d" % [id, int(e.px[0]), int(e.px[1])]):
			out.append({"kit": id, "pos": Vector2(float(e.px[0]), float(e.px[1])) * m, "yaw": deg_to_rad(float(e.yaw)), "scale": float(e.get("scale", 1.0))})
	for e: Dictionary in road.get("maps", {}).get(str(map_def.id), []):
		if kits.has(str(e.kit)):
			out.append({"kit": str(e.kit), "pos": Vector2(float(e.at[0]), float(e.at[1])), "yaw": deg_to_rad(float(e.yaw)), "scale": float(e.get("scale", 1.0))})
	out.append_array(SetBuilder.placed(map_def))   # the set pieces of data/map_sets/
	return out


func put_placed() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for e in placed(_t.map_def):
		if e.has("shoulder") and _t.road_index.distance(e.pos, _hw + 2.0) < _hw:
			continue   # a set thing beside the drawn road line, but inside the road as built
		var before := out.size()
		_add(str(e.kit), e.pos, float(e.yaw), float(e.scale), rng)
		if out.size() == before:
			continue
		for mark: String in ["shoulder", "works"]:
			if e.has(mark):
				out[-1][mark] = true
		out[-1].y = maxf(out[-1].y, _t.terrain.water_level) if _t.terrain.is_water(e.pos.x, e.pos.y) else out[-1].y   # boats and jetties


# --- layer types ----------------------------------------------------------------------------------------

func _roadside(layer: Dictionary, rng: RandomNumberGenerator, density: float) -> void:
	var step := float(layer.every_m) / maxf(density, 0.05)
	var off: Array = layer.off_m
	var sides := str(layer.get("sides", "both"))
	var s := rng.randf() * step   # running distance over all roads, so short roads get their share
	var n := 0
	for path: PathSamples in _t.world_roads:
		while s < path.length:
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
		s -= path.length


func _field(layer: Dictionary, rng: RandomNumberGenerator, density: float) -> void:
	var want := roundi(float(layer.count) * density)
	var roff: Array = layer.get("road_off_m", [6.0, 200.0])
	var attempts := want * 80 + 200
	var made := 0
	var near_road := float(roff[1]) <= 80.0
	var size := _t.terrain.size_m
	var samples := PackedVector2Array()   # every road sample with its tangent, so a long road is picked more often
	var tangents := PackedVector2Array()
	for path: PathSamples in _t.world_roads:
		samples.append_array(path.points)
		tangents.append_array(path.tangents)
	while made < want and attempts > 0:
		attempts -= 1
		var p: Vector2
		if near_road:
			var i := rng.randi() % samples.size()
			var t := tangents[i]
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var lat := _hw + rng.randf_range(float(roff[0]), float(roff[1]))
			p = samples[i] + Vector2(-t.y, t.x) * side * lat + t * rng.randf_range(-1.0, 1.0)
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
	var off: Array = layer.off_m
	var per := maxi(roundi(float(layer.per_corner) * density), 1 if density > 0.0 else 0)
	for pc: Array in corners:
		var path: PathSamples = pc[0]
		var c: Dictionary = pc[1]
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
	var path := _t.ref_path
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
