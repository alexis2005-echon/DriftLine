class_name Landmarks
extends RefCounted
## ENV-04 to ENV-06, MAP-05: finds where each map's landmarks go, from the whole road network (data/landmarks.json):
##  kit landmarks (water tower, lighthouse, lookout, chapel, barn, windmill) and free-standing "shape" ones (a
##  LandmarkMeshes builder: signal tower, ruin) stand at the legal spot nearest to their
##  position in the map plan;
##  straddling landmarks (river arch, tunnel mouth, footbridge) stand ON a road, on the straight stretch nearest to
##  their position, visual only, whichever event runs.
## The position is "px" (map image pixels), else the map definition's landmark named by "plan", else s_frac of the
## map's reference path.
## The river arch ("bridge") stands on the bridge nearest to its position.

var _pl: PropPlacer
var _t: Track
var _cfg: Dictionary


## Returns [{id, kit | shape | builder, pos: Vector2, y, yaw}]; structures also give road (world road index), s and width.
static func find(track: Track, props_cfg: Dictionary, lm_cfg: Dictionary) -> Array[Dictionary]:
	var lm := Landmarks.new()
	return lm.run(track, props_cfg, lm_cfg)


func run(track: Track, props_cfg: Dictionary, lm_cfg: Dictionary) -> Array[Dictionary]:
	_t = track
	_cfg = lm_cfg
	_pl = PropPlacer.new()
	_pl.setup(track, props_cfg)
	var out: Array[Dictionary] = []
	for def: Dictionary in lm_cfg.get("maps", {}).get(track.map_id, []):
		var r := _structure(def) if def.has("builder") else _kit(def)
		if not r.is_empty():
			out.append(r)
	return out


func _target(def: Dictionary) -> Vector2:
	var m := MapPack.mpp(_t.map_def)
	if def.has("px"):   # a spot the map plan does not name
		return Vector2(def.px[0], def.px[1]) * m
	for l: Dictionary in _t.map_def.get("landmarks", []):
		if str(l.name) == str(def.get("plan", "")):
			return Vector2(l.px[0], l.px[1]) * m
	var path := _t.ref_path
	return path.pos_at_s(float(def.get("s_frac", 0.0)) * path.length)


## On a road, at the straight stretch (30 m, radius over 60 m) nearest the target, clear of the junctions.
func _structure(def: Dictionary) -> Dictionary:
	var target := _target(def)
	if str(def.anchor) == "bridge":
		var best_d := 1.0e9
		var want := target
		for c in _bridge_centres():
			if c.distance_to(want) < best_d:
				best_d = c.distance_to(want)
				target = c
	var found := {}
	var found_d := 1.0e9
	for k in _t.world_roads.size():
		var path: PathSamples = _t.world_roads[k]
		var i := 0
		while i < path.count:
			var s := path.s_of(i)
			var d := path.points[i].distance_to(target)
			if d < found_d and s >= 20.0 and s <= path.length - 20.0:
				var worst := 0.0
				for o in range(-15, 16, 5):
					worst = maxf(worst, absf(path.kappas[path.index_at_s(clampf(s + o, 0.0, path.length - 0.1))]))
				if worst < 1.0 / 60.0:
					var tg := path.tangents[i]
					found_d = d
					found = {"id": def.id, "builder": def.builder, "pos": path.points[i], "y": _t.height_at(path.points[i]), "yaw": atan2(-tg.x, -tg.y), "road": k, "s": s, "width": _t.road_width}
			i += 2
	return found


## The nearest legal spot to the target: searched in widening rings.
func _kit(def: Dictionary) -> Dictionary:
	var target := _target(def)
	var foot := float(def.get("footprint_m", 6.0))
	var r := 0.0
	while r < 260.0:
		var n := maxi(1, int(TAU * r / 4.0))
		for a in n:
			var p := target + Vector2(cos(TAU * a / n), sin(TAU * a / n)) * r
			if not _footprint_ok(p, foot):
				continue
			var toward := _toward_road(p)
			return {"id": def.id, "kit" if def.has("kit") else "shape": def.get("kit", def.get("shape", "")), "pos": p, "y": _t.terrain.height_at(p.x, p.y), "yaw": atan2(toward.x, toward.y)}
		r += 3.0
	return {}


func _toward_road(p: Vector2) -> Vector2:
	var best := p + Vector2.DOWN
	var bd := INF
	for path: PathSamples in _t.world_roads:
		var q := path.points[path.nearest_index(p, -1)]
		if q.distance_to(p) < bd:
			bd = q.distance_to(p)
			best = q
	return (best - p).normalized()


func _footprint_ok(p: Vector2, r: float) -> bool:
	if not _pl.valid(p, {"max_slope_deg": 18.0}):
		return false
	var tr := _t.terrain
	for a in 8:
		var q := p + Vector2(cos(TAU * a / 8.0), sin(TAU * a / 8.0)) * r
		if not tr.in_bounds(q.x, q.y) or tr.is_water(q.x, q.y) or tr.is_cliff(q.x, q.y) or tr.is_building(q.x, q.y):
			return false
		if _pl.road_distance(q, 20.0) < _t.road_width * 0.5 + 3.0:
			return false
	return true


## Centres (world m) of the map's river-crossing bridges (the stretches of road over water).
func _bridge_centres() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var m := MapPack.mpp(_t.map_def)
	for q: Array in _t.map_def.get("bridges_px", []):
		out.append(Vector2(q[0], q[1]) * m)
	return out
