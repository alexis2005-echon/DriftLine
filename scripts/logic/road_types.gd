class_name RoadTypes
extends RefCounted
## What a map's road is made of (data/road_types.json): one type per map, with round areas that differ. A map with a set
## file (MapSet) gives the type by edge and share of the edge instead, "road_stretches".

const CELL_M := 3.0        # the stretches are looked up in a grid of this size
const REACH_M := 5.0       # past the road edge, so junction corners take the nearest stretch

static var _config: Dictionary = {}
static var _cells: Dictionary = {}    # map id -> {Vector2i: type}
static var _routes: Dictionary = {}   # "map:route" -> type


static func config() -> Dictionary:
	if _config.is_empty():
		_config = JsonData.load_file("res://data/road_types.json")
	return _config


static func info(type: String) -> Dictionary:
	return config().types.get(type, config().types.asphalt)


## A road colour with the type's tint laid over it.
static func tinted(col: Color, type: String) -> Color:
	var i := info(type)
	return col.lerp(Color.html(str(i.tint)), float(i.mix))


## The road type of a map away from every area. A map without an entry keeps its surface: dirt or city asphalt.
static func base(map_id: String, surface: String) -> String:
	var own := str(config().maps.get(map_id, {}).get("road", ""))
	if own != "":
		return own
	var common := _most(_lengths(map_id))
	return common if common != "" else ("dirt" if surface == "dirt" else "asphalt")


## {Vector2i cell: type} of the map's road_stretches, {} without any. Built once per map.
static func cells(map_id: String) -> Dictionary:
	if not _cells.has(map_id):
		var out := {}
		var near := {}
		var list: Array = MapSet.of(map_id).get("road_stretches", [])
		var reach := float(MapPack.definition(map_id).road_width_m) * 0.5 + REACH_M if not list.is_empty() else 0.0
		var n := ceili(reach / CELL_M)
		for s: Dictionary in list:
			for p in MapSet.along(MapSet.edge_line(map_id, int(s.edge)), float(s.from), float(s.to), CELL_M):
				var c := cell(p)
				for dy in range(-n, n + 1):
					for dx in range(-n, n + 1):
						var at_cell := c + Vector2i(dx, dy)
						var d := p.distance_to((Vector2(at_cell) + Vector2(0.5, 0.5)) * CELL_M)
						if d <= reach and d < float(near.get(at_cell, INF)):
							near[at_cell] = d
							out[at_cell] = str(s.type)
		_cells[map_id] = out
	return _cells[map_id]


static func cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL_M), floori(p.y / CELL_M))


## The road type a route is driven on, for the tyre hint, rivals, ranked runs and wear. A route that is loose for at
## least data/modes.json route_loose_share of its length counts as loose.
static func route_road(map_id: String, route_id: String, surface: String) -> String:
	var key := "%s:%s" % [map_id, route_id]
	if not _routes.has(key):
		var found := cells(map_id)
		var rdef := MapPack.route_def(MapPack.definition(map_id), route_id) if not found.is_empty() else {}
		if rdef.is_empty():
			return base(map_id, surface)
		var m := MapPack.mpp(MapPack.definition(map_id))
		var loose := {}
		var hard := {}
		for q: Array in rdef.points_px:
			var type := str(found.get(cell(Vector2(float(q[0]), float(q[1])) * m), ""))
			if type != "":
				var side := loose if str(info(type).dust) != "" else hard
				side[type] = int(side.get(type, 0)) + 1
		var n_loose := 0
		var n := 0
		for type: String in loose:
			n_loose += int(loose[type])
		n = n_loose
		for type: String in hard:
			n += int(hard[type])
		var share := float(JsonData.load_file("res://data/modes.json").route_loose_share)
		_routes[key] = _most(loose) if n_loose >= n * share and n_loose > 0 else _most(hard)
	return _routes[key]


## {type: metres of stretch} of a map.
static func _lengths(map_id: String) -> Dictionary:
	var out := {}
	for s: Dictionary in MapSet.of(map_id).get("road_stretches", []):
		var line := MapSet.edge_line(map_id, int(s.edge))
		var total := 0.0
		for i in line.size() - 1:
			total += line[i].distance_to(line[i + 1])
		out[str(s.type)] = float(out.get(str(s.type), 0.0)) + total * (float(s.to) - float(s.from))
	return out


static func _most(counts: Dictionary) -> String:
	var best := ""
	for type: String in counts:
		if best == "" or float(counts[type]) > float(counts[best]):
			best = type
	return best


static func beside() -> String:
	return str(config().beside)


## [[type, centre in metres, radius squared]] of a map; mpp: metres per image pixel.
static func areas(map_id: String, mpp: float) -> Array:
	var out: Array = []
	for a: Dictionary in config().maps.get(map_id, {}).get("areas", []):
		var r := float(a.radius_px) * mpp
		out.append([str(a.type), Vector2(float(a.px[0]), float(a.px[1])) * mpp, r * r])
	return out


## The type at p on a road of `areas`. Allocates nothing.
static func at(p: Vector2, list: Array, fallback: String) -> String:
	for a: Array in list:
		if p.distance_squared_to(a[1]) <= float(a[2]):
			return a[0]
	return fallback
