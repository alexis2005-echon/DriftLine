class_name LeafSpots
extends RefCounted
## GDM-26: where the leaf piles of a route lie, and who drives over them. Pure. Numbers: data/hazards.json.


## [{s, lat, pos, along}] on a route; lat + = right of travel. Always on the side away from the racing line, never near
## the start, on the line, or on a bridge (skip(pos) is true there).
static func place(path: PathSamples, half_road: float, cfg: Dictionary, skip: Callable = Callable()) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var clear := float(cfg.start_clear_m)
	var n := mini(int(path.length / float(cfg.every_m)), int(cfg.max))
	var step := path.length / maxf(n, 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(path.length * 10.0) + 17
	for k in n:
		for attempt in 8:
			var s := (k + 0.2 + rng.randf() * 0.6) * step
			if s < clear or s > path.length - clear:
				continue
			var i := path.index_at_s(s)
			var line := path.line_offsets[i] if i < path.line_offsets.size() else 0.0
			var side := -signf(line) if absf(line) > 0.3 else (1.0 if rng.randf() < 0.5 else -1.0)
			var lat := side * (half_road - float(cfg.in_m))
			if absf(lat - line) < float(cfg.line_gap_m) + float(cfg.half_across_m):
				continue
			var pos := path.points[i] + path.right_of(i) * lat
			if skip.is_valid() and bool(skip.call(pos)):
				continue
			out.append({"s": s, "lat": lat, "pos": pos, "along": path.tangents[i]})
			break
	return out


## Index of the pile under a point, or -1.
static func under(spots: Array[Dictionary], p: Vector2, cfg: Dictionary) -> int:
	for k in spots.size():
		var d: Vector2 = p - (spots[k].pos as Vector2)
		if absf(d.x) + absf(d.y) > 8.0:
			continue
		var along: Vector2 = spots[k].along
		var size := float(spots[k].get("size", 1.0))
		var a := d.dot(along) / (float(cfg.half_along_m) * size + 0.8)
		var b := d.cross(along) / (float(cfg.half_across_m) * size + 0.7)
		if a * a + b * b < 1.0:
			return k
	return -1
